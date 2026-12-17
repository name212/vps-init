#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
PHASES_WITH_INDEX["prepare_dirs"]="20"

# shellcheck disable=SC2034
CONST_PREPARE_DIRS_ARG="--prepare-dirs"
# shellcheck disable=SC2034
CONST_PREPARE_DIRS_ENV="PREPARE_DIRS"

# Extract prepare dirs configuration from ENV variables and CLI arguments
# into destination associative array (user name -> comma separated dirs list).
#
#   Arguments:
#     $1 - Name of destination associative array variable.
#          Required.
#     $... - CLI arguments passed to the phase.
#            Optional.
#
#   Return errors:
#     1 - Invalid environment or CLI arguments.
#     255 - Passed destination variable name is empty or is not a dict.
# shellcheck disable=SC2329
function prepare_dirs_extract_configuration() {
    local target_dict_name="${1:-}"
    if ! is_dict_var "$target_dict_name"; then
        echo_error "Prepare dirs destination variable '$target_dict_name' is not dict"
        return 255
    fi
    shift

    local -n prepare_dirs_target_dict="$target_dict_name"

    echo_debug "Try to extract prepare dirs from envs..."

    local cur_index="0"
    while true; do
        local user_env="${CONST_PREPARE_DIRS_ENV}_${cur_index}_USER"
        local dirs_env="${CONST_PREPARE_DIRS_ENV}_${cur_index}_DIRS"

        local has_user_env="false"
        if [ -v "$user_env" ]; then
            has_user_env="true"
        fi

        local has_dirs_env="false"
        if [ -v "$dirs_env" ]; then
            has_dirs_env="true"
        fi

        if [[ "$has_user_env" == "false" && "$has_dirs_env" == "false" ]]; then
            echo_debug "No prepare dirs envs with index ${cur_index}. Done getting prepare dirs from envs"
            break
        fi

        local env_user=""
        local env_dirs=""
        env_user="$(get_env_value_or_default "$user_env" "")"
        env_dirs="$(get_env_value_or_default "$dirs_env" "")"

        if [ -z "$env_user" ]; then
            echo_error "User is empty for prepare dirs env '$user_env'"
            return 1
        fi

        if [[ -v prepare_dirs_target_dict["$env_user"] ]]; then
            echo_error "User '$env_user' already present for $CONST_PREPARE_DIRS_ARG in envs!"
            return 1
        fi

        prepare_dirs_target_dict["$env_user"]="$env_dirs"

        ((cur_index++)) || true
    done

    echo_debug "Try to extract prepare dirs from args..."

    local cur_dir_arg="0"
    while [[ $# -gt 0 ]]; do
        if [[ "${1-}" != "$CONST_PREPARE_DIRS_ARG" ]]; then
            shift
            continue
        fi

        shift

        local arg_user=""
        local arg_dirs=""

        while [[ $# -gt 0 ]]; do
            local tok="${1-}"

            if [[ "$tok" == "$CONST_PREPARE_DIRS_ARG" ]]; then
                break
            fi

            local after_separator="false"
            if [[ "$tok" == "--" ]]; then
                after_separator="true"
                shift

                if [[ $# -eq 0 ]]; then
                    echo_error "Sub argument not passed after '--' for $CONST_PREPARE_DIRS_ARG"
                    return 1
                fi

                tok="${1-}"
            fi

            case "$tok" in
                "--dirs")
                    shift
                    if [[ $# -gt 0 ]]; then
                        local next_val="${1-}"
                        if [[ "$next_val" != "--" && "$next_val" != "--dirs" && "$next_val" != "--user" && "$next_val" != "$CONST_PREPARE_DIRS_ARG" ]]; then
                            arg_dirs="$next_val"
                            shift
                        fi
                    fi
                ;;

                "--user")
                    shift
                    if [[ $# -gt 0 ]]; then
                        local next_val="${1-}"
                        if [[ "$next_val" != "--" && "$next_val" != "--dirs" && "$next_val" != "--user" && "$next_val" != "$CONST_PREPARE_DIRS_ARG" ]]; then
                            arg_user="$next_val"
                            shift
                        fi
                    fi
                ;;

                *)
                    if [[ "$after_separator" == "true" ]]; then
                        prepare_dirs_configuration_help
                        echo_error "Invalid argument for $CONST_PREPARE_DIRS_ARG $tok"
                        return 1
                    fi

                    break
                ;;
            esac
        done

        if [ -z "$arg_user" ]; then
            echo_error "User not found for ${cur_dir_arg} $CONST_PREPARE_DIRS_ARG argument"
            return 1
        fi

        if [[ -v prepare_dirs_target_dict["$arg_user"] ]]; then
            echo_error "User '$arg_user' already present for $CONST_PREPARE_DIRS_ARG!"
            return 1
        fi

        prepare_dirs_target_dict["$arg_user"]="$arg_dirs"

        ((cur_dir_arg++)) || true
    done

    return 0
}

# shellcheck disable=SC2329
function prepare_dirs_configuration_help() {
    echo -n "
    Prepare directories and set ownership and permissions
    Options:
      $CONST_PREPARE_DIRS_ARG -- --dirs 'DIRS_LIST' -- --user 'USER'
        Create directories, chown them to user and set 700 permission.
        Can be multiple time.
        Script parse every own sub arguments while get -- argument
        Sub args:
          --dirs - comma separated list directories. required
          --user - user for chown directories. required
    You can use next envs for prepare directories.
    every env should has prefix ${CONST_PREPARE_DIRS_ENV}_\${INDEX} when INDEX index for entry started from 0
    Envs:
      ${CONST_PREPARE_DIRS_ENV}_\${INDEX}_DIRS - comma separated list directories
      ${CONST_PREPARE_DIRS_ENV}_\${INDEX}_USER - user for chown directories
"
}

# shellcheck disable=SC2329
function phase_prepare_dirs_run() {
    echo_info "Prepare dirs..."

    local -A prepare_dirs_dict=()
    if ! prepare_dirs_extract_configuration "prepare_dirs_dict" "$@"; then
        echo_error "Cannot parse $CONST_PREPARE_DIRS_ARG arguments"
        return 1
    fi

    if [[ "${#prepare_dirs_dict[@]}" == "0" ]]; then
        echo_info "Not found directories to prepare. Skip"
        return 0
    fi

    local -a errors=()

    for prep_user in "${!prepare_dirs_dict[@]}"; do
        local dirs_str="${prepare_dirs_dict["$prep_user"]}"

        if ! get_passwd_str_for_user "$prep_user" > /dev/null 2>&1; then
            errors+=("User '${prep_user}' not exists for prepare dirs")
            continue
        fi

        local -a dirs_arr=()
        if ! split_by_comma "dirs_arr" "$dirs_str" "trim_spaces"; then
            errors+=("Cannot split dirs list '${dirs_str}' by comma for user '${prep_user}'")
            continue
        fi

        if is_array_empty "dirs_arr"; then
            errors+=("Dirs list is empty for user '${prep_user}'")
            continue
        fi

        for prep_dir in "${dirs_arr[@]}"; do
            if [[ "$prep_dir" != /* ]]; then
                errors+=("Dir '${prep_dir}' is not absolute for user '${prep_user}'")
                continue
            fi

            if ! ( umask 022; mkdir -p -- "$prep_dir" ); then
                errors+=("Cannot create dir '${prep_dir}' for user '${prep_user}'")
                continue
            fi

            if ! set_path_perm_with_owner "$prep_dir" "700" "$prep_user"; then
                errors+=("Cannot chown dir '${prep_dir}' to user '${prep_user}' and set 700 permissions")
                continue
            fi

            echo_info "Prepared dir '${prep_dir}' for user '${prep_user}'"
        done
    done

    if ! is_array_empty "errors"; then
        echo_error "Prepare dirs failed with errors:"
        for err_msg in "${errors[@]}"; do
            echo_error "  ${err_msg}"
        done
        return 1
    fi

    echo_info "Directories prepared!"

    return 0
}

# shellcheck disable=SC2329
function phase_prepare_dirs_help() {
    prepare_dirs_configuration_help
}

# shellcheck disable=SC2329
function phase_prepare_dirs_disable_env() {
    echo -n "DISABLE_PREPARE_DIRS"
}
