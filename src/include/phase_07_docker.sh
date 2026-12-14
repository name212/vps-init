#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
PHASES_WITH_INDEX["docker"]="07"

# shellcheck disable=SC2034
CONST_DOCKER_ADDITIONAL_PACKAGES_ARG="--docker-install-additional-packages"
# shellcheck disable=SC2034
CONST_DOCKER_ADDITIONAL_PACKAGES_ENV="DOCKER_ADDITIONAL_PACKAGES"

# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_ARG="--docker-registry-proxy"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_ENV="DOCKER_REGISTRY_PROXY"

# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_CONFIGURE_ARG="--docker-registry-proxy-configure"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_CONFIGURE_ENV="DOCKER_REGISTRY_CONFIGURE"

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
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL="http://127.0.0.1:5000"
# shellcheck disable=SC2034
CONST_DOCKER_DAEMON_CONF_FILE="/etc/docker/daemon.json"

# shellcheck disable=SC2329
function install_docker_via_apt() {
    local packages=(
        "docker-ce" 
        "docker-ce-cli" 
        "containerd.io" 
        "docker-buildx-plugin" 
        "docker-compose-plugin"
    )

    for a_pkg in "$@"; do
        if [ -n "$a_pkg" ]; then
            packages+=("$a_pkg")
        fi
    done

    if check_packages_installed "${packages[@]}"; then
        echo_info "Docker already installed!"
        return 0
    fi

    echo_info "Add Docker's official GPG key..."

    if ! install -m 0755 -d /etc/apt/keyrings; then
        echo_error "Keyrings not installed"
        return 0
    fi
   
    if ! download_url "https://download.docker.com/linux/ubuntu/gpg" "/etc/apt/keyrings/docker.asc"; then
        echo_error "GPG keys not downloaded"
        return 0
    fi

    if ! chmod a+r /etc/apt/keyrings/docker.asc; then
        echo_error "Cannot chmod GPG keys"
        return 1
    fi

    echo_info "Add the docker repository to apt sources..."

# shellcheck disable=SC1091
    tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(source /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

    echo_info "Install docker packages..."

    if ! install_packages "${packages[@]}"; then
        echo_error "Docker not installed!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function install_docker_via_apk() {
    local packages=(
        "dockerd" 
        "docker" 
    )

    for a_pkg in "$@"; do
        if [ -n "$a_pkg" ]; then
            packages+=("$a_pkg")
        fi
    done

    if check_packages_installed "${packages[@]}"; then
        echo_info "Docker already installed!"
        return 0
    fi

    if ! install_packages "${packages[@]}"; then
        echo_error "Docker not installed!"
        return 1
    fi

    if ! service_enable_service "dockerd"; then
        echo_error "Cannot enable dockerd"
        return 1
    fi

    return 0
}

# Create registry proxy directories and set root:root ownership with mode 700.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Directory creation or permission update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_prepare_dirs() {
    local -a proxy_dirs=(
        "$CONST_DOCKER_REGISTRY_PROXY_DIR"
        "$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR"
    )
    local proxy_dir=""

    for proxy_dir in "${proxy_dirs[@]}"; do
        if ! mkdir -p "$proxy_dir"; then
            echo_error "Cannot create docker registry proxy directory '$proxy_dir'"
            return 1
        fi

        if ! set_only_root_perm_for_path "$proxy_dir"; then
            echo_error "Cannot set root:root mode 700 on docker registry proxy directory '$proxy_dir'"
            return 1
        fi
    done

    return 0
}

# Tag the pulled registry image as the pinned local image and atomically save its tar.
#
#   Arguments:
#     $1 - Upstream registry image tag such as 3.1.4.
#          Required.
#
#   Return errors:
#     1 - Image tag is empty, or tagging, saving, or moving the image tar failed.
# shellcheck disable=SC2329
function docker_registry_proxy_tag_and_save_image() {
    local image_tag="${1:-}"

    if str_empty "$image_tag"; then
        echo_error "Docker registry proxy image tag is empty"
        return 1
    fi

    local source_image="registry:${image_tag}"

    if ! docker tag "$source_image" "$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE"; then
        echo_error "Cannot tag '$source_image' as '$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE'"
        return 1
    fi

    if ! rm -f "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE"; then
        echo_error "Cannot remove temporary image tar '$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE'"
        return 1
    fi

    if ! docker save -o "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE" "$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE"; then
        echo_error "Cannot save docker registry proxy image to '$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE'"
        rm -f "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE" || true
        return 1
    fi

    if ! mv "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE" "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE"; then
        echo_error "Cannot replace docker registry proxy image tar '$CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE'"
        rm -f "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE" || true
        return 1
    fi

    echo_info "Docker registry proxy image tar saved to '$CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE'"
    return 0
}

# Write the executable registry proxy start script and set root:root mode 700.
#
#   Arguments:
#     $1 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Start script sync or permission update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_sync_start_script() {
    local not_ask="${1:-false}"

    local script_content=""
    script_content="$(cat <<'__DOCKER_REGISTRY_PROXY_START_SCRIPT__'
#!/usr/bin/env bash
set -Eeuo pipefail
image_file="/srv/docker-proxy/image.tar"
image_tag="local/registry-proxy:pinned"
container_name="registry-proxy"
if [ -f "$image_file" ] && ! docker image inspect "$image_tag" >/dev/null 2>&1; then
  if ! docker load -i "$image_file"; then
      echo "Cannot load image file $image_file"
      exit 1
  fi
fi
if ! docker container inspect "$container_name" >/dev/null 2>&1; then
  docker run -d \
      --name "$container_name" \
      --restart=always \
      --pull=never \
      -p 127.0.0.1:5000:5000 \
      -v /srv/docker-proxy/store:/var/lib/registry \
      -e REGISTRY_PROXY_REMOTEURL=https://docker.io \
      -e REGISTRY_STORAGE_DELETE_ENABLED=true \
      "$image_tag"
  exit $?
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

# Check whether the registry proxy container exists.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Container does not exist or docker inspect failed.
# shellcheck disable=SC2329
function docker_registry_proxy_container_exists() {
    if docker container inspect "$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME" > /dev/null 2>&1; then
        return 0
    fi

    return 1
}

# Check whether the existing registry proxy container runs the requested registry tag.
# The container runs the pinned local tag, so the container image ID is compared with
# the local registry:<tag> image ID.
#
#   Arguments:
#     $1 - Expected upstream registry image tag such as 3.1.4.
#          Required.
#
#   Return errors:
#     1 - Container is absent, image metadata cannot be inspected, container image differs
#         from the pinned image, local registry:<tag> image is absent, or image IDs differ.
# shellcheck disable=SC2329
function docker_registry_proxy_container_matches_tag() {
    local expected_tag="${1:-}"

    if str_empty "$expected_tag"; then
        echo_error "Expected docker registry proxy image tag is empty"
        return 1
    fi

    if ! docker_registry_proxy_container_exists; then
        echo_info "Docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME' does not exist"
        return 1
    fi

    local container_image=""
    if ! container_image="$(docker container inspect --format '{{.Config.Image}}' "$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME")"; then
        echo_error "Cannot inspect image name of docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME'"
        return 1
    fi

    if ! str_eq "$container_image" "$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE"; then
        echo_info "Docker registry proxy container image '$container_image' differs from '$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE'"
        return 1
    fi

    local container_image_id=""
    if ! container_image_id="$(docker container inspect --format '{{.Image}}' "$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME")"; then
        echo_error "Cannot inspect image id of docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME'"
        return 1
    fi

    local expected_image="registry:${expected_tag}"
    local expected_image_id=""
    if ! expected_image_id="$(docker image inspect --format '{{.Id}}' "$expected_image" 2>/dev/null)"; then
        echo_info "Docker registry proxy image '$expected_image' is not present locally"
        return 1
    fi

    if ! str_eq "$container_image_id" "$expected_image_id"; then
        echo_info "Docker registry proxy container image id differs from '$expected_image' image id"
        return 1
    fi

    return 0
}

# Pull the requested registry image, save it, write the start script, and start the container.
# On pull failure logs a warning and skips proxy image/container changes without removing
# any existing container.
#
#   Arguments:
#     $1 - Upstream registry image tag such as 3.1.4.
#          Required.
#     $2 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Proxy directories, image tar, start script, old container removal, or start failed.
# shellcheck disable=SC2329
function docker_registry_proxy_pull_and_install() {
    local image_tag="${1:-}"
    local not_ask="${2:-false}"

    if str_empty "$image_tag"; then
        echo_error "Docker registry proxy image tag is empty"
        return 1
    fi

    local source_image="registry:${image_tag}"
    echo_info "Pull docker registry proxy image '$source_image'..."

    if ! docker pull "$source_image"; then
        echo_warn "Cannot pull docker registry proxy image '$source_image'. Skip registry proxy update"
        return 0
    fi

    if ! docker_registry_proxy_prepare_dirs; then
        return 1
    fi

    if ! docker_registry_proxy_tag_and_save_image "$image_tag"; then
        return 1
    fi

    if ! docker_registry_proxy_sync_start_script "$not_ask"; then
        return 1
    fi

    if docker_registry_proxy_container_exists; then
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

# Read docker daemon JSON config and validate that it is a JSON object.
# Returns "{}" when the config file is missing or empty.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Config file cannot be read, is not valid JSON, or is not a JSON object.
# shellcheck disable=SC2329
function docker_daemon_conf_read() {
    if ! is_file_path_exists "$CONST_DOCKER_DAEMON_CONF_FILE"; then
        echo -n "{}"
        return 0
    fi

    local content=""
    if ! content="$(cat "$CONST_DOCKER_DAEMON_CONF_FILE")"; then
        echo_error "Cannot read docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    if str_empty "$content"; then
        echo -n "{}"
        return 0
    fi

    local content_type=""
    if ! content_type="$(jq -r 'type' <<<"$content")"; then
        echo_error "Docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE' is not valid JSON"
        return 1
    fi

    if ! str_eq "$content_type" "object"; then
        echo_error "Docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE' must be a JSON object"
        return 1
    fi

    echo -n "$content"
    return 0
}

# Check whether the docker daemon registry-mirrors array contains the proxy mirror URL.
#
#   Arguments:
#     $1 - Docker daemon config JSON content.
#          Required.
#
#   Return errors:
#     1 - Proxy mirror URL is not present in the registry-mirrors array.
#     255 - Content is empty or is not valid JSON.
# shellcheck disable=SC2329
function docker_daemon_conf_has_proxy_mirror() {
    local content="${1:-}"

    if str_empty "$content"; then
        echo_error "Docker daemon config content is empty"
        return 255
    fi

    local jq_ret="0"
    if jq -e --arg url "$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL" '
        if (.["registry-mirrors"] | type) == "array" then
            (.["registry-mirrors"] | index($url)) != null
        else
            false
        end
    ' <<<"$content" > /dev/null; then
        return 0
    else
        jq_ret="$?"
    fi

    if num_eq "$jq_ret" "1"; then
        return 1
    fi

    echo_error "Cannot parse docker daemon config JSON"
    return 255
}

# Restart the docker daemon service for the configured package manager.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Package manager is unsupported or docker daemon restart failed.
#     255 - Service restart helper rejected the service name.
# shellcheck disable=SC2329
function docker_restart_daemon() {
    local pkg_manager=""
    if ! pkg_manager="$(get_package_manager)"; then
        echo_error "Cannot resolve package manager for docker daemon restart"
        return 1
    fi

    local service_name=""
    if [[ "$pkg_manager" == "$SYS_PACKAGES_ENGINE_APT" ]]; then
        service_name="docker"
    elif [[ "$pkg_manager" == "$SYS_PACKAGES_ENGINE_APK" ]]; then
        service_name="dockerd"
    else
        echo_error "Incorrect package manager '$pkg_manager' for docker daemon restart"
        return 1
    fi

    if ! restart_service_with_revert "$service_name"; then
        echo_error "Cannot restart docker daemon service '$service_name'"
        return 1
    fi

    return 0
}

# Atomically sync docker daemon config content and restart the daemon when it changes.
#
#   Arguments:
#     $1 - New docker daemon config JSON content.
#          Required.
#     $2 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Config content is empty, sync failed, or docker daemon restart failed.
# shellcheck disable=SC2329
function docker_daemon_conf_apply_content() {
    local content="${1:-}"
    local not_ask="${2:-false}"

    if str_empty "$content"; then
        echo_error "Docker daemon config content is empty"
        return 1
    fi

    local sync_ret="0"
    if sync_file_content_with_diff_ret_code "$content" "$CONST_DOCKER_DAEMON_CONF_FILE" "Docker daemon config" "$not_ask"; then
        sync_ret="0"
    else
        sync_ret="$?"
    fi

    if num_eq "$sync_ret" "0"; then
        echo_info "Docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE' is up to date"
        return 0
    fi

    if ! num_eq "$sync_ret" "1"; then
        echo_error "Cannot sync docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    echo_info "Docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE' updated. Restart docker daemon..."
    if ! docker_restart_daemon; then
        echo_error "Cannot restart docker daemon after config update"
        return 1
    fi

    return 0
}

# Ensure the proxy mirror URL is present in docker daemon registry-mirrors.
#
#   Arguments:
#     $1 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Config read, mirror addition, sync, or daemon restart failed.
# shellcheck disable=SC2329
function docker_daemon_conf_ensure_proxy_mirror() {
    local not_ask="${1:-false}"

    local content=""
    if ! content="$(docker_daemon_conf_read)"; then
        echo_error "Cannot read docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    local has_mirror="false"
    local has_ret="0"
    if docker_daemon_conf_has_proxy_mirror "$content"; then
        has_mirror="true"
    else
        has_ret="$?"
    fi

    if num_eq "$has_ret" "255"; then
        echo_error "Cannot inspect docker daemon registry-mirrors in '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    if str_eq "$has_mirror" "true"; then
        echo_info "Docker daemon already configured with registry proxy mirror '$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL'"
        return 0
    fi

    local new_content=""
    if ! new_content="$(jq --arg url "$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL" '
        if (.["registry-mirrors"] == null) then
            .["registry-mirrors"] = [$url]
        elif ((.["registry-mirrors"] | type) == "array") then
            .["registry-mirrors"] = (.["registry-mirrors"] + [$url])
        else
            error("registry-mirrors must be an array")
        end
    ' <<<"$content")"; then
        echo_error "Cannot add registry proxy mirror to '$CONST_DOCKER_DAEMON_CONF_FILE'. 'registry-mirrors' must be a JSON array"
        return 1
    fi

    if ! docker_daemon_conf_apply_content "$new_content" "$not_ask"; then
        return 1
    fi

    return 0
}

# Remove the proxy mirror URL from docker daemon registry-mirrors when present.
#
#   Arguments:
#     $1 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Config read, mirror removal, sync, or daemon restart failed.
# shellcheck disable=SC2329
function docker_daemon_conf_remove_proxy_mirror() {
    local not_ask="${1:-false}"

    local content=""
    if ! content="$(docker_daemon_conf_read)"; then
        echo_error "Cannot read docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    local has_mirror="false"
    local has_ret="0"
    if docker_daemon_conf_has_proxy_mirror "$content"; then
        has_mirror="true"
    else
        has_ret="$?"
    fi

    if num_eq "$has_ret" "255"; then
        echo_error "Cannot inspect docker daemon registry-mirrors in '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    if str_eq "$has_mirror" "false"; then
        echo_info "Docker daemon is not configured with registry proxy mirror '$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL'"
        return 0
    fi

    local new_content=""
    if ! new_content="$(jq --arg url "$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL" '
        .["registry-mirrors"] |= map(select(. != $url))
    ' <<<"$content")"; then
        echo_error "Cannot remove registry proxy mirror from '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    if ! docker_daemon_conf_apply_content "$new_content" "$not_ask"; then
        return 1
    fi

    return 0
}

# Apply registry proxy installation/update and docker daemon mirror configuration.
# Existing container tags are compared by image ID because the container runs the pinned
# local image tag. Only an exact configure value "true" enables the mirror; unset or any
# other value removes the proxy mirror from docker daemon config.
#
#   Arguments:
#     $1 - Upstream registry image tag; empty skips container management.
#          Optional. Default: ""
#     $2 - Configure flag value; exact "true" enables proxy mirror.
#          Optional. Default: "false"
#     $3 - Value returned by parse_not_ask.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Registry proxy installation/update or docker daemon config update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_apply() {
    local proxy_tag="${1:-}"
    local configure="${2:-false}"
    local not_ask="${3:-false}"

    if str_empty "$proxy_tag"; then
        echo_info "Docker registry proxy tag is not set. Skip registry proxy setup"
    else
        echo_info "Docker registry proxy image tag '$proxy_tag' is set"

        if docker_registry_proxy_container_exists; then
            if docker_registry_proxy_container_matches_tag "$proxy_tag"; then
                echo_info "Docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME' already runs 'registry:${proxy_tag}'"
            else
                echo_info "Docker registry proxy container needs update to 'registry:${proxy_tag}'"
                if ! docker_registry_proxy_pull_and_install "$proxy_tag" "$not_ask"; then
                    echo_error "Cannot update docker registry proxy container"
                    return 1
                fi
            fi
        else
            echo_info "Docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME' not found. Install..."
            if ! docker_registry_proxy_pull_and_install "$proxy_tag" "$not_ask"; then
                echo_error "Cannot install docker registry proxy container"
                return 1
            fi
        fi
    fi

    if str_eq "$configure" "true"; then
        if ! docker_daemon_conf_ensure_proxy_mirror "$not_ask"; then
            echo_error "Cannot configure docker daemon registry proxy mirror"
            return 1
        fi
    else
        if ! docker_daemon_conf_remove_proxy_mirror "$not_ask"; then
            echo_error "Cannot remove docker daemon registry proxy mirror"
            return 1
        fi
    fi

    return 0
}

# shellcheck disable=SC2329
function phase_docker_run() {
    echo_info "Install docker..."

    local additional_packages_str=""
    if ! additional_packages_str="$(extract_value_argument_no_validate "$CONST_DOCKER_ADDITIONAL_PACKAGES_ARG" "$CONST_DOCKER_ADDITIONAL_PACKAGES_ENV" "$@")"; then
        echo_error "Cannot parse additional packages"
        return 1
    fi

    local registry_proxy_tag=""
    if ! registry_proxy_tag="$(extract_value_argument_no_validate "$CONST_DOCKER_REGISTRY_PROXY_ARG" "$CONST_DOCKER_REGISTRY_PROXY_ENV" "$@")"; then
        echo_error "Cannot parse docker registry proxy tag"
        return 1
    fi

    local registry_proxy_configure=""
    if ! registry_proxy_configure="$(extract_value_argument_no_validate "$CONST_DOCKER_REGISTRY_PROXY_CONFIGURE_ARG" "$CONST_DOCKER_REGISTRY_CONFIGURE_ENV" "$@")"; then
        echo_error "Cannot parse docker registry proxy configure option"
        return 1
    fi

    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    local -a docker_additional_pkgs=()

    if ! str_empty "$additional_packages_str"; then
        if ! split_by_comma "docker_additional_pkgs" "$additional_packages_str" "trim_spaces"; then
            echo_error "Cannot split docker additional packages str '$additional_packages_str' by comma"
            return 1
        fi
    fi

    # shellcheck disable=SC2155
    # shellcheck disable=SC2034
    local pkg_manager="$(get_package_manager)"

    local install_fun=""

    if [[ "$pkg_manager" == "$SYS_PACKAGES_ENGINE_APT" ]]; then
        install_fun="install_docker_via_apt"
    elif [[ "$pkg_manager" == "$SYS_PACKAGES_ENGINE_APK" ]]; then
        install_fun="install_docker_via_apk"
    else
        echo_error "Incorrect package manager '$pkg_manager'"
        return 1
    fi

    if ! "$install_fun" "${docker_additional_pkgs[@]}"; then
        echo_error "Docker is not installed via '$pkg_manager'!"
        return 1
    fi 

    echo_info "Docker installed!"

    if ! docker_registry_proxy_apply "$registry_proxy_tag" "$registry_proxy_configure" "$not_ask"; then
        echo_error "Cannot apply docker registry proxy configuration"
        return 1
    fi
}

# shellcheck disable=SC2329
function phase_docker_help() {
    echo -n "
    Install docker
    Options
    $CONST_DOCKER_ADDITIONAL_PACKAGES_ARG PACKAGES_LIST_STR
      Comma-separated list packages string to
      install additional packages for docker (for example luci-app-dockerman for OpenWRT)
      Optional.
      Can be provided with env $CONST_DOCKER_ADDITIONAL_PACKAGES_ENV

    $CONST_DOCKER_REGISTRY_PROXY_ARG TAG
      Tag of registry image to install as local docker registry proxy (for example 3.1.4)
      Optional.
      Can be provided with env $CONST_DOCKER_REGISTRY_PROXY_ENV

    $CONST_DOCKER_REGISTRY_PROXY_CONFIGURE_ARG true
      Configure docker daemon registry-mirrors to use docker registry proxy when set to true
      Any other value removes proxy mirror from docker daemon configuration
      Optional.
      Can be provided with env $CONST_DOCKER_REGISTRY_CONFIGURE_ENV
"
 }

# shellcheck disable=SC2329
function phase_docker_disable_env() {
    echo -n "DISABLE_DOCKER"
}