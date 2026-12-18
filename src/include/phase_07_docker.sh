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
CONST_DOCKER_REGISTRY_PROXY_USERNAME_ARG="--docker-registry-proxy-username"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_USERNAME_ENV="DOCKER_REGISTRY_USERNAME"

# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_TOKEN_ARG="--docker-registry-proxy-token"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_TOKEN_ENV="DOCKER_REGISTRY_TOKEN"

# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_VERSION_ARG="--docker-api-proxy-version"
# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_VERSION_ENV="DOCKER_API_PROXY_VERSION"

# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_BUNDLE_PATH_ARG="--docker-api-proxy-bundle-path"
# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_BUNDLE_PATH_ENV="DOCKER_API_PROXY_BUNDLE_PATH"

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

    local registry_proxy_configure="false"
    if arg_flag_is_set "$CONST_DOCKER_REGISTRY_PROXY_CONFIGURE_ARG" "$CONST_DOCKER_REGISTRY_CONFIGURE_ENV" "$@"; then
        registry_proxy_configure="true"
    fi

    local registry_proxy_username=""
    if ! registry_proxy_username="$(extract_value_argument_no_validate "$CONST_DOCKER_REGISTRY_PROXY_USERNAME_ARG" "$CONST_DOCKER_REGISTRY_PROXY_USERNAME_ENV" "$@")"; then
        echo_error "Cannot parse docker registry proxy username"
        return 1
    fi

    local registry_proxy_token=""
    if ! registry_proxy_token="$(extract_value_argument_no_validate "$CONST_DOCKER_REGISTRY_PROXY_TOKEN_ARG" "$CONST_DOCKER_REGISTRY_PROXY_TOKEN_ENV" "$@")"; then
        echo_error "Cannot parse docker registry proxy token"
        return 1
    fi

    local docker_api_proxy_version=""
    if ! docker_api_proxy_version="$(extract_value_argument_no_validate "$CONST_DOCKER_API_PROXY_VERSION_ARG" "$CONST_DOCKER_API_PROXY_VERSION_ENV" "$@")"; then
        echo_error "Cannot parse docker-api-proxy version"
        return 1
    fi

    local docker_api_proxy_bundle_path=""
    if ! docker_api_proxy_bundle_path="$(extract_value_argument_no_validate "$CONST_DOCKER_API_PROXY_BUNDLE_PATH_ARG" "$CONST_DOCKER_API_PROXY_BUNDLE_PATH_ENV" "$@")"; then
        echo_error "Cannot parse docker-api-proxy bundle path"
        return 1
    fi

    if ! str_empty "$registry_proxy_username" && str_empty "$registry_proxy_token"; then
        echo_error "Docker registry proxy token is required when username is set"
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

    if ! docker_registry_proxy_apply "$registry_proxy_tag" "$registry_proxy_configure" "$registry_proxy_username" "$registry_proxy_token" "$not_ask"; then
        echo_error "Cannot apply docker registry proxy configuration"
        return 1
    fi

    if ! docker_api_proxy_apply "$docker_api_proxy_version" "$docker_api_proxy_bundle_path"; then
        echo_error "Cannot apply docker-api-proxy configuration"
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

    $CONST_DOCKER_REGISTRY_PROXY_CONFIGURE_ARG
      Configure docker daemon registry-mirrors to use docker registry proxy when set to true
      Any other value removes proxy mirror from docker daemon configuration
      Optional.
      Can be provided with env $CONST_DOCKER_REGISTRY_CONFIGURE_ENV

    $CONST_DOCKER_REGISTRY_PROXY_USERNAME_ARG USERNAME
      Username for docker registry proxy authentication
      Requires $CONST_DOCKER_REGISTRY_PROXY_TOKEN_ARG to be set
      Optional.
      Can be provided with env $CONST_DOCKER_REGISTRY_PROXY_USERNAME_ENV

    $CONST_DOCKER_REGISTRY_PROXY_TOKEN_ARG TOKEN
      Token (password) for docker registry proxy authentication
      Optional.
      Can be provided with env $CONST_DOCKER_REGISTRY_PROXY_TOKEN_ENV

    $CONST_DOCKER_API_PROXY_VERSION_ARG VERSION
      Version of docker-api-proxy to install or upgrade (for example v0.4.0)
      Optional.
      Can be provided with env $CONST_DOCKER_API_PROXY_VERSION_ENV

    $CONST_DOCKER_API_PROXY_BUNDLE_PATH_ARG PATH
      Path to local docker-api-proxy bundle (.tar.gz) file to install
      Optional.
      Can be provided with env $CONST_DOCKER_API_PROXY_BUNDLE_PATH_ENV
"
 }

# shellcheck disable=SC2329
function phase_docker_disable_env() {
    echo -n "DISABLE_DOCKER"
}