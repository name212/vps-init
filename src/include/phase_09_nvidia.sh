#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
PHASES_WITH_INDEX["nvidia"]="09"

# shellcheck disable=SC2034
CONST_NVIDIA_DRIVER_PKG_ARG="--nvidia-driver-package"
# shellcheck disable=SC2034
CONST_NVIDIA_DRIVER_PKG_ENV="NVIDIA_DRIVER_PACKAGE"
# shellcheck disable=SC2034
CONST_NVIDIA_DEFAULT_DRIVER_PKG="nvidia-driver-570-server"

# shellcheck disable=SC2034
CONST_NVIDIA_INSTALL_CTK_ARG="--nvidia-install-container-toolkit"
# shellcheck disable=SC2034
CONST_NVIDIA_INSTALL_CTK_ENV="NVIDIA_INSTALL_CONTAINER_TOOLKIT"

# shellcheck disable=SC2034
CONST_NVIDIA_CONFIGURE_RUNTIME_ARG="--nvidia-configure-container-runtime"
# shellcheck disable=SC2034
CONST_NVIDIA_CONFIGURE_RUNTIME_ENV="NVIDIA_CONFIGURE_CONTAINER_RUNTIME"

# shellcheck disable=SC2034
CONST_NVIDIA_POWER_LIMIT_ARG="--nvidia-power-limit"
# shellcheck disable=SC2034
CONST_NVIDIA_POWER_LIMIT_ENV="NVIDIA_POWER_LIMIT"

# shellcheck disable=SC2034
CONST_NVIDIA_CTK_BASE_URL="https://nvidia.github.io/libnvidia-container"
# shellcheck disable=SC2034
CONST_NVIDIA_CTK_GPG_URL="${CONST_NVIDIA_CTK_BASE_URL}/gpgkey"
# shellcheck disable=SC2034
CONST_NVIDIA_CTK_REPO_URL="${CONST_NVIDIA_CTK_BASE_URL}/stable/deb/nvidia-container-toolkit.list"

# shellcheck disable=SC2034
CONST_NVIDIA_CTK_KEYRING_PATH="/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg"
# shellcheck disable=SC2034
CONST_NVIDIA_CTK_SOURCES_PATH="/etc/apt/sources.list.d/nvidia-container-toolkit.list"
# shellcheck disable=SC2034
CONST_NVIDIA_CTK_RUNTIME_CONF="/etc/nvidia-container-runtime/config.toml"
# shellcheck disable=SC2034
CONST_NVIDIA_CDI_SPEC_PATH="/etc/cdi/nvidia.yaml"
# shellcheck disable=SC2034
CONST_NVIDIA_POWER_LIMIT_SERVICE="/etc/systemd/system/nvidia-power-limit.service"

# Check whether any requested NVIDIA setup steps still need to be applied.
#
#   Arguments:
#     $1 - NVIDIA driver package name.
#          Required.
#     $2 - Install container toolkit flag ("true" or "false").
#          Required.
#     $3 - Configure container runtime flag ("true" or "false").
#          Required.
#     $4 - Optional power limit in watts.
#          Optional. Default: ""
#
#   Return errors:
#     0 - Setup is already complete (nothing pending).
#     1 - One or more requested setup steps are not configured yet.
# shellcheck disable=SC2329
function __nvidia_has_pending_setup() {
    local driver_pkg="$1"
    local install_ctk="$2"
    local configure_runtime="$3"
    local power_limit="${4:-}"

    local kernel_ver=""
    if ! kernel_ver="$(get_running_kernel_version)"; then
        return 1
    fi

    if ! check_packages_installed "build-essential" "dkms" "linux-headers-${kernel_ver}" "$driver_pkg" > /dev/null 2>&1; then
        return 1
    fi

    if str_eq "$install_ctk" "true"; then
        if ! check_packages_installed "nvidia-container-toolkit" > /dev/null 2>&1; then
            return 1
        fi
    fi

    if str_eq "$configure_runtime" "true"; then
        if ! is_file_path_exists "$CONST_NVIDIA_CTK_RUNTIME_CONF" || ! is_file_path_exists "$CONST_NVIDIA_CDI_SPEC_PATH"; then
            return 1
        fi
    fi

    if ! str_empty "$power_limit"; then
        if ! is_file_path_exists "$CONST_NVIDIA_POWER_LIMIT_SERVICE"; then
            return 1
        fi
        if ! grep -q "ExecStart=/usr/bin/nvidia-smi -pl ${power_limit}$" "$CONST_NVIDIA_POWER_LIMIT_SERVICE" 2>/dev/null; then
            return 1
        fi
    fi

    return 0
}

# Print generic BIOS prerequisites warning and require explicit interactive confirmation.
# Always prompts interactively regardless of --not-ask / NOT_ASK.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - User declined to continue.
#     254 - Cannot read user input.
# shellcheck disable=SC2329
function __nvidia_confirm_bios_prerequisites() {
    echo ""
    echo_warn "====================================================================="
    echo_warn "WARNING: Ensure motherboard BIOS settings are configured BEFORE setup!"
    echo_warn "For multi-GPU setups with high VRAM and NVLink/P2P, verify:"
    echo_warn "  1. Above 4G Decoding: Enabled"
    echo_warn "  2. Resizable BAR (ReBAR): Enabled"
    echo_warn "  3. IOMMU: Disabled (or passthrough mode iommu=pt in kernel args)"
    echo_warn "  4. PCIe ACS (Access Control Services): Disabled if direct P2P/NVLink is used"
    echo_warn "Changing these options after driver installation may require initramfs rebuild or cause BAR allocation errors."
    echo_warn "====================================================================="
    echo ""

    if ! ask_user "BIOS prerequisites are configured and you want to continue NVIDIA setup?" "$CONST_ASK_VAL"; then
        echo_error "NVIDIA setup aborted by user until BIOS prerequisites are verified"
        return 1
    fi

    return 0
}

# Install kernel headers, build tools, and the specified NVIDIA server driver package.
#
#   Arguments:
#     $1 - NVIDIA driver package name (e.g. "nvidia-driver-570-server").
#          Optional. Default: CONST_NVIDIA_DEFAULT_DRIVER_PKG
#
#   Return errors:
#     1 - Package manager is not apt or package installation failed.
# shellcheck disable=SC2329
function __nvidia_install_driver() {
    local driver_pkg="${1:-$CONST_NVIDIA_DEFAULT_DRIVER_PKG}"

    local pkg_manager=""
    if ! pkg_manager="$(get_package_manager)"; then
        echo_error "Cannot resolve package manager for NVIDIA driver installation"
        return 1
    fi

    if ! str_eq "$pkg_manager" "$SYS_PACKAGES_ENGINE_APT"; then
        echo_error "NVIDIA phase currently supports only '${SYS_PACKAGES_ENGINE_APT}', got '${pkg_manager}'"
        return 1
    fi

    local kernel_ver=""
    if ! kernel_ver="$(get_running_kernel_version)"; then
        echo_error "Cannot resolve running kernel version for linux-headers"
        return 1
    fi

    local -a packages=(
        "build-essential"
        "dkms"
        "linux-headers-${kernel_ver}"
        "$driver_pkg"
    )

    if check_packages_installed "${packages[@]}"; then
        echo_info "NVIDIA driver packages (${packages[*]}) are already installed"
        return 0
    fi

    echo_info "Install NVIDIA driver packages: ${packages[*]}..."
    if ! install_packages "${packages[@]}"; then
        echo_error "Failed to install NVIDIA driver packages"
        return 1
    fi

    echo_info "NVIDIA driver packages installed!"
    return 0
}

# Configure APT repository and install nvidia-container-toolkit.
#
#   Arguments:
#     $1 - Not-ask marker (CONST_NOT_ASK_VAL or CONST_ASK_VAL) passed to sync_file_content.
#          Optional. Default: CONST_ASK_VAL
#
#   Return errors:
#     1 - GPG key download, repository sync, or package installation failed.
# shellcheck disable=SC2329
function __nvidia_install_container_toolkit() {
    local not_ask="${1:-$CONST_ASK_VAL}"

    if check_packages_installed "nvidia-container-toolkit"; then
        echo_info "nvidia-container-toolkit is already installed"
        return 0
    fi

    if ! install -m 0755 -d "/usr/share/keyrings"; then
        echo_error "Cannot ensure /usr/share/keyrings directory"
        return 1
    fi

    local tmp_gpg=""
    if ! tmp_gpg="$(create_tmp_file "nvidia-ctk-gpg")"; then
        echo_error "Cannot create temporary file for NVIDIA GPG key"
        return 1
    fi

    echo_info "Download NVIDIA Container Toolkit GPG key from '${CONST_NVIDIA_CTK_GPG_URL}'..."
    if ! download_url "$CONST_NVIDIA_CTK_GPG_URL" "$tmp_gpg"; then
        delete_file "$tmp_gpg" || true
        echo_error "Cannot download NVIDIA Container Toolkit GPG key"
        return 1
    fi

    if ! gpg --batch --yes --dearmor -o "$CONST_NVIDIA_CTK_KEYRING_PATH" "$tmp_gpg"; then
        delete_file "$tmp_gpg" || true
        echo_error "Cannot dearmor NVIDIA Container Toolkit GPG key"
        return 1
    fi
    delete_file "$tmp_gpg" || true

    if ! chmod 0644 "$CONST_NVIDIA_CTK_KEYRING_PATH"; then
        echo_error "Cannot chmod '${CONST_NVIDIA_CTK_KEYRING_PATH}'"
        return 1
    fi

    local tmp_repo=""
    if ! tmp_repo="$(create_tmp_file "nvidia-ctk-repo")"; then
        echo_error "Cannot create temporary file for NVIDIA repository list"
        return 1
    fi

    if ! download_url "$CONST_NVIDIA_CTK_REPO_URL" "$tmp_repo"; then
        delete_file "$tmp_repo" || true
        echo_error "Cannot download NVIDIA Container Toolkit repository list"
        return 1
    fi

    local raw_repo_content=""
    if ! raw_repo_content="$(cat "$tmp_repo")"; then
        delete_file "$tmp_repo" || true
        echo_error "Cannot read downloaded NVIDIA repository list"
        return 1
    fi
    delete_file "$tmp_repo" || true

    local proto="https://"
    local repo_content=""
    repo_content="${raw_repo_content//deb ${proto}/deb [signed-by=${CONST_NVIDIA_CTK_KEYRING_PATH}] ${proto}}"

    if ! sync_file_content "$repo_content" "$CONST_NVIDIA_CTK_SOURCES_PATH" "NVIDIA Container Toolkit apt repository" "$not_ask"; then
        echo_error "Cannot sync '${CONST_NVIDIA_CTK_SOURCES_PATH}'"
        return 1
    fi

    if ! install_packages "nvidia-container-toolkit"; then
        echo_error "Cannot install nvidia-container-toolkit"
        return 1
    fi

    echo_info "nvidia-container-toolkit installed!"
    return 0
}

# Configure Docker runtime for NVIDIA, enable no-cgroups for unprivileged/cap_drop containers,
# and generate CDI specifications when the NVIDIA kernel module is active.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Docker is missing, runtime configuration failed, or Docker daemon restart failed.
# shellcheck disable=SC2329
function __nvidia_configure_docker_runtime() {
    if ! command -v docker > /dev/null 2>&1; then
        echo_error "Docker is not installed. Enable docker phase or install Docker first"
        return 1
    fi

    if ! command -v nvidia-ctk > /dev/null 2>&1; then
        echo_error "nvidia-ctk binary not found. Install container toolkit first"
        return 1
    fi

    echo_info "Configure NVIDIA runtime for Docker..."
    if ! nvidia-ctk runtime configure --runtime=docker; then
        echo_error "Failed to configure NVIDIA runtime for Docker"
        return 1
    fi

    if is_file_path_exists "$CONST_NVIDIA_CTK_RUNTIME_CONF"; then
        echo_info "Set no-cgroups = true in '${CONST_NVIDIA_CTK_RUNTIME_CONF}' for restricted/non-root containers..."
        if ! nvidia-ctk config --in-place --set nvidia-container-runtime.no-cgroups=true; then
            echo_error "Failed to set no-cgroups=true in '${CONST_NVIDIA_CTK_RUNTIME_CONF}'"
            return 1
        fi
    fi

    if command -v nvidia-smi > /dev/null 2>&1 && nvidia-smi > /dev/null 2>&1; then
        if ! install -m 0755 -d "/etc/cdi"; then
            echo_error "Cannot ensure /etc/cdi directory"
            return 1
        fi

        echo_info "Generate NVIDIA CDI specification at '${CONST_NVIDIA_CDI_SPEC_PATH}'..."
        if ! nvidia-ctk cdi generate --output="$CONST_NVIDIA_CDI_SPEC_PATH"; then
            echo_error "Failed to generate NVIDIA CDI specification"
            return 1
        fi
    else
        echo_warn "NVIDIA driver module is not active yet (reboot required before CDI generation)!"
        echo_warn "After rebooting the host, run: sudo nvidia-ctk cdi generate --output=${CONST_NVIDIA_CDI_SPEC_PATH}"
        sleep 5
    fi

    if ! docker_restart_daemon ""; then
        echo_error "Failed to restart Docker daemon after NVIDIA runtime configuration"
        return 1
    fi

    echo_info "Docker NVIDIA runtime configured!"
    return 0
}

# Create and enable a systemd oneshot service to set persistence mode and GPU TDP limit on boot.
#
#   Arguments:
#     $1 - Power limit in watts (positive integer, e.g. "280").
#          Required.
#     $2 - Not-ask marker (CONST_NOT_ASK_VAL or CONST_ASK_VAL) passed to sync_file_content.
#          Optional. Default: CONST_ASK_VAL
#
#   Return errors:
#     1 - Service unit sync, daemon-reload, or service enablement failed.
#     255 - Power limit argument is empty or not a positive integer.
# shellcheck disable=SC2329
function __nvidia_configure_power_limit_service() {
    local power_limit="${1:-}"
    local not_ask="${2:-$CONST_ASK_VAL}"

    if ! power_limit="$(is_number_positive "$power_limit")"; then
        echo_error "Invalid NVIDIA power limit '${power_limit}'"
        return 255
    fi

    local unit_content=""
    unit_content="$(
        cat <<EOF
[Unit]
Description=Set NVIDIA GPU Persistence Mode and Power Limit (${power_limit}W)
After=nvidia-persistenced.service
Wants=nvidia-persistenced.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/bin/nvidia-smi -pm 1
ExecStart=/usr/bin/nvidia-smi -pl ${power_limit}

[Install]
WantedBy=multi-user.target
EOF
    )"

    local sync_ret="0"
    if sync_file_content_with_diff_ret_code "$unit_content" "$CONST_NVIDIA_POWER_LIMIT_SERVICE" "NVIDIA power limit systemd unit" "$not_ask"; then
        sync_ret="0"
    else
        sync_ret="$?"
    fi

    if num_eq "$sync_ret" "255"; then
        echo_error "Cannot sync '${CONST_NVIDIA_POWER_LIMIT_SERVICE}'"
        return 1
    fi

    if ! set_path_perm_with_owner "$CONST_NVIDIA_POWER_LIMIT_SERVICE" "644" "root:root"; then
        echo_error "Cannot set permissions on '${CONST_NVIDIA_POWER_LIMIT_SERVICE}'"
        return 1
    fi

    if num_eq "$sync_ret" "1"; then
        if ! systemctl daemon-reload; then
            echo_error "Cannot reload systemd daemon"
            return 1
        fi
    fi

    if nvidia-smi > /dev/null 2>&1; then
        if ! systemctl_enable_service "nvidia-power-limit.service"; then
            echo_error "Cannot enable and start nvidia-power-limit.service"
            return 1
        fi
    else
        if ! systemctl enable "nvidia-power-limit.service"; then
            echo_error "Cannot enable nvidia-power-limit.service"
            return 1
        fi
        echo_warn "NVIDIA driver is not loaded yet; nvidia-power-limit.service will apply ${power_limit}W after reboot"
    fi

    echo_info "NVIDIA power limit (${power_limit}W) configured!"
    return 0
}

# Phase execution entrypoint for NVIDIA GPU drivers, Container Toolkit, Docker runtime, and TDP limit.
#
#   Arguments:
#     $@ - Forwarded CLI arguments after global flags.
#
#   Envs:
#     NVIDIA_DRIVER_PACKAGE=pkg - Driver package to install (default: nvidia-driver-570-server).
#     NVIDIA_INSTALL_CONTAINER_TOOLKIT=true - Install nvidia-container-toolkit.
#     NVIDIA_CONFIGURE_CONTAINER_RUNTIME=true - Configure Docker NVIDIA runtime, no-cgroups=true, and CDI specs.
#     NVIDIA_POWER_LIMIT=watts - Optional GPU power limit in watts configured via systemd.
#
#   Return errors:
#     1 - Argument validation, BIOS confirmation, driver installation, toolkit/runtime setup, or power limit setup failed.
# shellcheck disable=SC2329
function phase_nvidia_run() {
    echo_info "Configure NVIDIA GPU stack..."

    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    local driver_pkg=""
    if ! driver_pkg="$(extract_value_argument_no_validate "$CONST_NVIDIA_DRIVER_PKG_ARG" "$CONST_NVIDIA_DRIVER_PKG_ENV" "$@")"; then
        echo_error "Cannot parse NVIDIA driver package argument"
        return 1
    fi
    if str_empty "$driver_pkg"; then
        driver_pkg="$CONST_NVIDIA_DEFAULT_DRIVER_PKG"
    fi

    local install_ctk="false"
    if arg_flag_is_set "$CONST_NVIDIA_INSTALL_CTK_ARG" "$CONST_NVIDIA_INSTALL_CTK_ENV" "$@"; then
        install_ctk="true"
    fi

    local configure_runtime="false"
    if arg_flag_is_set "$CONST_NVIDIA_CONFIGURE_RUNTIME_ARG" "$CONST_NVIDIA_CONFIGURE_RUNTIME_ENV" "$@"; then
        configure_runtime="true"
    fi

    local power_limit=""
    if ! power_limit="$(extract_value_argument "$CONST_NVIDIA_POWER_LIMIT_ARG" "$CONST_NVIDIA_POWER_LIMIT_ENV" "validate_arg_number_optional" "$@")"; then
        echo_error "Invalid NVIDIA power limit value"
        return 1
    fi

    if ! str_empty "$power_limit"; then
        if ! power_limit="$(is_number_positive "$power_limit")"; then
            echo_error "NVIDIA power limit '${power_limit}' must be a positive integer"
            return 1
        fi
    fi

    if ! __nvidia_has_pending_setup "$driver_pkg" "$install_ctk" "$configure_runtime" "$power_limit"; then
        if ! __nvidia_confirm_bios_prerequisites; then
            return 1
        fi
    else
        echo_info "Requested NVIDIA setup components are already present; skipping BIOS confirmation prompt"
    fi

    if ! __nvidia_install_driver "$driver_pkg"; then
        return 1
    fi

    if str_eq "$install_ctk" "true"; then
        if ! __nvidia_install_container_toolkit "$not_ask"; then
            return 1
        fi
    fi

    if str_eq "$configure_runtime" "true"; then
        if ! __nvidia_configure_docker_runtime; then
            return 1
        fi
    fi

    if ! str_empty "$power_limit"; then
        if ! __nvidia_configure_power_limit_service "$power_limit" "$not_ask"; then
            return 1
        fi
    fi

    if ! nvidia-smi > /dev/null 2>&1; then
        echo ""
        echo_warn "====================================================================="
        echo_warn "ACTION REQUIRED AFTER REBOOT:"
        echo_warn "NVIDIA kernel module is not active yet. Reboot the server first:"
        echo_warn "  sudo reboot"
        echo_warn "After rebooting, run:"
        echo_warn "  sudo nvidia-ctk cdi generate --output=${CONST_NVIDIA_CDI_SPEC_PATH}"
        echo_warn "  nvidia-smi topo -m"
        echo_warn "====================================================================="
        echo ""
        sleep 5
    else
        echo_info "Current NVIDIA topology:"
        nvidia-smi topo -m || true
    fi

    echo_info "NVIDIA configuration phase completed!"
    return 0
}

# Print CLI and ENV usage help for the NVIDIA phase.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     0 - Always succeeds.
# shellcheck disable=SC2329
function phase_nvidia_help() {
    echo -n "
    Install NVIDIA server GPU drivers, optionally install NVIDIA Container Toolkit,
    configure Docker runtime (with CDI and no-cgroups for restricted/non-root containers),
    and set a persistent GPU power limit.
    Options:
      ${CONST_NVIDIA_DRIVER_PKG_ARG} PACKAGE
        NVIDIA driver apt package to install (default: ${CONST_NVIDIA_DEFAULT_DRIVER_PKG}).
        Optional.
        Can be provided with env ${CONST_NVIDIA_DRIVER_PKG_ENV}.

      ${CONST_NVIDIA_INSTALL_CTK_ARG}
        Install nvidia-container-toolkit package and apt repository.
        Optional.
        Can be provided with env ${CONST_NVIDIA_INSTALL_CTK_ENV}=true.

      ${CONST_NVIDIA_CONFIGURE_RUNTIME_ARG}
        Configure Docker runtime for NVIDIA, enable no-cgroups=true, and generate
        CDI specs at ${CONST_NVIDIA_CDI_SPEC_PATH}. When omitted, existing runtime config is untouched.
        Optional.
        Can be provided with env ${CONST_NVIDIA_CONFIGURE_RUNTIME_ENV}=true.

      ${CONST_NVIDIA_POWER_LIMIT_ARG} WATTS
        Configure a systemd service to enable persistence mode and cap GPU TDP (e.g. 280).
        Optional.
        Can be provided with env ${CONST_NVIDIA_POWER_LIMIT_ENV}.
"
}

# Echo the environment variable name that disables this phase when set to "true".
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     0 - Always succeeds.
# shellcheck disable=SC2329
function phase_nvidia_disable_env() {
    echo -n "DISABLE_NVIDIA"
}
