#!/usr/bin/env bash

set -Eeuo pipefail

COMMANDS_LIST+=("upgrade_pkgs")

# Get the version of the currently running kernel.
# Writes the version string to stdout without a trailing newline.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot get running kernel version.
# shellcheck disable=SC2329
function get_running_kernel_version() {
    local kernel_version=""
    if ! kernel_version="$(uname -r)"; then
        echo_error "Cannot get running kernel version"
        return 1
    fi

    kernel_version="$(trim_spaces "$kernel_version")"

    if str_empty "$kernel_version"; then
        echo_error "Running kernel version is empty"
        return 1
    fi

    echo -n "$kernel_version"
    return 0
}

# Find the latest installed kernel version.
# Looks at /boot/vmlinuz-* first and falls back to installed dpkg linux-image packages.
# Writes the version string to stdout without a trailing newline.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot find installed kernel versions or sort them.
# shellcheck disable=SC2329
function get_latest_installed_kernel_version() {
    local -a installed_kernel_versions=()

    local kernel_file=""
    for kernel_file in /boot/vmlinuz-*; do
        if [ ! -e "$kernel_file" ]; then
            continue
        fi

        local kernel_version="${kernel_file#/boot/vmlinuz-}"
        if ! str_empty "$kernel_version"; then
            installed_kernel_versions+=("$kernel_version")
        fi
    done

    if is_array_empty "installed_kernel_versions" && command -v dpkg-query &> /dev/null; then
        local dpkg_out=""
        if dpkg_out="$(dpkg-query -W -f='${Package}\n' 'linux-image-*' 2>/dev/null)"; then
            local pkg_name=""
            while IFS= read -r pkg_name; do
                if [[ "$pkg_name" =~ ^linux-image-[0-9] ]]; then
                    installed_kernel_versions+=("${pkg_name#linux-image-}")
                fi
            done <<< "$dpkg_out"
        fi
    fi

    if is_array_empty "installed_kernel_versions"; then
        echo_error "Not found any installed kernel versions"
        return 1
    fi

    local latest_kernel_version=""
    if ! latest_kernel_version="$(printf '%s\n' "${installed_kernel_versions[@]}" | sort -V | tail -n 1)"; then
        echo_error "Cannot sort installed kernel versions"
        return 1
    fi

    latest_kernel_version="$(trim_spaces "$latest_kernel_version")"

    if str_empty "$latest_kernel_version"; then
        echo_error "Latest installed kernel version is empty"
        return 1
    fi

    echo -n "$latest_kernel_version"
    return 0
}

# Check whether running and installed sshd versions differ and suggest restart.
# User decline or sshd restart failure does not produce an error.
#
#   Arguments:
#     $1 - not_ask value returned by parse_not_ask.
#          Optional. Default: "no"
#
#   Return errors:
#     Always returns 0.
# shellcheck disable=SC2329
function upgrade_pkgs_check_sshd_restart() {
    local not_ask="${1:-no}"

    local running_sshd_version=""
    if ! running_sshd_version="$(get_running_sshd_version)"; then
        echo_warn "Cannot get running sshd version. Skip sshd restart check"
        return 0
    fi

    local installed_sshd_version=""
    if ! installed_sshd_version="$(get_installed_sshd_version)"; then
        echo_warn "Cannot get installed sshd version. Skip sshd restart check"
        return 0
    fi

    if str_eq "$running_sshd_version" "$installed_sshd_version"; then
        echo_info "Running sshd version is up to date: $running_sshd_version"
        return 0
    fi

    echo_warn "Running sshd version '$running_sshd_version' differs from installed '$installed_sshd_version'"

    if ask_user "Restart sshd service to use installed version '$installed_sshd_version'?" "$not_ask"; then
        echo_info "Restart sshd service..."
        if ! sshd_restart; then
            echo_warn "Cannot restart sshd service"
            return 0
        fi
        echo_info "SSHD service restarted!"
        return 0
    fi

    echo_info "SSHD restart declined by user"
    return 0
}

# Run package upgrade and post-upgrade kernel/sshd checks.
#
#   Arguments:
#     $@ - Command-specific CLI arguments.
#
#   Return errors:
#     1 - Package upgrade failed.
# shellcheck disable=SC2329
function __cmd_upgrade_pkgs_run() {
    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    echo_info "Upgrade all packages..."
    if ! upgrade_all_packages; then
        echo_error "Packages not upgraded"
        return 1
    fi
    echo_info "All packages upgraded!"

    local running_kernel_version=""
    if ! running_kernel_version="$(get_running_kernel_version)"; then
        echo_warn "Cannot get current running kernel version. Skip kernel check"
    fi

    local latest_kernel_version=""
    if ! latest_kernel_version="$(get_latest_installed_kernel_version)"; then
        echo_warn "Cannot get latest installed kernel version. Skip kernel check"
    fi

    if ! str_empty "$running_kernel_version" && ! str_empty "$latest_kernel_version" && ! str_eq "$running_kernel_version" "$latest_kernel_version"; then
        echo_warn "Running kernel '$running_kernel_version' differs from latest installed '$latest_kernel_version'"

        if ask_user "Reboot host to use latest installed kernel '$latest_kernel_version'?" "$not_ask"; then
            echo_info "Reboot host..."
            if ! reboot; then
                echo_warn "Cannot reboot host"
            fi
            return 0
        fi

        echo_info "Reboot declined by user"

        echo_info "Check sshd version..."
        upgrade_pkgs_check_sshd_restart "$not_ask"
        return 0
    fi

    if ! str_empty "$running_kernel_version" && ! str_empty "$latest_kernel_version"; then
        echo_info "Kernel is up to date: $running_kernel_version"
    fi

    echo_info "Check sshd version..."
    upgrade_pkgs_check_sshd_restart "$not_ask"
    return 0
}

# Command execution entrypoint for upgrade_pkgs alias.
#
#   Arguments:
#     $@ - Command-specific CLI arguments.
#
#   Return errors:
#     1 - Package upgrade failed.
# shellcheck disable=SC2329
function cmd_upgrade_pkgs_run() {
    __cmd_upgrade_pkgs_run "$@"
}

# Print CLI and ENV usage help for upgrade_pkgs command.
#
#   Arguments:
#     No arguments
# shellcheck disable=SC2329
function cmd_upgrade_pkgs_help() {
    echo -n "
    Upgrade all packages. If upgrade succeeds, check running and latest installed
    kernel versions and suggest reboot if they differ. Also check running and
    installed sshd versions and suggest sshd restart if they differ.
    No command options.
"
}
