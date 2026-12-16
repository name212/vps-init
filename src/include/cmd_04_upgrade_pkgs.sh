#!/usr/bin/env bash

set -Eeuo pipefail

COMMANDS_LIST+=("upgrade_pkgs")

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

    echo_info "Cleanup packages cache..."

    echo_info "Disk usage for / before cleanup:"
    if ! df -h /; then
        echo_warn "Cannot get disk usage for /"
    fi

    if ! cleanup_packages_cache; then
        echo_warn "Cannot cleanup packages cache. Continue..."
    else
        echo_info "Packages cache cleaned!"
        echo_info "Disk usage for / after cleanup:"
        
        if ! df -h /; then
            echo_warn "Cannot get disk usage for /"
        fi
    fi

    echo_info "Autoremove no longer required packages..."

    echo_info "Disk usage for / before cleanup:"
    if ! df -h /; then
        echo_warn "Cannot get disk usage for /"
    fi

    if ! autoremove_packages "$not_ask"; then
        echo_warn "Cannot autoremove packages. Continue..."
    else
        echo_info "No longer required packages autoremoved!"

        if ! df -h /; then
            echo_warn "Cannot get disk usage for /"
        fi
    fi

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
    Upgrade all packages. If upgrade succeeds, print disk usage for /, cleanup
    packages cache, and print disk usage for / again (and autoremove), 
    then autoremove no longer required packages. 
    Cache cleanup and autoremove failures are reported as
    warnings and do not fail the command. Also check running and latest installed
    kernel versions and suggest reboot if they differ. Also check running and
    installed sshd versions and suggest sshd restart if they differ.
    No command options.
"
}
