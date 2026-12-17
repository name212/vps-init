#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
PHASES_WITH_INDEX["prepare_dirs"]="20"

# shellcheck disable=SC2034
CONST_PREPARE_DIRS_ARG="--prepare-dirs"
# shellcheck disable=SC2034
CONST_PREPARE_DIRS_ENV="PREPARE_DIRS"

# Sub-arguments schema for parse_arg_with_sub_args and help_arg_with_sub_args.
# shellcheck disable=SC2034
CONST_PREPARE_DIRS_SUB_ARGS_YAML='
user:
    dest_dict: prepare_dirs_users
    is_dict_key: true
    env: USER
    validation: validate_arg_not_empty
    help: user to own the directories
dirs:
    dest_dict: prepare_dirs_dirs
    env: DIRS
    validation: validate_arg_not_empty  
    help: comma-separated list of absolute directory paths'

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

    # shellcheck disable=SC2034
    local -A prepare_dirs_users=()
    # shellcheck disable=SC2034
    local -A prepare_dirs_dirs=()
    local -a prepare_dirs_keys=()

    if ! parse_arg_with_sub_args "${CONST_PREPARE_DIRS_ARG#--}" "$CONST_PREPARE_DIRS_ENV" "$CONST_PREPARE_DIRS_SUB_ARGS_YAML" "prepare_dirs_keys" "$@"; then
        return 1
    fi

    local prep_key=""
    for prep_key in "${prepare_dirs_keys[@]}"; do
        if [[ -v prepare_dirs_target_dict["$prep_key"] ]]; then
            echo_error "User '$prep_key' already present for $CONST_PREPARE_DIRS_ARG!"
            return 1
        fi

        prepare_dirs_target_dict["$prep_key"]="${prepare_dirs_dirs[$prep_key]:-}"
    done

    return 0
}

# Print CLI and ENV usage help for prepare dirs phase.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Failed to extract help metadata from sub-args schema.
#     255 - Invalid sub-args schema for help output.
# shellcheck disable=SC2329
function prepare_dirs_configuration_help() {
    echo -n "
    Prepare directories and set ownership and permissions."

    if ! help_arg_with_sub_args "${CONST_PREPARE_DIRS_ARG#--}" "$CONST_PREPARE_DIRS_ENV" "$CONST_PREPARE_DIRS_SUB_ARGS_YAML"; then
        return 1
    fi

    return 0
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
