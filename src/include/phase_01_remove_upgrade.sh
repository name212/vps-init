#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
PHASES_WITH_INDEX["remove_upgrade"]="01"

# Stop apt unattended upgrades
#
#   Arguments:
#     $1 - Timeout for waiting finish unattended upgrades in seconds.
#          Optional. By default: 30
#
#   Return errors:
#     [1..255] - Container does not exist or docker inspect failed.
# shellcheck disable=SC2329
function stop_apt_unattended_upgrades() {
    local timeout_sec="${1:-30}"
    local elapsed=0
    local pids=""

    function get_uu_pids() {
        # find unattended-upgrade (exclude grep/awk)
        ps -eo pid=,args= | awk '
            /unattended-upgrade/ && !/awk/ {
                print $1
            }
        '
    }

    pids="$(get_uu_pids)"
    if [[ -z "${pids}" ]]; then
        return 0
    fi

    echo_info "Waiting up to ${timeout_sec}s for unattended-upgrades (PIDs: ${pids//$'\n'/ })..."

    # wait extract with timeout
    while [[ ${elapsed} -lt ${timeout_sec} ]]; do
        pids="$(get_uu_pids)"
        [[ -z "${pids}" ]] && break
        sleep 2
        elapsed=$((elapsed + 2))
    done

    # soft SIGTERM
    pids="$(get_uu_pids)"
    if [[ -n "${pids}" ]]; then
        echo_warn "Timeout reached. Sending SIGTERM to unattended-upgrades..."
        # shellcheck disable=SC2086
        kill -TERM ${pids} 2>/dev/null || true
        echo_info "Sleep 5s after killing with TERM (PIDs: ${pids//$'\n'/ })..."
        sleep 5
    fi

    # SIGKILL + kill apt/dpkg
    pids="$(get_uu_pids)"
    if [[ -n "${pids}" ]]; then
        echo_warn "Force killing unattended-upgrades and child apt/dpkg processes (SIGKILL)..."
        # shellcheck disable=SC2086
        kill -KILL ${pids} 2>/dev/null || true

        local child_pids=""
        child_pids="$(ps -eo pid=,comm= | awk '$2 ~ /^(apt|apt-get|dpkg)$/ { print $1 }')"
        if [[ -n "${child_pids}" ]]; then
            # shellcheck disable=SC2086
            kill -KILL ${child_pids} 2>/dev/null || true
        fi
        echo_info "Sleep 5s after killing with KILL (uu PIDs: ${pids//$'\n'/ }) (apt PIDs: ${child_pids//$'\n'/ })..."
        sleep 1
    fi

    echo_info "Remove dpkg locks..."

    # clenanup lock-files and fix stopped package configuration
    local -a lock_files=(
        "/var/lib/dpkg/lock-frontend"
        "/var/lib/dpkg/lock"
        "/var/cache/apt/archives/lock"
        "/var/lib/apt/lists/lock"
    )
    
    if ! rm -fv "${lock_files[@]}"; then
        echo_warn "Cannot remove lock files '${lock_files[*]}', but try reconfigure dpkg"
    fi
    
    echo_info "dpkg configure..."

    DEBIAN_FRONTEND=noninteractive dpkg --configure -a
    return $?
}

# shellcheck disable=SC2329
function phase_remove_upgrade_run() {
    echo_info "Remove unattended upgrades..."

    if ! stop_apt_unattended_upgrades; then
        echo_error "Cannot stop apt unattended upgrades"
        return 1
    fi

    if ! remove_packages "unattended-upgrades"; then
        return 1 
    fi

    local -a timers=("apt-daily.timer" "apt-daily-upgrade.timer")

    echo_info "Stop and disable timers ${timers[*]} ..."

    if ! disable_and_stop_services "${timers[@]}"; then
        echo_error "Cannot stop and disable timers '${timers[*]}'"
        return 1
    fi

    echo_info "Unattended upgrades removed!"
    return 0
}

# shellcheck disable=SC2329
function phase_remove_upgrade_help() {
    echo -n "
    Remove unattended upgrades.
    No options.
"
}

# shellcheck disable=SC2329
function phase_remove_upgrade_disable_env() {
    echo -n "DISABLE_REMOVE_UPGRADE"
}