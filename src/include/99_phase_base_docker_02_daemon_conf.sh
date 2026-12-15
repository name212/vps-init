#!/usr/bin/env bash

set -Eeuo pipefail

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
#     $2 - Mirror url.
#          Required.
#
#   Return errors:
#     1 - Proxy mirror URL is not present in the registry-mirrors array.
#     255 - Content is empty or is not valid JSON.
# shellcheck disable=SC2329
function docker_daemon_conf_has_proxy_mirror() {
    local content="${1:-}"
    local mirror_url="${2:-}"

    if str_empty "$content"; then
        echo_error "Docker daemon config content is empty"
        return 255
    fi

    if str_empty "$mirror_url"; then
        echo_error "Mirror for check not passed"
        return 255
    fi

    local jq_ret="0"
    if jq -e --arg url "$mirror_url" '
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

# Atomically sync docker daemon config content and restart the daemon when it changes.
#
#   Arguments:
#     $1 - New docker daemon config JSON content.
#          Required.
#     $2 - Old docker daemon config JSON content for revert.
#          Required.
#     $3 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Config content is empty, sync failed, or docker daemon restart failed.
# shellcheck disable=SC2329
function docker_daemon_conf_apply_content() {
    local content="${1:-}"
    local old_content="${2:-}"
    local not_ask="${3:-false}"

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
    if ! docker_restart_daemon "$old_content"; then
        echo_error "Cannot restart docker daemon after config update"
        return 1
    fi

    return 0
}

# Ensure the proxy mirror URL is present in docker daemon registry-mirrors.
#
#   Arguments:
#     $1 - Mirror url.
#          Required.
#     $2 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Config read, mirror addition, sync, or daemon restart failed.
#     255 - Mirror URL is empty or docker daemon config is invalid JSON.
# shellcheck disable=SC2329
function docker_daemon_conf_ensure_proxy_mirror() {
    local mirror_url="${1:-}"
    local not_ask="${2:-false}"

    if str_empty "$mirror_url"; then
        echo_error "Mirror url for ensure not passed"
        return 255
    fi

    local content=""
    if ! content="$(docker_daemon_conf_read)"; then
        echo_error "Cannot read docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    local has_mirror="false"
    local has_ret="0"
    if docker_daemon_conf_has_proxy_mirror "$content" "$mirror_url"; then
        has_mirror="true"
    else
        has_ret="$?"
    fi

    if num_eq "$has_ret" "255"; then
        echo_error "Cannot inspect docker daemon registry-mirrors in '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    if str_eq "$has_mirror" "true"; then
        echo_info "Docker daemon already configured with registry proxy mirror '$mirror_url'"
        return 0
    fi

    local new_content=""
    if ! new_content="$(jq --arg url "$mirror_url" '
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

    if ! docker_daemon_conf_apply_content "$new_content" "$content" "$not_ask"; then
        return 1
    fi

    return 0
}

# Remove the proxy mirror URL from docker daemon registry-mirrors when present.
#
#   Arguments:
#     $1 - Mirror url.
#          Required.
#     $2 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Config read, mirror removal, sync, or daemon restart failed.
#     255 - Mirror URL is empty or docker daemon config is invalid JSON.
# shellcheck disable=SC2329
function docker_daemon_conf_remove_proxy_mirror() {
    local mirror_url="${1:-}"
    local not_ask="${2:-false}"

    if str_empty "$mirror_url"; then
        echo_error "Mirror url for remove not passed"
        return 255
    fi

    local content=""
    if ! content="$(docker_daemon_conf_read)"; then
        echo_error "Cannot read docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    local has_mirror="false"
    local has_ret="0"
    if docker_daemon_conf_has_proxy_mirror "$content" "$mirror_url"; then
        has_mirror="true"
    else
        has_ret="$?"
    fi

    if num_eq "$has_ret" "255"; then
        echo_error "Cannot inspect docker daemon registry-mirrors in '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    if str_eq "$has_mirror" "false"; then
        echo_info "Docker daemon is not configured with registry proxy mirror '$mirror_url'"
        return 0
    fi

    local new_content=""
    if ! new_content="$(jq --arg url "$mirror_url" '
        .["registry-mirrors"] |= map(select(. != $url))
    ' <<<"$content")"; then
        echo_error "Cannot remove registry proxy mirror from '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    if ! docker_daemon_conf_apply_content "$new_content" "$content" "$not_ask"; then
        return 1
    fi

    return 0
}
