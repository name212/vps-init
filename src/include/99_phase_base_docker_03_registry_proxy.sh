#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_DIR="/srv/docker-proxy"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_STORE_DIR="/srv/docker-proxy/store"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE="/srv/docker-proxy/.tmp-image.tar"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE="/srv/docker-proxy/image.tar"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT="/srv/docker-proxy/start.sh"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME="registry-proxy"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE="local/registry-proxy:pinned"
# nobody:nogroup UID:GID used by the registry proxy container.
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_RUN_AS="65534:65534"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_MIRROR_PORT="5000"
CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL="http://127.0.0.1:${CONST_DOCKER_REGISTRY_PROXY_MIRROR_PORT}"

# Create registry proxy directories, secure the parent as root:root mode 700,
# and give the store directory nobody ownership with mode 700 for container writes.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Directory creation or permission update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_prepare_dirs() {
    if ! mkdir -p "$CONST_DOCKER_REGISTRY_PROXY_DIR"; then
        echo_error "Cannot create docker registry proxy directory '$CONST_DOCKER_REGISTRY_PROXY_DIR'"
        return 1
    fi

    if ! set_only_root_perm_for_path "$CONST_DOCKER_REGISTRY_PROXY_DIR"; then
        echo_error "Cannot set root:root mode 700 on docker registry proxy directory '$CONST_DOCKER_REGISTRY_PROXY_DIR'"
        return 1
    fi

    if ! mkdir -p "$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR"; then
        echo_error "Cannot create docker registry proxy store directory '$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR'"
        return 1
    fi

    if ! set_path_perm_with_owner "$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR" "700" "$CONST_DOCKER_REGISTRY_PROXY_RUN_AS"; then
        echo_error "Cannot set $CONST_DOCKER_REGISTRY_PROXY_RUN_AS mode 700 on docker registry proxy store directory '$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR'"
        return 1
    fi

    return 0
}

# Write the executable registry proxy start script and set root:root mode 700.
#
#   Arguments:
#     $1 - Docker registry proxy username for upstream registry authentication.
#          Optional. Default: ""
#     $2 - Docker registry proxy token (password) for upstream registry authentication.
#          Optional. Default: ""
#     $3 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Username is set without token, or start script sync or permission update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_sync_start_script() {
    local proxy_username="${1:-}"
    local proxy_token="${2:-}"
    local not_ask="${3:-false}"

    if ! str_empty "$proxy_username" && str_empty "$proxy_token"; then
        echo_error "Docker registry proxy token is required when username is set"
        return 1
    fi

    local registry_proxy_username_env=""
    local registry_proxy_password_env=""
    if ! str_empty "$proxy_username" && ! str_empty "$proxy_token"; then
        local escaped_username=""
        local escaped_password=""
        printf -v escaped_username '%q' "$proxy_username"
        printf -v escaped_password '%q' "$proxy_token"
        registry_proxy_username_env="-e REGISTRY_PROXY_USERNAME=${escaped_username}"
        registry_proxy_password_env="-e REGISTRY_PROXY_PASSWORD=${escaped_password}"
    fi

    local script_content=""
    script_content="$(
        printf '%s%s\n\n%s%s\n\n' \
            '#!' '/usr/bin/env bash' \
            'se' 't -Eeuo pipefail'
        cat <<__DOCKER_REGISTRY_PROXY_START_SCRIPT__
image_file="$CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE"
image_tag="$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE"
container_name="$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME"

if [ -f "\$image_file" ] && ! docker image inspect "\$image_tag" >/dev/null 2>&1; then
  if ! docker load -i "\$image_file"; then
      echo "Cannot load image file \$image_file"
      exit 1
  fi
fi

if ! docker container inspect "\$container_name" >/dev/null 2>&1; then
  docker run -d \\
      --name "\$container_name" \\
      --restart=always \\
      --pull=never \\
      --user ${CONST_DOCKER_REGISTRY_PROXY_RUN_AS} \\
      -p 127.0.0.1:${CONST_DOCKER_REGISTRY_PROXY_MIRROR_PORT}:5000 \\
      -v ${CONST_DOCKER_REGISTRY_PROXY_STORE_DIR}:/var/lib/registry \\
      -e REGISTRY_PROXY_REMOTEURL=https://registry-1.docker.io \\
      -e REGISTRY_STORAGE_DELETE_ENABLED=true \\
      ${registry_proxy_username_env} \\
      ${registry_proxy_password_env} \\
      "\$image_tag"
  exit \$?
fi
__DOCKER_REGISTRY_PROXY_START_SCRIPT__
)"

    if ! sync_file_content "$script_content" "$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT" "Docker registry proxy start script" "$not_ask"; then
        echo_error "Cannot sync docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT'"
        return 1
    fi

    if ! set_path_perm_with_owner "$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT" "700" "root:root"; then
        echo_error "Cannot set root:root mode 700 on docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT'"
        return 1
    fi

    return 0
}

# Pull the requested registry image, save it, write the start script, and start the container.
# On pull failure logs a warning and skips proxy image/container changes without removing
# any existing container.
#
#   Arguments:
#     $1 - Upstream registry image such as registry:3.1.4.
#          Required.
#     $2 - Skip image pull/save. Pass "true" to skip image sync.
#          Optional. Default: "false"
#     $3 - Docker registry proxy username for upstream registry authentication.
#          Optional. Default: ""
#     $4 - Docker registry proxy token (password) for upstream registry authentication.
#          Optional. Default: ""
#     $5 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Proxy directories, image tar, start script, old container removal, or start failed.
# shellcheck disable=SC2329
function docker_registry_proxy_pull_and_install() {
    local source_image="${1:-}"
    local skip_sync_image="${2:-false}"
    local proxy_username="${3:-}"
    local proxy_token="${4:-}"
    local not_ask="${5:-false}"

    if str_empty "$source_image"; then
        echo_error "Docker registry proxy image tag is empty"
        return 1
    fi

    if ! docker_registry_proxy_prepare_dirs; then
        return 1
    fi

    if [[ "$skip_sync_image" != "true" ]]; then
        echo_info "Pull and save docker registry proxy image '$source_image'..."

        if ! docker_tag_and_save_image "$source_image" "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE" "$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE" "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE"; then
            return 1
        fi
    fi

    if ! docker_registry_proxy_sync_start_script "$proxy_username" "$proxy_token" "$not_ask"; then
        return 1
    fi

    if docker_container_exists "$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME"; then
        echo_info "Remove existing docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME'..."
        if ! docker container rm -f "$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME"; then
            echo_error "Cannot remove existing docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME'"
            return 1
        fi
    fi

    echo_info "Run docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT'..."
    if ! "$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT"; then
        echo_error "Docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT' failed"
        return 1
    fi

    return 0
}

# Apply registry proxy installation/update and docker daemon mirror configuration.
# Compares remote image config digest with the local pinned image to decide whether
# image pull/save is required. Only an exact configure value "true" enables the mirror;
# unset or any other value removes the proxy mirror from docker daemon config.
#
#   Arguments:
#     $1 - Upstream registry image tag; empty skips container management.
#          Optional. Default: ""
#     $2 - Configure flag value; exact "true" enables proxy mirror.
#          Optional. Default: "false"
#     $3 - Docker registry proxy username for upstream registry authentication.
#          Optional. Default: ""
#     $4 - Docker registry proxy token (password) for upstream registry authentication.
#          Optional. Default: ""
#     $5 - Value returned by parse_not_ask.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Username is set without token, or registry proxy installation/update or docker daemon config update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_apply() {
    local proxy_tag="${1:-}"
    local configure="${2:-false}"
    local proxy_username="${3:-}"
    local proxy_token="${4:-}"
    local not_ask="${5:-false}"

    if ! str_empty "$proxy_username" && str_empty "$proxy_token"; then
        echo_error "Docker registry proxy token is required when username is set"
        return 1
    fi

    if str_empty "$proxy_tag"; then
        echo_info "Docker registry proxy tag is not set. Skip registry proxy setup"
    else
        echo_info "Docker registry proxy image tag '$proxy_tag' is set"

        local source_image="registry:${proxy_tag}"
        local skip_sync_image="false"

        if docker_check_image_sha_equal "$source_image" "$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE"; then
            echo_info "Docker registry proxy image '$source_image' already in sync with local '$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE'"
            echo_info "Sync start script and restart"
            skip_sync_image="true"
        else
            echo_info "Docker registry proxy image needs update to '$source_image'"
            skip_sync_image="false"
        fi

        if ! docker_registry_proxy_pull_and_install "$source_image" "$skip_sync_image" "$proxy_username" "$proxy_token" "$not_ask"; then
            echo_error "Cannot update docker registry proxy container"
            return 1
        fi
    fi

    if str_eq "$configure" "true"; then
        if ! docker_daemon_conf_ensure_proxy_mirror "$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL" "$not_ask"; then
            echo_error "Cannot configure docker daemon registry proxy mirror"
            return 1
        fi

        return 0
    fi

    if ! docker_daemon_conf_remove_proxy_mirror "$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL" "$not_ask"; then
        echo_error "Cannot remove docker daemon registry proxy mirror"
        return 1
    fi

    return 0
}
