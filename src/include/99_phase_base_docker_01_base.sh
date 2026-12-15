#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
CONST_DOCKER_DAEMON_CONF_FILE="/etc/docker/daemon.json"

# Revert docker daemon config to its previous content after a failed restart.
#
#   Arguments:
#     $1 - Previous docker daemon config JSON content.
#          Required.
#
#   Return errors:
#     1 - Previous content is not valid JSON object or config write failed.
# shellcheck disable=SC2329
function __docker_revert_daemon_config() {
    local old_content="${1:-}"
    if str_empty "$old_content"; then
        echo_warn "Old docker daemon content is empty. Skip revert config"
        return 0
    fi

    if ! jq -e 'type == "object"' <<<"$old_content" > /dev/null; then
        echo_warn "Old docker daemon content is invalid JSON object"
        return 1
    fi

    if ! printf '%s\n' "$old_content" > "$CONST_DOCKER_DAEMON_CONF_FILE"; then
        echo_error "Cannot revert docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
        return 1
    fi

    echo_info "Reverted docker daemon config '$CONST_DOCKER_DAEMON_CONF_FILE'"
    return 0
}

# Restart the docker daemon service for the configured package manager.
#
#   Arguments:
#     $1 - old docker config content for revert
#          Optional, if not passed or empty no revert config if fail
#
#   Return errors:
#     1 - Package manager is unsupported or docker daemon restart failed.
#     255 - Service restart helper rejected the service name.
# shellcheck disable=SC2329
function docker_restart_daemon() {
    local old_content="${1:-}"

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

    local -a revert_args=()
    if ! str_empty "$old_content"; then
        revert_args+=("__docker_revert_daemon_config")
        revert_args+=("$old_content")
    fi

    if ! restart_service_with_revert "$service_name" "${revert_args[@]}"; then
        echo_error "Cannot restart docker daemon service '$service_name'"
        return 1
    fi

    return 0
}

# Pull image, tag it as the local image and atomically save its tar.
#
#   Arguments:
#     $1 - Upstream image such as registry:3.1.4.
#          Required.
#     $2 - Dest file path.
#          Required.
#     $3 - Local tag such as local/registry-proxy:pinned.
#          Required.
#     $4 - Temp file path.
#          Optional. When empty, a temporary filename is generated.
#
#   Return errors:
#     1 - Source image, dest path, or local tag is empty, or pulling, tagging, saving, or moving the image tar failed.
# shellcheck disable=SC2329
function docker_tag_and_save_image() {
    local source_image="${1:-}"
    local dest_path="${2:-}"
    local local_tag="${3:-}"
    local temp_file="${4:-}"

    if str_empty "$source_image"; then
        echo_error "Docker image for save is empty"
        return 1
    fi

    if str_empty "$dest_path"; then
        echo_error "Dest path for save image '$source_image' is empty"
        return 1
    fi

    if str_empty "$local_tag"; then
        echo_error "Local tag for save image '$source_image' is empty"
        return 1
    fi

    if str_empty "$temp_file"; then
        if ! temp_file="$(get_tmp_file_name "docker-img-tag")"; then
            echo_error "Temp file was not passed and not get tmp file name for save '$source_image'"
            return 1
        fi
    fi

    if ! docker pull "$source_image"; then
        echo_warn "Cannot pull docker image '$source_image' for save."
        return 1
    fi

    if ! docker tag "$source_image" "$local_tag"; then
        echo_error "Cannot tag '$source_image' as '$local_tag'"
        return 1
    fi

    if ! rm -f "$temp_file"; then
        echo_error "Cannot remove temporary image tar '$temp_file'"
        return 1
    fi

    if ! docker save -o "$temp_file" "$local_tag"; then
        echo_error "Cannot save image '$source_image' ($local_tag) to '$temp_file'"
        rm -f "$temp_file" || true
        return 1
    fi

    if ! mv "$temp_file" "$dest_path"; then
        echo_error "Cannot replace docker image tar '$dest_path'"
        rm -f "$temp_file" || true
        return 1
    fi

    echo_info "Docker image '$source_image' tar saved to '$dest_path'"
    return 0
}

# Check whether the container exists.
#
#   Arguments:
#     $1 - container name.
#          Required
#
#   Return errors:
#     1 - Container does not exist or docker inspect failed.
# shellcheck disable=SC2329
function docker_container_exists() {
    if docker container inspect "${1:-}" > /dev/null 2>&1; then
        return 0
    fi

    return 1
}

# Compare a remote Docker image's digest/config SHA256 against a local image.
# Works for both classic graph-driver Docker (.Id == .config.digest) and
# containerd image store (.Id / .Descriptor.digest == index or manifest digest),
# as well as images imported via `docker load`, without pulling layers.
#
#   Arguments:
#     $1 - Remote image reference (e.g., "registry:2", "ghcr.io/org/app:v1", "localhost:5000/app:latest").
#          Required.
#     $2 - Local image reference (e.g., "local/registry-proxy:pinned").
#          Required.
#
#   Return errors:
#     1 - Digests do not match, local image is absent, or platform not found in manifest.
#     255 - Invalid arguments, Docker command failure, or manifest parsing failure.
# shellcheck disable=SC2329
function docker_check_image_sha_equal() {
    local remote_image="${1:-}"
    local local_image="${2:-}"

    if str_empty "$remote_image"; then
        echo_error "Remote image not passed"
        return 255
    fi

    if str_empty "$local_image"; then
        echo_error "Local image not passed"
        return 255
    fi

    local local_inspect_json=""
    if ! local_inspect_json="$(docker image inspect "$local_image" 2>&1)"; then
        echo_warn "local image '$local_image' not found"
        return 1
    fi

    local local_info=""
    local local_id=""
    local local_descriptor_digest=""
    local local_os=""
    local local_arch=""
    local local_variant=""
    if ! local_info="$(jq -r '
        .[0]
        | [
            (.Id // ""),
            (.Descriptor.digest // ""),
            (.Os // ""),
            (.Architecture // ""),
            (.Variant // "")
        ]

        | join("|")
    ' <<<"$local_inspect_json" 2>/dev/null)"; then
        echo_error "Failed to parse local image inspect JSON for '${local_image}'"
        return 255
    fi

    IFS='|' read -r local_id local_descriptor_digest local_os local_arch local_variant <<< "$local_info"
    if [[ -z "$local_id" ]]; then
        echo_error "Local image '${local_image}' returned an empty ID"
        return 255
    fi

    local local_repo_digests=""
    local_repo_digests="$(jq -r '.[0].RepoDigests[]? | split("@")[1] // empty' <<<"$local_inspect_json" 2>/dev/null || true)"

    # 1. Fast path for containerd image store: check top-level remote index/manifest digest
    local remote_top_digest=""
    if remote_top_digest="$(docker buildx imagetools inspect "$remote_image" --format '{{.Manifest.Digest}}' 2>/dev/null)" && [[ -n "$remote_top_digest" ]]; then
        if [[ "$remote_top_digest" == "$local_id" || "$remote_top_digest" == "$local_descriptor_digest" ]]; then
            return 0
        fi
        if [[ -n "$local_repo_digests" ]] && grep -qxF "$remote_top_digest" <<< "$local_repo_digests"; then
            return 0
        fi
    fi

    local manifest=""
    local remote_config=""
    if ! manifest="$(docker manifest inspect "$remote_image" 2>&1)"; then
        echo_error "Failed to inspect remote manifest '${remote_image}': ${manifest}"
        return 255
    fi

    # Case 1: Single-architecture image manifest
    if ! remote_config="$(jq -r '.config.digest // empty' <<< "$manifest" 2>/dev/null)"; then
        echo_error "Failed to parse manifest JSON for '${remote_image}'"
        return 255
    fi

    if [[ -n "$remote_config" ]]; then
        [[ "$local_id" == "$remote_config" ]]
        return $?
    fi

    # Case 2: Multi-architecture manifest list / OCI index
    local platform_digest=""
    if ! platform_digest="$(jq -r \
        --arg os "$local_os" \
        --arg arch "$local_arch" \
        --arg variant "$local_variant" '
            .manifests[]?
            | select(
                .platform.os == $os
                and .platform.architecture == $arch
                and ((.platform.variant // "") == $variant or $variant == "")
            )
            | .digest
        ' <<< "$manifest" 2>/dev/null | head -n1)"; then
        echo_error "Failed to parse multi-arch manifest list for '${remote_image}'"
        return 255
    fi

    if [[ -z "$platform_digest" ]]; then
        return 1
    fi

    # Match if local containerd store holds single-platform manifest digest
    if [[ "$platform_digest" == "$local_id" || "$platform_digest" == "$local_descriptor_digest" ]]; then
        return 0
    fi

    # Strip tag/digest safely even when registry includes a port (e.g., host:5000/repo:tag)
    local remote_repo="$remote_image"
    remote_repo="${remote_repo%@*}"
    if [[ "${remote_repo##*/}" == *:* ]]; then
        remote_repo="${remote_repo%:*}"
    fi

    local platform_manifest=""
    if ! platform_manifest="$(docker manifest inspect "${remote_repo}@${platform_digest}" 2>&1)"; then
        echo_error "Failed to inspect platform manifest '${remote_repo}@${platform_digest}': ${platform_manifest}"
        return 255
    fi

    if ! remote_config="$(jq -r '.config.digest // empty' <<< "$platform_manifest" 2>/dev/null)"; then
        echo_error "Failed to parse platform manifest JSON for '${remote_repo}@${platform_digest}'"
        return 255
    fi

    if [[ -z "$remote_config" ]]; then
        echo_error "Empty config digest in platform manifest for '${remote_repo}@${platform_digest}'"
        return 255
    fi

    [[ "$local_id" == "$remote_config" ]]
    return $?
}
