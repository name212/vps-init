#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_BIN_NAME="docker-api-proxy"
# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_CONFIG_DIR="/etc/docker-api-proxy"

# Print release archive architecture name for the current machine.
# Returned value is one of CONST_DOCKER_API_PROXY_ARCH_* constants.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot detect machine architecture or architecture is unsupported.
# shellcheck disable=SC2329
function docker_api_proxy_arch() {
    local machine_arch=""
    if ! machine_arch="$(uname -m)"; then
        echo_error "Cannot detect machine architecture"
        return 1
    fi

    case "$machine_arch" in
        x86_64|amd64)
            echo -n "$CONST_DOCKER_API_PROXY_ARCH_AMD64"
            return 0
            ;;
        aarch64|arm64)
            echo -n "$CONST_DOCKER_API_PROXY_ARCH_ARM64"
            return 0
            ;;
        *)
            echo_error "Unsupported machine architecture '$machine_arch' for docker-api-proxy"
            return 1
            ;;
    esac
}

# Print warning shown to the user after first docker-api-proxy installation.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     Does not return errors.
# shellcheck disable=SC2329
function docker_api_proxy_print_first_install_notice() {
    local notice=""
    notice="$(
        cat <<__DOCKER_API_PROXY_FIRST_INSTALL_NOTICE__
Default user notice!!!
Out of the box, the bundled '/etc/docker-api-proxy/users.conf.yaml'
only configures the \`Checker\` user (\`healthChecker\` role) with a placeholder token.
You must edit '/etc/docker-api-proxy/users.conf.yaml'
to set strong tokens (minimum 16 characters)
and add your own users/roles (such as \`composeDeployer\` or \`root\`)

If you change app configuration or users configuration, please restar service:
  systemctl restart docker-api-proxy.service

For configure linux-user to use docker-api-proxy you can run:
  docker-api-proxy-prepare-user -l LINUX_USER -p PROXY_USER_FROM_CONFIG

For use automation scripts, please pass next envs before run docker command:
  DOCKER_HOST="HOST_OF_PROXY_FROM_APP_CONFIG" # by default unix:///run/docker-api-proxy/docker-api-proxy.socket
  DOCKER_CUSTOM_HEADERS="X-Auth-Token=TOKEN_FOR_PROXY_USER_FROM_CONFIG"
__DOCKER_API_PROXY_FIRST_INSTALL_NOTICE__
    )"

    echo_warn "$notice"
    return 0
}

# Extract docker-api-proxy bundle to a temporary directory, run its install script
# with FORCE_DO=true, remove temporary files, and print a first-install notice.
# The passed bundle file is never modified or removed.
#
#   Arguments:
#     $1 - Path to docker-api-proxy bundle (.tar.gz) file.
#          Required.
#     $2 - Whether this is a first installation.
#          Pass "true" to print first-install notice after success.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Bundle is missing, extraction failed, install script is missing or failed,
#         or temporary directory could not be created.
#     255 - Bundle path argument is empty.
# shellcheck disable=SC2329
function docker_api_proxy_install_from_bundle() {
    local bundle_path="${1:-}"
    local is_first_install="${2:-false}"

    if str_empty "$bundle_path"; then
        echo_error "Docker-api-proxy bundle path is empty"
        return 255
    fi

    if ! is_file_path_exists "$bundle_path"; then
        echo_error "Docker-api-proxy bundle '$bundle_path' not found or not a file"
        return 1
    fi

    local extract_tmp_dir=""
    if ! extract_tmp_dir="$(get_tmp_file_name "docker-api-proxy-bundle")"; then
        echo_error "Cannot create temp dir name for docker-api-proxy bundle extraction"
        return 1
    fi

    if ! mkdir -p "$extract_tmp_dir"; then
        echo_error "Cannot create temp dir '$extract_tmp_dir' for docker-api-proxy bundle extraction"
        return 1
    fi

    if ! tar -xzf "$bundle_path" -C "$extract_tmp_dir"; then
        echo_error "Cannot extract docker-api-proxy bundle '$bundle_path' to '$extract_tmp_dir'"
        rm -rf "$extract_tmp_dir" || true
        return 1
    fi

    local install_script="${extract_tmp_dir}/install/install.sh"
    if ! is_file_path_exists "$install_script"; then
        echo_error "Docker-api-proxy install script '$install_script' not found in bundle '$bundle_path'"
        rm -rf "$extract_tmp_dir" || true
        return 1
    fi

    echo_info "Install docker-api-proxy from bundle '$bundle_path'..."

    local install_ret="0"
    if FORCE_DO="true" bash "$install_script"; then
        install_ret="0"
    else
        install_ret="$?"
        echo_error "Docker-api-proxy install script failed with code ${install_ret}"
        rm -rf "$extract_tmp_dir" || true
        return 1
    fi

    if ! rm -rf "$extract_tmp_dir"; then
        echo_warn "Cannot remove temp dir '$extract_tmp_dir' with extracted docker-api-proxy bundle"
    fi

    echo_info "Docker-api-proxy installed! configuration of docker-api-proxy present in $CONST_DOCKER_API_PROXY_CONFIG_DIR"

    if str_eq "$is_first_install" "true"; then
        docker_api_proxy_print_first_install_notice
    fi

    return 0
}

# Install or upgrade docker-api-proxy from a user-provided bundle or from a GitHub release.
# When a bundle path is passed, it is used as-is and never removed. When only a version is
# passed, the installed binary version is compared and the release bundle is downloaded
# only when installation or upgrade is required.
#
#   Arguments:
#     $1 - Docker-api-proxy version to install (for example v0.4.0).
#          Optional. Default: ""
#     $2 - Path to local docker-api-proxy bundle (.tar.gz) file.
#          Optional. Default: ""
#
#   Return errors:
#     1 - Architecture detection, bundle download, or installation failed.
#     255 - Invalid internal call state.
# shellcheck disable=SC2329
function docker_api_proxy_apply() {
    local version="${1:-}"
    local bundle_path="${2:-}"

    if str_empty "$version" && str_empty "$bundle_path"; then
        echo_info "Docker-api-proxy version and bundle path are not set. Skip docker-api-proxy setup"
        return 0
    fi

    local is_first_install="false"
    if ! command -v "$CONST_DOCKER_API_PROXY_BIN_NAME" > /dev/null 2>&1; then
        is_first_install="true"
    fi

    local download_tmp_dir=""
    local install_bundle_path="$bundle_path"

    if ! str_empty "$bundle_path"; then
        echo_info "Docker-api-proxy bundle path '$bundle_path' is set. Install from local bundle"
    else
        local installed_version=""
        if str_eq "$is_first_install" "false"; then
            if ! installed_version="$("$CONST_DOCKER_API_PROXY_BIN_NAME" -v)"; then
                echo_error "Cannot get installed docker-api-proxy version"
                return 1
            fi
            installed_version="$(trim_spaces "$installed_version")"

            if str_eq "$version" "$installed_version"; then
                echo_info "Docker-api-proxy version '$version' is in sync with installed version '$installed_version'"
                return 0
            fi

            echo_info "Docker-api-proxy installed version '${installed_version}' differs from requested '${version}'. Upgrade required"
        else
            echo_warn "Docker-api-proxy binary not found. First installation will be performed"
        fi

        local arch=""
        if ! arch="$(docker_api_proxy_arch)"; then
            echo_error "Cannot determine architecture for docker-api-proxy download"
            return 1
        fi

        local bundle_url="https://github.com/name212/docker-api-proxy/releases/download/${version}/docker-api-proxy-linux-${arch}.tar.gz"

        if ! download_tmp_dir="$(get_tmp_file_name "docker-api-proxy-download")"; then
            echo_error "Cannot create temp dir name for docker-api-proxy bundle download"
            return 1
        fi

        if ! mkdir -p "$download_tmp_dir"; then
            echo_error "Cannot create temp dir '$download_tmp_dir' for docker-api-proxy bundle download"
            return 1
        fi

        install_bundle_path="${download_tmp_dir}/docker-api-proxy-linux-${arch}.tar.gz"

        echo_info "Download docker-api-proxy bundle from '$bundle_url'..."
        if ! download_url "$bundle_url" "$install_bundle_path"; then
            echo_error "Cannot download docker-api-proxy bundle from '$bundle_url'"
            rm -rf "$download_tmp_dir" || true
            return 1
        fi
    fi

    local install_ret="0"
    if docker_api_proxy_install_from_bundle "$install_bundle_path" "$is_first_install"; then
        install_ret="0"
    else
        install_ret="$?"
        if ! str_empty "$download_tmp_dir"; then
            rm -rf "$download_tmp_dir" || true
        fi
        echo_error "Cannot install docker-api-proxy from bundle '$install_bundle_path'"
        return "$install_ret"
    fi

    if ! str_empty "$download_tmp_dir"; then
        if ! rm -rf "$download_tmp_dir"; then
            echo_warn "Cannot remove temp dir '$download_tmp_dir' with downloaded docker-api-proxy bundle"
        fi
    fi

    return 0
}
