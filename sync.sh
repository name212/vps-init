#!/usr/bin/env bash

set -Eeuo pipefail

# Start lib-bash/src/include/00_base_const_fn.sh

# shellcheck disable=SC2034
export CONST_SCRIPT_NAME="$0"

# shellcheck disable=SC2034
export CONST_SCRIPT_NAME_FULL="$CONST_SCRIPT_NAME"
if ! CONST_SCRIPT_NAME_FULL="$(realpath "$CONST_SCRIPT_NAME")"; then
    CONST_SCRIPT_NAME_FULL="$CONST_SCRIPT_NAME"
fi

# shellcheck disable=SC2155
export WORKING_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# shellcheck disable=SC2034
CONST_NEW_LINE=$'\n'


# shellcheck disable=SC2329
function __rand_str_n() {
    local num=${1:-1}

	local str=""
    if ! str="$(cat /dev/urandom | tr -dc 'a-zA-Z0-9' | head -c "$num")"; then
        true
    fi

    echo -n "$str"
    return 0
}

# shellcheck disable=SC2329
function __escape_new_line() {
	local val="${1:-}"
	echo -n "${val//${CONST_NEW_LINE}/\\n}"
	return 0
}

function get_original_script_name() {
    if [ -n "${SCRIPT_ORIGINAL_PATH:-}" ]; then
        echo -n "$SCRIPT_ORIGINAL_PATH"
        return 0
    fi

    if [ -n "${CONST_SCRIPT_NAME:-}" ]; then
        echo -n "$CONST_SCRIPT_NAME"
        return 0
    fi

    echo -n "unknown-name-script.sh"

    return 0
}

# End lib-bash/src/include/00_base_const_fn.sh

# Start lib-bash/src/include/01_base_echo.sh

# shellcheck disable=SC2329
function __is_debug_file_present(){
    if [ -n "${PRIVATE_SCRIPT_LOG_FILE:-}" ]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2034
CONST_FORCE_DEBUG="__force_debug__"

# shellcheck disable=SC2034
export PRIVATE_SCRIPT_DEBUG_ENABLED=""
# shellcheck disable=SC2034
if ! __is_debug_file_present; then
    export PRIVATE_SCRIPT_LOG_FILE=""
fi

# shellcheck disable=SC2034
CONST_LOG_LEVEL_DEBUG="debug"
# shellcheck disable=SC2034
CONST_LOG_LEVEL_INFO="info"
# shellcheck disable=SC2034
CONST_LOG_LEVEL_WARN="warn"
# shellcheck disable=SC2034
CONST_LOG_LEVEL_ERROR="error"

# shellcheck disable=SC2034
CONST_COLOR_GREEN=$'\033[1;32m'
# shellcheck disable=SC2034
CONST_COLOR_YELLOW=$'\033[1;33m'
# shellcheck disable=SC2034
CONST_COLOR_RED=$'\033[1;31m'
# shellcheck disable=SC2034
CONST_COLOR_GRAY_LIGHT=$'\033[3;37m'
# shellcheck disable=SC2034
CONST_COLOR_NO=$'\033[0m'

# shellcheck disable=SC2329
function echo_green (){
    echo -e "${CONST_COLOR_GREEN}${1:-}${CONST_COLOR_NO}"
}

# shellcheck disable=SC2329
function echo_yellow (){
    echo -e "${CONST_COLOR_YELLOW}${1:-}${CONST_COLOR_NO}"
}

# shellcheck disable=SC2329
function echo_red(){
    echo -e "${CONST_COLOR_RED}${1:-}${CONST_COLOR_NO}"
}

# shellcheck disable=SC2329
function __write_to_log_file () {
    local level="$1"
    local msg="$2"

    if [ -z "$PRIVATE_SCRIPT_LOG_FILE" ]; then
        return 0
    fi

    if [ ! -f "$PRIVATE_SCRIPT_LOG_FILE" ]; then
        return 0
    fi

    local dt=""
    if ! dt="$(date +'%Y-%m-%d %H:%M:%S')"; then
        dt="N/A-DATE"
    fi

    # shellcheck disable=SC2155
    local escaped_msg="$(__escape_new_line "$msg")"

    echo "[$dt] || [$level]: $escaped_msg" >> "$PRIVATE_SCRIPT_LOG_FILE" || true
}

# shellcheck disable=SC2329
function echo_error() {
    echo_red "$1" >&2
    __write_to_log_file "$CONST_LOG_LEVEL_ERROR" "$1" || true
}

# shellcheck disable=SC2329
function echo_warn () {
    echo_yellow "$1" >&2
    __write_to_log_file "$CONST_LOG_LEVEL_WARN" "$1" || true
}

# shellcheck disable=SC2329
function echo_info () {
    echo_green "$1" >&2
    __write_to_log_file "$CONST_LOG_LEVEL_INFO" "$1" || true
}

# shellcheck disable=SC2329
function is_log_level_debug_enabled() {
    local force="${1:-}"

    if [[ "$force" == "$CONST_FORCE_DEBUG" || "$PRIVATE_SCRIPT_DEBUG_ENABLED" == "$CONST_FORCE_DEBUG" ]]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function echo_debug() {
    local msg="${1:-}"
    local force="${2:-}"

    if is_log_level_debug_enabled "$force"; then
        echo -e "${CONST_COLOR_GRAY_LIGHT}${msg}${CONST_COLOR_NO}" >&2
    fi

    __write_to_log_file "$CONST_LOG_LEVEL_DEBUG" "$1" || true
}

# shellcheck disable=SC2329
function __enable_debug_log () {
    local should_enabled="${1:-}"
    local val=""

    if [[ "$should_enabled" == "" || "$should_enabled" == "true" ]]; then
        echo_yellow "Debug logs output is enabled" >&2
        val="$CONST_FORCE_DEBUG"
    fi

    export PRIVATE_SCRIPT_DEBUG_ENABLED="$val"

    return 0
}

# shellcheck disable=SC2329
function __set_log_file () {
    local log_file="${1}"

    if __is_debug_file_present; then
       return 0 
    fi

    if [ -z "$log_file" ]; then
        echo_red "Log file is empty" >&2
        return 1
    fi

    if [ -d "$log_file" ]; then
        echo_red "Log file '$log_file' is directory" >&2
        return 1
    fi

    if ! touch "$log_file"; then
        echo_red "Log file '$log_file' not touch" >&2
        return 1
    fi

    export PRIVATE_SCRIPT_LOG_FILE="$log_file"

    local log_id=""
    if ! log_id="$(__rand_str_n "10")"; then
        log_id="N/A"
    fi

    __write_to_log_file "$CONST_LOG_LEVEL_INFO" "Start log [id=$log_id]" || true
    
    echo_debug "Log file: '$PRIVATE_SCRIPT_LOG_FILE'" >&2

    return 0
}

function print_debug_log_file(){
    if __is_debug_file_present; then
        echo_warn "Log file: '$PRIVATE_SCRIPT_LOG_FILE'"
    fi
}

# shellcheck disable=SC2329
function __tee_log_command_out() {
    local level="$1"

    shift

    if [[ "${#@}" == 0 ]]; then
        echo_warn "Command to tee out not found"
        return 0
    fi

    local cmd_run="$1"
    shift

    local output=""
    local ret_code="0"

    if ! output="$("$cmd_run" "$@" 2>&1)"; then
        ret_code="$?"
    fi

    if [[ "$ret_code" != "0" ]]; then
        echo_warn "'$cmd_run'... Returns error with ret code '$ret_code'"
    fi

    echo "$output" || true

    __write_to_log_file "$level" "$output" || true

    return 0
}

# shellcheck disable=SC2329
function tee_log_command_out_force() {
    __tee_log_command_out "$CONST_LOG_LEVEL_DEBUG" "$@"
    return 0
}

# shellcheck disable=SC2329
function tee_log_command_out() {
    if ! is_log_level_debug_enabled ""; then
        return 0
    fi

    __tee_log_command_out "$CONST_LOG_LEVEL_DEBUG" "$@"
    return 0
}

# End lib-bash/src/include/01_base_echo.sh

# Start lib-bash/src/include/02_base_type_01_bash.sh

# shellcheck disable=SC2329
function is_function_declared() {
    local fun="${1:-}"

    if [ -z "$fun" ]; then
        echo_error "Function is not passed"
        return 1
    fi

    if ! declare -F "$fun" > /dev/null; then
        echo_error "Function '$fun' is not declared"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function is_array_var() {
    local var_name="$1"

    local declare_out=""
    if declare_out="$(declare -p -- "$var_name" 2>&1)"; then
        if [[ "$declare_out" == "declare -a "* ]]; then 
            return 0
        fi
    fi

    return 1
}

# shellcheck disable=SC2329
function is_dict_var() {
    local var_name="$1"

    local declare_out=""
    if declare_out="$(declare -p -- "$var_name" 2>&1)"; then
        if [[ "$declare_out" == "declare -A "* ]]; then 
            return 0
        fi
    fi
    
    return 1
}

# shellcheck disable=SC2329
function is_array_or_dict_var() {
    local var_name="$1"

    if is_array_var "$var_name"; then
        return 0
    elif is_dict_var "$var_name"; then
        return 0
    fi

    return 1
}

# End lib-bash/src/include/02_base_type_01_bash.sh

# Start lib-bash/src/include/02_base_type_02_str_01_base.sh

# shellcheck disable=SC2329
function rand_str_n() {
    if __rand_str_n "${1-1}"; then
		return 0
	else
		return "$?"
	fi
}

# shellcheck disable=SC2329
function str_eq() {
	if [[ "$1" == "$2" ]]; then
		return 0
	fi

	return 1
}

# shellcheck disable=SC2329
function str_empty() {
	if [ -z "$1" ]; then
		return 0
	fi

	return 1
}

# shellcheck disable=SC2329
function str_upper() {
	local str="${1:-}"

	echo -n "${str^^}"

	return 0
}
# shellcheck disable=SC2329
function str_lower() {
	local str="${1:-}"
	
	echo -n "${str,,}"

	return 0
}

# End lib-bash/src/include/02_base_type_02_str_01_base.sh

# Start lib-bash/src/include/02_base_type_02_str_02_escape.sh

# shellcheck disable=SC2329
function escape_regexp_str() {
	local str="${1:-}"
	if [ -z "$str" ]; then
		echo -n ""
		return 0
	fi
	# shellcheck disable=SC2016
	# shellcheck disable=SC2155
	local escaped="$(printf '%s' "$str" | sed 's/[].[\*^$()+?{|]/\\&/g')"
	echo -n "$escaped"
	return 0
}

# shellcheck disable=SC2329
function escape_new_line() {
	__escape_new_line "${1:-}"
	return 0
}

# shellcheck disable=SC2329
function remove_color_commands_from_string() {
	local str="${1:-}"
	# shellcheck disable=SC2155
	local res="$(echo -n "$str" | sed -r "s/\x1B\[([0-9]{1,3}(;[0-9]{1,2};?)?)?[mGK]//g")"
	echo -n "$res"
	return 0
}

# End lib-bash/src/include/02_base_type_02_str_02_escape.sh

# Start lib-bash/src/include/02_base_type_02_str_03_num.sh

# shellcheck disable=SC2329
function num_great_than() {
	if [ "$1" -gt "$2" ]; then
		return 0
	fi

	return 1
}

# shellcheck disable=SC2329
function num_less_than() {
	if [ "$1" -lt "$2" ]; then
		return 0
	fi

	return 1
}

# shellcheck disable=SC2329
function num_great_eq() {
	if [ "$1" -ge "$2" ]; then
		return 0
	fi

	return 1
}

# shellcheck disable=SC2329
function num_less_eq() {
	if [ "$1" -le "$2" ]; then
		return 0
	fi

	return 1
}

# shellcheck disable=SC2329
function num_eq() {
	if [ "$1" -eq "$2" ]; then
		return 0
	fi

	return 1
}

# shellcheck disable=SC2329
function check_is_number() {
    local val="$1"

    if ! [[ $val =~ ^-?[0-9]+$ ]]; then
        echo_error "'$val' is not number!"
        return 1
    fi

    echo -n "$val"
    return 0
}

# shellcheck disable=SC2329
function is_number_positive() {
    local val="$1"
    local have_zero="${2:-}"

    if ! val="$(check_is_number "$val")"; then
        return 1
    fi

    local err_num="1"
	local fun_check="num_great_than"

    if [ -n "$have_zero" ]; then
        err_num="0"
		fun_check="num_great_eq"
    fi

	if ! "$fun_check" "$val" "0"; then
    	echo_error "Number '$val' < $err_num"
		return 1
	fi

	echo -n "$val"
    return 0
}

# shellcheck disable=SC2329
function is_number_positive_or_zero() {
    is_number_positive "$1" "true"
    return $?
}

# shellcheck disable=SC2329
function num_has_delta() {
	local should_delta="$1"
	local first="$2"
	local second="$3"

	if num_less_than "$first" "$second"; then
		local tmp_swap="$second"
		second="$first"
		first="$tmp_swap"
	fi

	local delta="$(("$first" - "$second"))"

	if num_great_eq "$delta" "$should_delta"; then
		return 0
	fi

    return 1
}

# End lib-bash/src/include/02_base_type_02_str_03_num.sh

# Start lib-bash/src/include/02_base_type_02_str_04_trim.sh

# shellcheck disable=SC2034
CONST_STR_TRIM_LEFT="__left__"
# shellcheck disable=SC2034
CONST_STR_TRIM_RIGHT="__right__"

# shellcheck disable=SC2329
function trim_spaces_left() {
    local trimmed="${1:-}"
    echo -n "${trimmed#"${trimmed%%[![:space:]]*}"}"
	return 0
}

# shellcheck disable=SC2329
function trim_spaces_right() {
    local trimmed="${1:-}"
    echo -n "${trimmed%"${trimmed##*[![:space:]]}"}"
	return 0
}

# shellcheck disable=SC2329
function trim_spaces() {
    local trimmed="${1:-}"
    trimmed="$(trim_spaces_left "$trimmed")"
    trimmed="$(trim_spaces_right "$trimmed")"
    echo -n "$trimmed"
	return 0
}

# shellcheck disable=SC2329
function cut_left_bytes() {
	local str="$1"
	local num="${2}"
	num="$(("$num" + 1))-"
	# shellcheck disable=SC2155
	local res="$(echo -n "$str" | cut -b "$num")"
	echo -n "$res"
	return 0
}

# shellcheck disable=SC2329
function cut_right_bytes() {
	local str="$1"
	local num="${2}"
	# shellcheck disable=SC2155
	local bytes_to_trim="$(echo -n "$str" | wc -c)"
	num="-$(("$bytes_to_trim" - "$num"))"
	# shellcheck disable=SC2155
	local res="$(echo -n "$str" | cut -b "$num")"
	echo -n "$res"
	return 0
}

# shellcheck disable=SC2329
function __trim_by_string_on_side() {
	local symbol="${1:-}"
    local count="${2:-}"
    local side="${3}"
    local str_for_trim="${4:-}"

	if [[ "$symbol" == "" || "$str_for_trim" == "" ]]; then
		echo -n "$str_for_trim"
		return 0
	fi

	# shellcheck disable=SC2034
	# shellcheck disable=SC2155
	local escaped_for_re="$(escape_regexp_str "$symbol")"

	local for_re="$escaped_for_re"
	if [[ "$count" == "" || "$count" == "0" ]]; then
		for_re="(($escaped_for_re)\\2{0,})"
	elif [[ "$count" != "1" ]]; then
		local last=$(("$count" - 1))
		for_re="(($escaped_for_re)\\2{0,$last})"
	fi

	local cut_fun=""

	if [[ "$side" == "$CONST_STR_TRIM_LEFT" ]]; then
		for_re="^${for_re}"
		cut_fun="cut_left_bytes"
	elif [[ "$side" == "$CONST_STR_TRIM_RIGHT" ]]; then
		for_re="${for_re}\$"
		cut_fun="cut_right_bytes"
	fi

	local matched_for_trim=""
	if matched_for_trim="$(echo -n "$str_for_trim" | grep -oP "$for_re")"; then
		# shellcheck disable=SC2155
		local bytes_to_trim="$(echo -n "$matched_for_trim" | wc -c)"
		# shellcheck disable=SC2155
		echo -n "$($cut_fun "$str_for_trim" "$bytes_to_trim")"
		return 0
	fi

	echo -n "$str_for_trim"
	return 0
}

# shellcheck disable=SC2329
function trim_by_string_left() {
    local symbol="${1}"
    local count="${2}"
    local str="${3:-}"

	
	__trim_by_string_on_side "$symbol" "$count" "$CONST_STR_TRIM_LEFT" "$str"
	return $?
}

# shellcheck disable=SC2329
function trim_by_string_right() {
    local symbol="${1}"
    local count="${2}"
    local str="${3:-}"

	__trim_by_string_on_side "$symbol" "$count" "$CONST_STR_TRIM_RIGHT" "$str"
	return $?
}

# shellcheck disable=SC2329
function trim_by_string() {
	local symbol="${1}"
    local count="${2}"
    local str="${3:-}"

	# test cases


	# shellcheck disable=SC2155
	local res="$(trim_by_string_left "$symbol" "$count" "$str")"
	echo -n "$(trim_by_string_right "$symbol" "$count" "$res")"

	return 0
}

# shellcheck disable=SC2329
function trim_string_wrapper() {
    local str="${1:-}"

	local count="1"
	local -a symbols=('"' "'")

	local res="$str"
	for ss in "${symbols[@]}"; do
		res="$(trim_by_string "$ss" "$count" "$str")"
		if [[ "$res" != "$str" ]]; then
			break
		fi
	done

	echo -n "$res"

	return 0
}

# End lib-bash/src/include/02_base_type_02_str_04_trim.sh

# Start lib-bash/src/include/02_base_type_02_str_05_split.sh

# shellcheck disable=SC2329
function split_by() {
	local _sep="${1:-}"
	if [ -z "$_sep" ]; then
		echo_error "Separator for split_by not passed as first arg"
		return 1
	fi

	_sep="$(printf '%s\n' "$_sep" | sed 's/[]\/$*.^[]/\\&/g' | sed ':a;N;$!ba;s/\n/\\n/g')"
	
    local _dest="${2:-}"
	
    if [ -z "$_dest" ]; then \
		echo_error "Destination array for split_by not passed as second arg"
		return 1
	fi
	
    local _str="${3:-}"
	
    readarray -t -d '' "$_dest" < <(sed -z "s/$_sep/\x00/g" < <(printf '%s' "$_str"))
	
    local _transform="${4:-}"

	if [ -n "$_transform" ]; then
		local -n target_array="$_dest"
		for _indx in "${!target_array[@]}"; do
    		target_array[_indx]="$("$_transform" "${target_array[$_indx]}")"
		done
	fi

	return 0
}

# shellcheck disable=SC2329
function split_by_dot() {
	local _dest="${1:-}"
	local _str="${2:-}"
	local _transform="${3:-}"
	if ! split_by '.' "$_dest" "$_str" "$_transform"; then
		return 1
	fi

	return 0
}

# shellcheck disable=SC2329
function split_by_comma() {
	local _dest="${1:-}"
	local _str="${2:-}"
	local _transform="${3:-}"
	if ! split_by ',' "$_dest" "$_str" "$_transform"; then
		return 1
	fi

	return 0
}

# shellcheck disable=SC2329
function split_by_space() {
	local _dest="${1:-}"
	local _str="${2:-}"
	local _transform="${3:-}"
	if ! split_by ' ' "$_dest" "$_str" "$_transform"; then
		return 1
	fi

	return 0
}

# shellcheck disable=SC2329
function split_by_eq() {
	local _dest="${1:-}"
	local _str="${2:-}"
	local _transform="${3:-}"
	if ! split_by '=' "$_dest" "$_str" "$_transform"; then
		return 1
	fi

	return 0
}

# shellcheck disable=SC2329
function split_by_new_line() {
	local _dest="${1:-}"
	local _str="${2:-}"
	local _transform="${3:-}"
	if ! split_by "$CONST_NEW_LINE" "$_dest" "$_str" "$_transform"; then
		return 1
	fi

	return 0
}

# End lib-bash/src/include/02_base_type_02_str_05_split.sh

# Start lib-bash/src/include/02_base_type_02_str_06_join.sh

# shellcheck disable=SC2329
function append_str_with_separator() {
	local sep="${1:-}"
	local str="${2:-}"
	local app="${3:-}"
	if [ -n "$app" ]; then
		if [ -z "$str" ]; then
			str="$app"
		else
			str="${str}${sep}${app}"
		fi
	fi
	
	echo -n "$str"
	return 0
}

# shellcheck disable=SC2329
function append_str_with_new_line() {
	local str="${1:-}"
	local app="${2:-}"
	echo -n "$(append_str_with_separator "$CONST_NEW_LINE" "$str" "$app")"
}


# shellcheck disable=SC2329
function join_args_with_separator() {
	local sep="${1:-}"
	shift

	if [[ "${#@}" == "0" ]]; then
		echo -n ""
		return 0
	fi

	local res=""

	for opt in "$@"; do
		res="$(append_str_with_separator "$sep" "$res" "$opt")"
	done

	echo -n "$res"

	return 0
}

# End lib-bash/src/include/02_base_type_02_str_06_join.sh

# Start lib-bash/src/include/02_base_type_02_str_07_diff.sh

CONST_OUT_DIFF_OR_HAS_DIFF="true"
CONST_DIFF_ADD_ARGS=("--color=always")

# shellcheck disable=SC2329
function out_diff() {
    local diff_str="${1:-}"
    local src_str="${2:-}"
    local dest_str="${3:-}"
    local title="${4:-Unknown}"
    local should_out_diff="${5:-"$CONST_OUT_DIFF_OR_HAS_DIFF"}"
    local has_diff=""

    local diff_to_out=""
    local diff_action=""
    local diff_action_msg=""

    if [ -n "$diff_str" ]; then
        diff_action="echo_warn"
        diff_action_msg="--- Changes: ---"
        diff_to_out="$diff_str"
        has_diff="$CONST_OUT_DIFF_OR_HAS_DIFF"
    elif [ -n "$src_str" ] && [ -z "$dest_str" ]; then
        diff_action="echo_info"
        diff_action_msg="--- Add new: ---"
        diff_to_out="$src_str"
        has_diff="$CONST_OUT_DIFF_OR_HAS_DIFF"
    elif [ -z "$src_str" ] && [ -n "$dest_str" ]; then
        diff_action="echo_error" 
        diff_action_msg="--- Remove old: ---"
        diff_to_out="$dest_str"
        has_diff="$CONST_OUT_DIFF_OR_HAS_DIFF"
    else
        diff_action="echo_info"
        diff_action_msg="--- No diff ---"
    fi

    if [[ "$should_out_diff" == "$CONST_OUT_DIFF_OR_HAS_DIFF" ]]; then
        echo_info "--- Diff for: $title ---"
        "$diff_action" "$diff_action_msg"
        if [ -n "$diff_to_out" ]; then
            echo "$diff_to_out"
        fi
        echo_info "--- End diff for $title ---"
    fi


    if [[ "$has_diff" == "$CONST_OUT_DIFF_OR_HAS_DIFF" ]]; then
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function calc_diff_str() {
    local src="${1:-}"
    local dst="${2:-}"
    local title="${3:-Unknown}"

    local diff_out=""
    local diff_ret="0"

    # shellcheck disable=SC2090
    if diff_out="$(diff "${CONST_DIFF_ADD_ARGS[@]}" <(echo "$dst") <(echo "$src"))"; then
        diff_ret="0"
    else
        diff_ret="$?"
    fi

    out_diff "$diff_out" "" "" "$title"
    return "$diff_ret"
}

# shellcheck disable=SC2329
function files_has_not_diff() {
    local src="${1:-}"
    local dest="${2:-}"
    local title="${3:-Unknown}"
    local should_out="${4:-"$CONST_OUT_DIFF_OR_HAS_DIFF"}"

    title="'${title}' from file '$src' to '$dest'"

    if [ -z "$src" ]; then
        echo_error "Source file not passed"
        return 255
    fi

    if [ -z "$dest" ]; then
        echo_error "Dest file not passed"
        return 255
    fi

    local diff_out=""

     if [ -f "$src" ] && [ ! -f "$dest" ]; then
        local src_str=""
        if ! src_str="$(cat "$src")"; then
            echo_error "Cannot read source '$src'"
            return 255
        fi

        out_diff "$diff_out" "$src_str" "" "$title" "$should_out"
        return $?
    fi

    if [ ! -f "$src" ] && [ -f "$dest" ]; then
        local dest_str=""
        if ! dest_str="$(cat "$dest")"; then
            echo_error "Cannot read dest '$dest'"
            return 255
        fi

        out_diff "$diff_out" "" "$dest_str" "$title" "$should_out"
        return $?
    fi

    local ret_diff="0"

    # shellcheck disable=SC2090
    if diff_out="$(diff "${CONST_DIFF_ADD_ARGS[@]}" "$dest" "$src")"; then
        diff_out=""
    else
        ret_diff="$?"
    fi

    out_diff "$diff_out" "" "" "$title" "$should_out"

    return "$ret_diff"
}

# End lib-bash/src/include/02_base_type_02_str_07_diff.sh

# Start lib-bash/src/include/02_base_type_02_str_08_password.sh

# shellcheck disable=SC2034
CONST_PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS_VAL="__should_contains_spec_symbols__"

# shellcheck disable=SC2034
PASSWORD_STR_MIN_LEN="12"
# shellcheck disable=SC2034
PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS="$CONST_PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS_VAL"

# shellcheck disable=SC2329
function check_valid_password_enable_specials() { 
	PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS="$CONST_PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS_VAL"
}

# shellcheck disable=SC2329
function check_valid_password_disable_specials() { 
	PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS=""
}

# shellcheck disable=SC2329
function check_valid_password_get_special_symbols() {
	echo -n '+=.|,\/?!;]:[*%$^@><#&~'
    
    return 0
}

# shellcheck disable=SC2329
function check_valid_password_set_min_symbols() {
	local num="$1"

	if ! num="$(is_number_positive "$num")"; then
		echo_error "Cannot set min password len. '$num' is not number or not positive"
		return 1
	fi

	PASSWORD_STR_MIN_LEN="$num"
	return 0
}

# shellcheck disable=SC2329
function check_valid_password_reset_min_symbols() {
	check_valid_password_set_min_symbols "12" || true
}

check_valid_password_enable_specials || true
check_valid_password_reset_min_symbols || true

# shellcheck disable=SC2329
function check_valid_password() {
    local val="$1"

    if [ -z "$val" ]; then
        echo_error "Password cannot be empty!"
        return 1
    fi

    local pass_len=""
    if ! pass_len="$(echo -n "$val" | wc -c)"; then
        echo_error "Cannot get count of password str"
        return 1
    fi

    if num_less_than "$pass_len" "$PASSWORD_STR_MIN_LEN"; then
        echo_error "Len of password should minimum $PASSWORD_STR_MIN_LEN symbols. Got $pass_len"
        return 1
    fi

    local -A symbols_to_check=()

    symbols_to_check["a-z"]="lower symbols"
    symbols_to_check["A-Z"]="upper symbols"
    symbols_to_check["0-9"]="numbers"

    if [[ "$PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS" == "$CONST_PASSWORD_STR_SHOULD_CONTAINS_SPECIAL_SYMBOLS_VAL" ]]; then
        # shellcheck disable=SC2155
        local spec_syms="$(check_valid_password_get_special_symbols)"
        spec_syms="$(escape_regexp_str "$spec_syms")"
        symbols_to_check["$spec_syms"]="special symbols '$spec_syms'"
    fi

    local res_err=""
    for re_syms in "${!symbols_to_check[@]}"; do
        local err_msg="${symbols_to_check["$re_syms"]}"
        local re="[$re_syms]+"

        if ! echo -n "$val" | grep -qP "$re"; then
            res_err="$(append_str_with_separator ", " "$res_err" "$err_msg")"
        fi
    done

    if [ -n "$res_err" ]; then
        echo_error "Password not contains next symbols types: $res_err"
        return 1
    fi

    echo -n "$val"
    return 0
}

# End lib-bash/src/include/02_base_type_02_str_08_password.sh

# Start lib-bash/src/include/02_base_type_03_base_arrays.sh

# shellcheck disable=SC2329
function __get_array_type_str() { 
    local check_fun="$1"

    local type_str=""

    case "$check_fun" in

    "is_array_or_dict_var")
        type_str="array or dict"
    ;;
    
    "is_array_var")
        type_str="array"
    ;;

    "is_dict_var")
        type_str="dict"
    ;;

    *)
        type_str="\"array type not resolved for function '$check_fun'\""
    ;;

    esac

    echo -n "$type_str"
} 

# shellcheck disable=SC2329
function __get_array_dict_len() { 
    local check_type_fun="$1"
    local var_name="$2"

    if [ -z "$var_name" ]; then
        echo_error "var name not passed for get len"
        return 1
    fi

    if ! "$check_type_fun" "$var_name"; then
        # shellcheck disable=SC2155
        local type_str="$(__get_array_type_str "$check_type_fun")"
        echo_error "Variable '$var_name' is not $type_str for get len"

        return 1
    fi

    local -n __get_array_dict_len_target="$var_name"

    echo -n "${#__get_array_dict_len_target[@]}"

    return 0
}

# shellcheck disable=SC2329
function __is_array_dict_has_len() { 
    local check_type_fun="$1"
    local should_len="$2"
    local var_name="$3"

    if ! check_is_number "$should_len" > /dev/null; then
        echo_error "should len '$should_len' is not number"
        return 255
    fi


    local len_var=""
    if ! len_var="$(__get_array_dict_len "$check_type_fun" "$var_name")"; then
        return 255
    fi

    num_eq "$len_var" "$should_len"
    return $?
}

# End lib-bash/src/include/02_base_type_03_base_arrays.sh

# Start lib-bash/src/include/02_base_type_04_arrays.sh

# shellcheck disable=SC2329
function is_array_has_len() {
    local var_name="$1"
    local should_len="$2"

    __is_array_dict_has_len "is_array_or_dict_var" "$should_len" "$var_name"
    return $?
}

# shellcheck disable=SC2329
function is_strict_array_has_len() {
    local var_name="$1"
    local should_len="$2"

    __is_array_dict_has_len "is_array_var" "$should_len" "$var_name"
    return $?
}

# shellcheck disable=SC2329
function is_array_empty() {
    local var_name="$1"

    is_array_has_len "$var_name" "0"
    return $?
}

# shellcheck disable=SC2329
function is_strict_array_empty() {
    local var_name="$1"

    is_strict_array_has_len "$var_name" "0"
    return $?
}

# shellcheck disable=SC2329
function is_array_has_val() {
    local var_name="$1"
    local val="$2"

    if ! is_array_var "$var_name"; then
        echo_error "Variable '$var_name' is not array"
        return 255
    fi

    local -n is_array_has_val_arr="$var_name"
    
    for ar_val in "${is_array_has_val_arr[@]}"; do
        if [[ "$ar_val" == "$val" ]]; then
            return 0
        fi
    done

    return 1
}

# shellcheck disable=SC2329
function is_array_contains_all() {
    # shellcheck disable=SC2034
    local test_arr_name="$1"
    local vals_arr_name="$2"
    local has_not_arr_name="$3"

    if ! is_array_var "$test_arr_name"; then
        echo_error "Variable '$test_arr_name' is not array"
        return 255
    fi

    if ! is_array_var "$vals_arr_name"; then
        echo_error "Should contains variable '$vals_arr_name' is not array"
        return 255
    fi

    if ! is_array_var "$has_not_arr_name"; then
        echo_error "Has not vars dest variable '$has_not_arr_name' is not array"
        return 255
    fi

    if is_array_empty "$vals_arr_name"; then
        echo_error "Should be vals array '$vals_arr_name' is empty"
        return 255
    fi

    local -n is_array_contains_alls_vars_arr="$vals_arr_name"
    local -n is_array_contains_alls_not_contains_dest="$has_not_arr_name"

    indx="-1"
    for should_val in "${is_array_contains_alls_vars_arr[@]}"; do
        if ! is_array_has_val "$test_arr_name" "$should_val"; then
            ((indx++)) || true
            # shellcheck disable=SC2034
            is_array_contains_alls_not_contains_dest["$indx"]="$should_val"
        fi
    done

    if [[ "$indx" == "-1" ]]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function is_array_contains_all_via_args() {
    # shellcheck disable=SC2034
    local test_arr_name="$1"
    local has_not_arr_name="$2"

    shift
    shift

    local -a is_array_contains_all_via_args_should_vals=()
    for val in "$@"; do
        is_array_contains_all_via_args_should_vals+=("$val")
    done

    is_array_contains_all "$test_arr_name" "is_array_contains_all_via_args_should_vals" "$has_not_arr_name"
    return $?
}

# shellcheck disable=SC2329
function is_array_check_only_contains_all() { 
    # shellcheck disable=SC2034
    local test_arr_name="$1"
    local vals_arr_name="$2"

    # shellcheck disable=SC2034
    local -a is_array_check_only_contains_all_dest=()

    if is_array_contains_all "$test_arr_name" "$vals_arr_name" "is_array_check_only_contains_all_dest"; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function is_array_check_only_contains_all_via_args() { 
    # shellcheck disable=SC2034
    local test_arr_name="$1"
    shift

    local -a is_array_check_only_contains_all_via_args_vals=()
    for val in "$@"; do
        is_array_check_only_contains_all_via_args_vals+=("$val")
    done

    # shellcheck disable=SC2034
    local -a is_array_check_only_contains_all_via_args_dest=()

    is_array_contains_all "$test_arr_name" "is_array_check_only_contains_all_via_args_vals" "is_array_check_only_contains_all_via_args_dest"
    return $?
}

# shellcheck disable=SC2329
function is_args_has_len() {
    local should_len="$1"
    shift

    if ! check_is_number "$should_len"; then
        echo_error "should len '$should_len' is not number"
        return 255
    fi

    local len_args="$#"
    
    num_eq "$len_args" "$should_len"
    return $?
}

# shellcheck disable=SC2329
function is_args_empty() {
    is_args_has_len "0" "$@"
    return $?
}

# shellcheck disable=SC2329
function is_args_has_val() {
    local val="$1"
    shift
    
    for arg in "$@"; do
        if [[ "$arg" == "$val" ]]; then
            return 0
        fi
    done

    return 1
}

# End lib-bash/src/include/02_base_type_04_arrays.sh

# Start lib-bash/src/include/02_base_type_05_dict.sh

# shellcheck disable=SC2034
CONST_DICT_DIFF_OUT_ADD_PREFIX="  + "
# shellcheck disable=SC2034
CONST_DICT_DIFF_OUT_CHANGE_PREFIX="  ~ "
# shellcheck disable=SC2034
CONST_DICT_DIFF_OUT_DELETE_PREFIX="  - "

# shellcheck disable=SC2329
function is_dict_has_len() {
    local var_name="$1"
    local should_len="$2"

    __is_array_dict_has_len "is_dict_var" "$should_len" "$var_name"
    return $?
}

# shellcheck disable=SC2329
function is_dict_empty() {
    local var_name="$1"

    is_dict_has_len "$var_name" "0"
    return $?
}

# shellcheck disable=SC2329
function is_dict_has_key() {
    local var_name="$1"
    local key="$2"

    if ! is_dict_var "$var_name"; then
        echo_error "Variable '$var_name' is not dict for is_dict_has_key"
        return 255
    fi

    local -n is_dict_has_key_dict="$var_name"

    if [[ -v is_dict_has_key_dict["$key"] ]]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function is_dict_has_not_val() {
    local var_name="$1"
    local val="$2"

    if ! is_dict_var "$var_name"; then
        echo_error "Variable '$var_name' is not dict for is_dict_has_not_val"
        return 255
    fi

    local -n is_dict_has_val_dict="$var_name"

    for kk in "${!is_dict_has_val_dict[@]}"; do
        local vd="${is_dict_has_val_dict[$kk]}"
        if str_eq "$vd" "$val"; then
            echo_error "val '$val' is present for key '$kk' in dict $var_name"
            return 1
        fi
    done

    return 0
}

# shellcheck disable=SC2329
function is_dict_has_val() {
    local var_name="$1"
    local val="$2"

    if ! is_dict_var "$var_name"; then
        echo_error "Variable '$var_name' is not dict for is_dict_has_val"
        return 255
    fi

    if ! is_dict_has_not_val "$var_name" "$val" 2>&1; then
        return 0
    fi

    echo_error "val '$val' is not present for dict $var_name"
    return 1
}

# shellcheck disable=SC2329
function dict_get_val() {
    local var_name="$1"
    local key="$2"

    local ret_code="0"
    if is_dict_has_key "$var_name" "$key"; then
        local -n dict_get_key_dict="$var_name"
        echo -n "${dict_get_key_dict[$key]}"
        return 0
    else
        ret_code="$?"
        return "$ret_code"
    fi
}

# shellcheck disable=SC2329
function dict_get_diff() {
    local target_dict_name="$1"
    local new_dict_name="$2"
    local diff_dict_name="$3"
    local diff_deleted_arr_name="$4"

    if ! is_dict_var "$new_dict_name"; then
        echo_error "New dict name '$new_dict_name' is not dict"
        return 255
    fi

    if ! is_dict_var "$target_dict_name"; then
        echo_error "Target dict name '$target_dict_name' is not dict"
        return 255
    fi

    if ! is_dict_var "$diff_dict_name"; then
        echo_error "Diff destination dict name '$diff_dict_name' is not dict"
        return 255
    fi

    if ! is_array_var "$diff_deleted_arr_name"; then
        echo_error "Diff deleted keys destination array name '$diff_deleted_arr_name' is not array"
        return 255
    fi

    local -n get_diff_new_dict="$new_dict_name"
    local -n get_diff_target_dict="$target_dict_name"
    local -n get_diff_diff_dict="$diff_dict_name"
    local -n get_diff_diff_deleted_arr="$diff_deleted_arr_name"

    local has_diff="false"

    for key in "${!get_diff_new_dict[@]}"; do
        local val="${get_diff_new_dict[$key]}"
        local target_val=""
        if ! target_val="$(dict_get_val "$target_dict_name" "$key")"; then
            get_diff_diff_dict["$key"]="$val"
            has_diff="true"
            continue
        fi

        if [[ "$val" != "$target_val" ]]; then
            # shellcheck disable=SC2034
            get_diff_diff_dict["$key"]="$val"
            has_diff="true"
        fi
    done

    local del_indx="-1"
    for key_t in "${!get_diff_target_dict[@]}"; do
        if ! is_dict_has_key "$new_dict_name" "$key_t"; then
            ((del_indx++)) || true
            # shellcheck disable=SC2034
            get_diff_diff_deleted_arr["$del_indx"]="$key_t"
            has_diff="true"
        fi
    done

    if [[ "$has_diff" == "true" ]]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function dict_print_diff() { 
    local diff_dict_name="$1"
    local deleted_arr_name="$2"
    local echo_fun="${3:-echo}"
    local orig_dict_name="${4:-}"

    local -n dict_print_diff_diff_dict="$diff_dict_name" 
    local -n dict_print_diff_deleted_array="$deleted_arr_name"

    local -a added=() 
    local -a changed=() 

    for c_key in "${!dict_print_diff_diff_dict[@]}"; do
        c_val="${dict_print_diff_diff_dict[$c_key]}"
        
        local msg_ch="'$c_key': '$c_val'"
        if [ -n "$orig_dict_name" ]; then
            local origin_val=""
            if origin_val="$(dict_get_val "$orig_dict_name" "$c_key")"; then
                msg_ch="'$c_key': '$origin_val' -> '$c_val'"
            else
                added+=("${CONST_DICT_DIFF_OUT_ADD_PREFIX}'$c_key': '$c_val'")
                msg_ch=""
            fi
        fi

        if [ -n "$msg_ch" ]; then
            changed+=("${CONST_DICT_DIFF_OUT_CHANGE_PREFIX}$msg_ch")
        fi
    done

    if ! is_array_empty "added"; then
        "$echo_fun" "Added:"
        for ad_k in "${added[@]}"; do
            "$echo_fun" "$ad_k"
        done
    fi

    if ! is_array_empty "changed"; then
        "$echo_fun" "Changed:"
        for ch_v in "${changed[@]}"; do
            "$echo_fun" "$ch_v"
        done
    fi

    if ! is_array_empty "$deleted_arr_name"; then
        "$echo_fun" "Deleted:"
        for dk in "${dict_print_diff_deleted_array[@]}"; do
            "$echo_fun" "${CONST_DICT_DIFF_OUT_DELETE_PREFIX}'$dk'"
        done
    fi
}

# shellcheck disable=SC2329
function dict_print_diff_change_keys_filter() {
    local echo_str="$1"
    shift

    local -A __filtered_prefixes=()

    for key in "$@"; do
        __filtered_prefixes["${CONST_DICT_DIFF_OUT_CHANGE_PREFIX}'$key':"]="1"
        __filtered_prefixes["${CONST_DICT_DIFF_OUT_ADD_PREFIX}'$key':"]="2"
    done

    for ff in "${!__filtered_prefixes[@]}"; do
        if [[ "$echo_str" == "$ff"* ]]; then
            local ret_code="${__filtered_prefixes[$ff]}"
            echo -n "${ff} '**FILTERED**'"
            return "$ret_code"
        fi
    done
    
    echo -n "$echo_str"
    return 0
 }

# End lib-bash/src/include/02_base_type_05_dict.sh

# Start lib-bash/src/include/02_base_type_06_timestamp.sh

# shellcheck disable=SC2329
function get_unix_timestamp() { 
    echo -n "$(date +%s)"
}

# shellcheck disable=SC2329
function is_timeout_exceeded() {
    local timeout="$1" 
    local start_time="$2" 
    
    # shellcheck disable=SC2155
    local cur_time="$(get_unix_timestamp)"

    if num_has_delta "$timeout" "$cur_time" "$start_time"; then
        return 0
    fi

    return 1
}

# End lib-bash/src/include/02_base_type_06_timestamp.sh

# Start lib-bash/src/include/03_base_system_01_bash_01_base.sh

# shellcheck disable=SC2034
CONST_ARCH_AMD64="amd64"
# shellcheck disable=SC2034
CONST_ARCH_ARM64="arm64"

# shellcheck disable=SC2329
function trap_all() {
    local fn="${1:-}"
    
    if [ -z "$fn" ]; then
        return 0
    fi

    if ! is_function_declared "$fn"; then
        echo_error "Function '$fn' is not declared for trap"
        return 1
    fi

    # shellcheck disable=SC2086
    trap $fn EXIT
    # shellcheck disable=SC2086
    trap $fn SIGINT
    # shellcheck disable=SC2086
    trap $fn SIGTERM

    echo_debug "Set trap function '$fn' for EXIT SIGINT SIGTERM"

    return 0
}

# shellcheck disable=SC2329
function get_env_value_or_default() {
    local var_name="$1"
    local default_val="${2-}"

    if ! [[ -v "$var_name" ]]; then
        echo -n "$default_val"
        return 0
    fi

    echo -n "${!var_name}"
    return 0
}

# shellcheck disable=SC2329
function get_envs_dict() {
    local var_name="$1"
    
    local env_out=""
    if ! env_out="$(env)"; then
        echo_error "Cannot get current envs"
        return 1
    fi

    local -a envs_strings=()

    if ! split_by_new_line "envs_strings" "$env_out"; then
        echo_error "Cannot split env out by new line"
        return 1
    fi

    local -n get_envs_map_target="$var_name"

    local indx="-1"
    for one_env_str in "${envs_strings[@]}"; do
        ((indx++)) || true

        if [ -z "$one_env_str" ]; then
            continue
        fi

        local -a key_val=()
        if ! split_by_eq "key_val" "$one_env_str"; then
            echo_error "Cannot split one env str $indx by '='"
            return 1
        fi

        if is_array_has_len "key_val" "1"; then
            get_envs_map_target["${key_val[0]}"]=""
            continue
        fi

        local name="${key_val[0]}"
        local val=""

        local kv_indx="-1"
        for vv in "${key_val[@]}"; do
            ((kv_indx++)) || true
            if num_eq "$kv_indx" "0"; then
                continue
            fi
            val="$(append_str_with_separator "=" "$val" "$vv")"
        done

        # shellcheck disable=SC2034
        get_envs_map_target["$name"]="$val"
    done

    return 0
}


# shellcheck disable=SC2329
function load_envs_file() {
    local envs_file="$1"

    if [ -z "$envs_file" ]; then
        echo_error "envs file not passed"
        return 1
    fi

    if [ ! -f "$envs_file" ]; then
        echo_error "Envs file '$envs_file' not found or not file"
        return 1
    fi

    set -a  
    # shellcheck disable=SC1090
    if ! source "$envs_file"; then
        set +a
        echo_error "Cannot source envs file '$envs_file'"
        return 1 
    fi

    set +a

    return 0
}

# shellcheck disable=SC2329
function do_retry_func() {
    local sleep_time="$1"
    local attempts="$2"
    local action="$3"
    local fun_name="$4"

    shift
    shift
    shift
    shift

    if ! is_function_declared "$fun_name"; then
        echo_error "function '$fun_name' is not declared for do retry"
        return 255
    fi

    if ! is_number_positive_or_zero "$sleep_time" > /dev/null; then
        echo_error "Sleep time '$sleep_time' should be positive or zero for do retry"
        return 255 
    fi

    if ! is_number_positive "$attempts" > /dev/null; then
        echo_error "Attempts '$attempts' should be positive for do retry"
        return 255 
    fi

    local last_ret_code="0"
    for ii in $(seq 1 "$attempts"); do
        if ! num_eq "$ii" "1"; then
            echo_warn "[${ii}/${attempts}] $action failed with exit code '$last_ret_code'. Sleep '$sleep_time's before next attempt"
            sleep "$sleep_time"
        fi

        if "$fun_name" "$@"; then
            return 0
        else
            last_ret_code="$1"
        fi
    done

    echo_error "$action failed after $attempts attempts"
    return "$last_ret_code"
}

# Print normalized release archive architecture name for the current machine.
# Known architectures are mapped to CONST_ARCH_* constants. If the architecture
# is unknown and failing is disabled, the raw uname value is printed.
# Writes the architecture name to stdout without a trailing newline.
#
#   Arguments:
#     $1 - If passed true - fail with error on unknown arch.
#          Otherwise - print raw arch from uname for unknown arch.
#          Optional. Default: true
#
#   Return errors:
#     1 - Cannot detect machine architecture or architecture is unsupported when $1 is true.
# shellcheck disable=SC2329
function get_system_arch() {
    local should_fail="${1:-true}"
    local machine_arch=""
    if ! machine_arch="$(uname -m)"; then
        echo_error "Cannot detect machine architecture"
        return 1
    fi

    machine_arch="$(trim_spaces "$machine_arch")"

    if [ -z "$machine_arch" ]; then
        echo_error "Cannot detect machine architecture"
        return 1
    fi

    case "$machine_arch" in
        x86_64|amd64)
            echo -n "$CONST_ARCH_AMD64"
            return 0
            ;;
        aarch64|arm64)
            echo -n "$CONST_ARCH_ARM64"
            return 0
            ;;
        *)
            if [[ "$should_fail" == "true" ]]; then
                echo_error "Unsupported machine architecture '$machine_arch'"
                return 1
            fi
            echo -n "$machine_arch"
            return 0
            ;;
    esac
}

# End lib-bash/src/include/03_base_system_01_bash_01_base.sh

# Start lib-bash/src/include/03_base_system_01_bash_02_shebang.sh

# Use should only sh support only function here
# because this file can be imported standalone

# shellcheck disable=SC2034
export CONST_SCRIPT_RAN_WITH_NEW_SHEBANG_VAL="__re_ren_with_new_shebang__"

# shellcheck disable=SC2329
get_shebang_header() {
    # bash not correct handle shebang and set 
    # when write file! 
    printf "#"
    printf '!/usr/bin/env bash\n\n'
    printf 'se'
    printf 't -Eeuo pipefail\n\n'
    return 0
}

# shellcheck disable=SC2329
write_shebang_header() {
    get_shebang_header > "$1"
}

# shellcheck disable=SC2329
rerun_script_with_new_shebang() {
    if [ "${SCRIPT_RAN_WITH_NEW_SHEBANG:-}" = "$CONST_SCRIPT_RAN_WITH_NEW_SHEBANG_VAL" ]; then
        return 255
    fi

    __echo_red_shebang(){
        printf "\033[1;31m%s\033[0m\n" "${1:-}" >&2
    }

    __script_path_shebang="${1:-}"

    if [ -z "$__script_path_shebang" ]; then
        __echo_red_shebang "Script path is empty"
        return 1
    fi

    if [ ! -s "$__script_path_shebang" ]; then
        __echo_red_shebang "Script '$__script_path_shebang' not found or empty"
        return 1
    fi

    shift

    if ! __pwd_shebang_script="$(pwd)"; then
        __echo_red_shebang "Cannot run pwd"
        return 1
    fi

    export SCRIPT_RAN_WITH_NEW_SHEBANG_FILE=""
    if ! SCRIPT_RAN_WITH_NEW_SHEBANG_FILE="$(mktemp -p "$__pwd_shebang_script" "tmp-sync.sh.XXXXXX")"; then
        __echo_red_shebang "Cannot create tempt file for new shebang replace"
        return 1
    fi

    if ! chmod 755 "$SCRIPT_RAN_WITH_NEW_SHEBANG_FILE"; then
        __echo_red_shebang "Cannot chmod 755 '$SCRIPT_RAN_WITH_NEW_SHEBANG_FILE'"
        return 1
    fi

    __cleanup_shebang_run_tmp_file() {
        __script_file_shebang_rm="${SCRIPT_RAN_WITH_NEW_SHEBANG_FILE:-}"
        
        if [ -z "$__script_file_shebang_rm" ]; then
            return 0
        fi

        if [ ! -f "$__script_file_shebang_rm" ]; then
            return 0
        fi

        if ! rm -f "$__script_file_shebang_rm"; then
            __echo_red_shebang "Cannot remove temp script file '$__script_file_shebang_rm'"
        fi
    }

    trap __cleanup_shebang_run_tmp_file EXIT

    write_shebang_header "$SCRIPT_RAN_WITH_NEW_SHEBANG_FILE"
    if ! cat "$__script_path_shebang" >> "$SCRIPT_RAN_WITH_NEW_SHEBANG_FILE"; then
        __echo_red_shebang "Cannot write script content to '$SCRIPT_RAN_WITH_NEW_SHEBANG_FILE'"
        return 1
    fi

    export SCRIPT_ORIGINAL_PATH="$__script_path_shebang"
    export SCRIPT_RAN_WITH_NEW_SHEBANG="$CONST_SCRIPT_RAN_WITH_NEW_SHEBANG_VAL"
    
    __ret_code="0"
    if bash "$SCRIPT_RAN_WITH_NEW_SHEBANG_FILE" "$@"; then
        true
    else
        __ret_code="$?"
    fi
    
    __cleanup_shebang_run_tmp_file

    exit "$__ret_code"
}

# End lib-bash/src/include/03_base_system_01_bash_02_shebang.sh

# Start lib-bash/src/include/03_base_system_02_input.sh

# shellcheck disable=SC2034
CONST_NOT_ASK_VAL="__not_ask__"
# shellcheck disable=SC2034
CONST_ASK_VAL="__should_ask__"

# shellcheck disable=SC2034
CONST_READ_ERROR_RET_CODE="254"
# shellcheck disable=SC2034
CONST_READ_ERROR_WITH_TIMEOUT_RET_CODE="255"

function __prepare_prompt_str() {
    local prompt="${1:-No prompt}"
    local yes_no_out="${2:-}"
    local timeout="${3:-}"

    local yes_no=""
    if [ -n "$yes_no_out" ]; then
        # shellcheck disable=SC2059
        yes_no="$(printf " \e${CONST_COLOR_GREEN}[y/n]\e${CONST_COLOR_NO}")"
    fi

    local timeout_msg=""
    if [ -n "$timeout" ]; then
        timeout_msg="[Read timeout ${timeout}s] "
    fi

    printf "> \e${CONST_COLOR_YELLOW}${timeout_msg}%s\e${CONST_COLOR_NO}${yes_no}: " "$prompt"
}

function __prepare_read_timeout_args() {
    local timeout="${1:-}"

    local timeout_args=""
    local res_timeout=""
    if [ -n "$timeout" ]; then
        if ! res_timeout="$(is_number_positive "$timeout")"; then
            echo_error "Incorrect timeout '$timeout'"
            return 1
        fi

        echo -n "-t $res_timeout"
        return 0
    fi

    echo -n ""
    return 0
}

function __read_error_handle() { 
    local timeout="${1:-}"

    local err_msg="Read error"
    local ret_code="$CONST_READ_ERROR_RET_CODE"
    
    if [ -n "$timeout" ]; then
        ret_code="$CONST_READ_ERROR_WITH_TIMEOUT_RET_CODE"
        err_msg="$err_msg or timeout ${timeout}s is reached"
    fi

    echo_error "${CONST_NEW_LINE}$err_msg"
    return "$ret_code"
}

# shellcheck disable=SC2329
function ask_user() {
    local prompt="${1:-No prompt}"
    local not_ask="${2:-no}"
    local timeout="${3:-}"

    if [[ "$not_ask" == "$CONST_NOT_ASK_VAL" ]]; then
        return 0
    fi

    local timeout_args=""
    if ! timeout_args="$(__prepare_read_timeout_args "$timeout")"; then
        return 1
    fi

    local answer=""

    # shellcheck disable=SC2162
    # shellcheck disable=SC2229
    # shellcheck disable=SC2086
    if ! read $timeout_args -p "$(__prepare_prompt_str "$prompt" "print_yn" "$timeout")" answer; then
        local ret_code="$CONST_READ_ERROR_RET_CODE"
        if __read_error_handle "$timeout"; then
            true
        else
            ret_code="$?"
        fi
        return "$ret_code"
    fi

    if [[ "$answer" == "y" ]]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function ask_user_choice_with_timeout() {
    local prompt="${1:-No prompt}"
    local timeout="${2:-}"
    
    shift
    shift

    local timeout_args=""
    if ! timeout_args="$(__prepare_read_timeout_args "$timeout")"; then
        return 1
    fi

    local answer=""

    # shellcheck disable=SC2162
    # shellcheck disable=SC2229
    # shellcheck disable=SC2086
    if ! read $timeout_args -p "$(__prepare_prompt_str "$prompt" "" "$timeout")" answer; then
        local ret_code="$CONST_READ_ERROR_RET_CODE"
        if __read_error_handle "$timeout"; then
            true
        else
            ret_code="$?"
        fi
        return "$ret_code"
    fi

    for to_check in "$@"; do
        if [[ "$answer" == "$to_check" ]]; then
            echo -n "$answer"
            return 0
        fi
    done

    echo_error "Incorrect answer '$answer'"

    return 1
}

# shellcheck disable=SC2329
function ask_user_choice() {
    local prompt="${1:-No prompt}"

    shift
    
    local answer=""
    local ret_code=""
    if answer="$(ask_user_choice_with_timeout "$prompt" "" "$@")"; then
        true
    else
        ret_code="$?"
        return "$ret_code"
    fi

    echo -n "$answer"
    return 0
}

# shellcheck disable=SC2329
function ask_user_raw() {
    local prompt="${1-:No prompt}"
    local validator="${2:-${CONST_NO_VALIDATE}}"
    local timeout="${3:-}"

    local timeout_args=""
    if ! timeout_args="$(__prepare_read_timeout_args "$timeout")"; then
        return 1
    fi
    
    local answer=""

    # shellcheck disable=SC2162
    # shellcheck disable=SC2229
    # shellcheck disable=SC2086
    if ! read $timeout_args -p "$(__prepare_prompt_str "$prompt" "" "$timeout")" answer; then
        local ret_code="$CONST_READ_ERROR_RET_CODE"
        if __read_error_handle "$timeout"; then
            true
        else
            ret_code="$?"
        fi
        return "$ret_code"
    fi

    if [[ "$validator" == "$CONST_NO_VALIDATE" ]]; then
        echo -n "$answer"
        return 0
    fi

    local res=""

    if ! res="$($validator "$answer" "$CONST_ARG_PASSED")"; then
        echo_error "Incorrect answer '$answer': $res"
        return 1
    fi

    echo -n "$res"
    return 0
}

# End lib-bash/src/include/03_base_system_02_input.sh

# Start lib-bash/src/include/03_base_system_03_fs_01_validate.sh

# shellcheck disable=SC2034
CONST_PRIVATE_USERNAME_GROUP_NAME_RE="[a-z][a-z0-9-]{0,30}"

# shellcheck disable=SC2329
function check_is_permission_oct_valid() {
    local perm="$1"

    local perm_nums="01234567"
    local perm_re="^[$perm_nums]{3}[$perm_nums]?\$"
    if ! [[ "$perm" =~ $perm_re ]]; then
        echo_error "Permission number '$perm' is incorrect. Should match '$perm_re'"
        return 1
    fi

    echo -n "$perm"
    return 0
}

# shellcheck disable=SC2329
function check_is_username_valid() {
    local name="$1"

    local name_re="^${CONST_PRIVATE_USERNAME_GROUP_NAME_RE}\$"
    if ! [[ "$name" =~ $name_re ]]; then
        echo_error "Username or group '$name' is incorrect. Should match '$name_re'"
        return 1
    fi

    echo -n "$name"
    return 0
}


# shellcheck disable=SC2329
function check_is_chown_str_valid() {
    local str="$1"

    local num_re="^[0-9]+(:[0-9]+)?\$"

    if [[ "$str" =~ $num_re ]]; then
        echo -n "$str"
        return 0
    fi

    local name_re="^${CONST_PRIVATE_USERNAME_GROUP_NAME_RE}(:${CONST_PRIVATE_USERNAME_GROUP_NAME_RE})?\$"

    if ! [[ "$str" =~ $name_re ]]; then
        echo_error "Chown string '$str' is incorrect. Should match '$name_re' or '$num_re'"
        return 1
    fi

    echo -n "$str"
    return 0
}

# shellcheck disable=SC2329
function check_file_is_not_empty() {
    local val="$1"

    local real=""

    if ! real="$(realpath "$val")"; then
        echo_error "Cannot extract real path for '$val'"
        return 1
    fi

    if [ ! -f "$real" ]; then
        echo_error "'$val' is not file!"
        return 1
    fi

    if [ ! -s "$real" ]; then
        echo_error "'$val' is empty file!"
        return 1
    fi

    echo -n "$real"
    return 0
}

# End lib-bash/src/include/03_base_system_03_fs_01_validate.sh

# Start lib-bash/src/include/03_base_system_03_fs_02_path.sh

# shellcheck disable=SC2329
function delete_file() {
    if ! rm "$1"; then
        echo_error "$1 not deleted!"
        return 1
    fi

    echo_info "$1 deleted"
}

# shellcheck disable=SC2329
function is_path_exists() {
    local path="$1"

    if [ -e "$path" ]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function is_file_path_exists() {
    local path="$1"

    if [ -f "$path" ]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function is_dir_path_exists() {
    local path="$1"

    if [ -d "$path" ]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function get_base_name_for_path() {
    local path="$1"

    local full=""
    if ! full="$(realpath "$path")"; then
        echo_error "Cannot get full path '$path'"
        return 1
    fi

    local base=""
    if ! base="$(basename "$full")"; then
        echo_error "Cannot get base name for '$path'"
        return 1
    fi

    echo -n "$base"
    return 0
}

# End lib-bash/src/include/03_base_system_03_fs_02_path.sh

# Start lib-bash/src/include/03_base_system_03_fs_03_perm.sh

# shellcheck disable=SC2329
function __run_stat_with_format() {
    local path="$1"
    local format="$2"

    if str_empty "$path"; then
        echo_error "Path for run stat is empty"
        return 1
    fi

    if str_empty "$format"; then
        echo_error "Format for run stat is empty for '$path'"
        return 1
    fi

    local out=""
    if ! out="$(stat  --format "$format" "$path")"; then
        echo_error "Cannot run stat for '$path'"
        return 1
    fi

    echo -n "$out"
    return 0
}

# shellcheck disable=SC2329
function get_path_permission_mode() {
    local path="$1"

    local perm=""
    if ! perm="$(__run_stat_with_format "$path" "%a")"; then
        echo_error "Cannot get permission mode for '$path'"
        return 1
    fi

    echo -n "$perm"
    return 0
}

# shellcheck disable=SC2329
function get_path_owner() {
    local path="$1"

    local owner=""
    if ! owner="$(__run_stat_with_format "$path" "%U:%G")"; then
        echo_debug "Cannot get owner for '$path' in human format. Try get ids"
        if ! owner="$(__run_stat_with_format "$path" "%u:%g")"; then
            echo_error "Cannot get owner for path '$path'"
            return 1
        fi
    fi

    echo -n "$owner"
    return 0
}

# shellcheck disable=SC2329
function set_path_perm_with_owner() {
    local path="$1"
    local perm="$2"
    local owner="${3:-}"

    local full_path=""
    if ! full_path="$(realpath "$path")"; then
        echo_error "Cannot get full path for '$path' for set owner and permissions"
        return 1
    fi

    if ! check_is_permission_oct_valid "$perm" > /dev/null; then
        echo_error "Invalid permission mode '$perm' for path '$path'"
        return 1
    fi

    if ! str_empty "$owner"; then
        if ! check_is_chown_str_valid "$owner" > /dev/null; then
            echo_error "Invalid owner '$owner' for path '$path'"
            return 1
        fi

        if ! chown "$owner" "$full_path"; then
            echo_error "Cannot chown path '$full_path' to '$owner'"
            return 1
        fi
    fi

    if ! chmod "$perm" "$full_path"; then
        echo_error "Cannot chmod path '$full_path' to '$perm'"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function set_only_user_perm_for_path() {
    local path_to_set="$1"
    local user_for_set="$2"
    local group_for_set="${3:-}"

    if str_empty "$path_to_set"; then
        echo_error "Path for set path permissions not pass as first arg"
        return 1
    fi

    if str_empty "$user_for_set"; then
        echo_error "User set file permissions for path '$path_to_set' not pass"
        return 1
    fi

    if str_empty "$group_for_set"; then
        group_for_set="$user_for_set"
    fi

    local full_path=""

    if ! full_path="$(realpath "$path_to_set")"; then
        echo_error "Cannot extract real path for '$path_to_set'"
        return 1
    fi

    local perm=""

    if [ -d "$full_path" ]; then
        if str_eq "$user_for_set" "$group_for_set"; then
            perm="700"
        else
            perm="770"
        fi
    else
        if str_eq "$user_for_set" "$group_for_set"; then
            perm="600"
        else
            perm="660"
        fi
    fi

    if str_empty "$perm"; then
        echo_error "Internal error: cannot resolve chmod perm for path '$path_to_set'"
        return 1
    fi

    local chown_user="${user_for_set}:${group_for_set}"

    if ! set_path_perm_with_owner "$full_path" "$perm" "$chown_user"; then
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function set_only_root_perm_for_path() {
    local path_to_set="$1"

    set_only_user_perm_for_path "$path_to_set" "root"
    return $?
}

# End lib-bash/src/include/03_base_system_03_fs_03_perm.sh

# Start lib-bash/src/include/03_base_system_03_fs_04_tmp.sh

# shellcheck disable=SC2034
CONST_FS_SYNC_TMP_DIR_DEFAULT="/root/tmp-sync"

# shellcheck disable=SC2329
function __create_fs_set_tmp_dir() {
    local path="$1"

    if is_path_exists "$path"; then
        if ! is_dir_path_exists "$path"; then
            echo_error "Cannot set sync tmp dir '$path'. Path exists and not dir"
            return 1
        fi
        return 0
    fi

    if ! mkdir -p "$path"; then
        echo_error "Cannot create sync tmp dir '$path'"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function sync_fs_set_tmp_dir() {
    local path="$1"

    if str_eq "${__SYNC_FS_TMP_DIR:-}" "$path"; then
        return 0
    fi

    if ! __create_fs_set_tmp_dir "$path"; then
        return 1
    fi

    export __SYNC_FS_TMP_DIR="$path"

    return 0
}

# shellcheck disable=SC2329
function __run_mktemp() {
    if ! str_empty "${__SYNC_FS_TMP_DIR:-}"; then
        TMPDIR="$__SYNC_FS_TMP_DIR" mktemp "$@"
        return $?
    fi

    mktemp "$@"
    return $?
}

# shellcheck disable=SC2329
function get_tmp_file_name() {
    local prefix="${1:-}"
    local keep_file="${2:-false}"

    local mktmp_args=()

    local err_pref=""

    if ! str_empty "$prefix"; then
        err_pref=" for prefix '$prefix'"
        mktmp_args=("-t")
        mktmp_args+=("${prefix}.XXXXXXXX")
    fi

    local res_name=""
    if ! res_name="$(__run_mktemp "${mktmp_args[@]}")"; then
        echo_error "Cannot create temp file${err_pref}"
        return 1
    fi

    if str_empty "$res_name"; then
        echo_error "Cannot create temp file${err_pref} got empty file name"
        return 1
    fi

    if ! str_eq "$keep_file" "true"; then 
        if ! rm "$res_name"; then
            echo_error "Cannot remove temp file '$res_name'${err_pref} for only extract path"
            return 1
        fi
    fi

    echo -n "$res_name"
    return 0
}

# shellcheck disable=SC2329
function create_tmp_file() {
    local prefix="${1:-}"

    get_tmp_file_name "$prefix" "true"
    return $?
}

# shellcheck disable=SC2329
function temp_file_with_content() {
    local content="${1:-}"
    local prefix="${2:-}"

    local content_tmp_file=""
    if ! content_tmp_file="$(create_tmp_file "$prefix")"; then
        echo_error "Cannot create temp file for create content"
        return 1
    fi

    echo -n "$content" > "$content_tmp_file"

    echo -n "$content_tmp_file"

    return 0
}

# shellcheck disable=SC2329
function create_tmp_executable_file() {
    local prefix="${1:-}"

    local file_path=""
    if ! file_path="$(create_tmp_file "$prefix")"; then
        return 1
    fi

    if ! chmod 755 "$file_path"; then
        rm -f "$file_path" || true
        
        local err_msg_pref=""
        if ! str_empty "$prefix"; then
            err_msg_pref=" for prefix '$prefix'"
        fi

        echo_error "Cannot chmod to 755 temp file '$file_path'${err_msg_pref}"
        return 1
    fi

    echo -n "$file_path"

    return 0
}

# shellcheck disable=SC2329
function tmp_backup_file() {
    local path="$1"
    local prefix="${2:-}"

    if [ ! -f "$path" ]; then
        echo_error "Path '$path' is not file for backup"
        return 1
    fi

    local base=""
    if ! base="$(get_base_name_for_path "$path")"; then
        echo_error "Cannot get base name for '$path' for backup"
        return 1
    fi

    local perm=""
    if ! perm="$(get_path_permission_mode "$path")"; then
        echo_error "Cannot get permissions for '$path' for backup"
        return 1
    fi

    local owner=""
    if ! owner="$(get_path_owner "$path")"; then
        echo_error "Cannot get owner for '$path' for backup"
        return 1
    fi

    if ! str_empty "$prefix"; then
        prefix="${prefix}_"
    fi

    local bkp_path=""
    if ! bkp_path="$(create_tmp_file "${prefix}${base}")"; then
        echo_error "Cannot get backup file for '$path'"
        return 1
    fi

    if ! cp "$path" "$bkp_path"; then
        echo_error "Cannot cp backup file '$path' to '$bkp_path'"
        return 1
    fi

    if ! set_path_perm_with_owner "$bkp_path" "$perm" "$owner"; then
        rm -f "$bkp_path" || true
        echo_error "Cannot set perm for backup file '$bkp_path' to '$perm' and owner '$owner'"
        return 1
    fi

    echo -n "$bkp_path"

    return 0
}

# End lib-bash/src/include/03_base_system_03_fs_04_tmp.sh

# Start lib-bash/src/include/03_base_system_03_fs_05_sync.sh

# shellcheck disable=SC2329
function replace_file() {
    local src="$1"
    local dest="$2"
    local title="${3-Unknown}"
    local remove_src="${4:-true}"
    local not_ask="${5:-false}"

    function __replace_file_remove_src() {
        local __src="${1:-}"
        local __remove_src="${2:-}"
        local __title="${3:-}"

        if ! str_eq "$__remove_src" "true"; then
            return 0
        fi

        echo_info "'$__title' delete source '$__src'"

        if ! rm -f "$__src"; then
            echo_warn "'$__title' source file '$__src' not deleted!"
            return 0
        fi

        return 0
    }

    local ret_diff="0"

    if files_has_not_diff "$src" "$dest" "$title" "$CONST_OUT_DIFF_OR_HAS_DIFF"; then
        ret_diff="0"
    else
        ret_diff="$?"
    fi

    if num_eq "$ret_diff" "255"; then
        echo_error "Internal diff error. Source file '$src' not deleted"
        return 1
    fi

    if num_eq "$ret_diff" "0"; then
        echo_info "No diff."
        __replace_file_remove_src "$src" "$remove_src" "$title"
        return 0
    fi
    
    # prevent to break output
    sleep 1

    if ! ask_user "$title You can replace $dest with $src ?" "$not_ask"; then
        echo_error "Disallow replace $dest"
        __replace_file_remove_src "$src" "$remove_src" "$title"
        return 1
    fi

    local perm=""
    local owner=""

    if is_file_path_exists "$dest"; then
         if ! perm="$(get_path_permission_mode "$dest")"; then
            echo_error "Cannot get dest '$dest' permissions for '$title'"
            return 1
        fi

        if ! owner="$(get_path_owner "$dest")"; then
            echo_error "Cannot get dest '$dest' owner for '$title'"
            return 1
        fi
    fi

    if ! cp "$src" "$dest"; then
        echo_error "'$title' not replaced. Source '$src' not deleted"
        return 1
    fi

    if ! str_empty "$perm"; then
        echo "'$title' dest file exists. Change permissions to '$perm' and owner to '$owner'"
        if ! set_path_perm_with_owner "$dest" "$perm" "$owner"; then
            echo_error "'$title' replaced, but cannot set owner and permissions for dest '$dest'. Source '$src' not deleted"
            return 1
        fi
    fi

    __replace_file_remove_src "$src" "$remove_src" "$title"

    return 0
}

# shellcheck disable=SC2329
function sync_file_content() {
    local content="$1"
    local dest="$2"
    local title="${3-Unknown}"
    local not_ask="${4:-false}"

    if str_empty "$dest"; then
        echo_error "File for sync not passed"
        return 1
    fi

    local temp_file=""

    if ! temp_file="$(temp_file_with_content "$content")"; then
        echo_error "Cannot create temp file for content"
        return 1
    fi

    if ! replace_file "$temp_file" "$dest" "$title" "true" "$not_ask"; then
        echo_error "Cannot sync file '$dest'"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function sync_file_content_with_diff_ret_code() { 
    local content="$1"
    local dest="$2"
    local title="${3-Unknown}"
    local not_ask="${4:-false}"

    if [ -z "$dest" ]; then
        echo_error "File for sync not passed for '$title'"
        return 255
    fi

    local temp_file=""

    if ! temp_file="$(temp_file_with_content "$content")"; then
        echo_error "Cannot create temp file for content for '$title'"
        return 255
    fi

    if files_has_not_diff "$temp_file" "$dest" "$title" "false"; then
        ret_diff="0"
    else
        ret_diff="$?"
    fi

    if num_eq "$ret_diff" "255"; then
        echo_error "Internal diff error"
        if ! rm -f "$temp_file"; then
            echo_error "Cannot remove temp file for sync '$temp_file' for '$title'"
        fi
        return 255
    fi

    if num_eq "$ret_diff" "0"; then
        if ! rm -f "$temp_file"; then
            echo_warn "Cannot remove temp file for sync '$temp_file' for '$title'"
        fi
        return 0
    fi

    if ! replace_file "$temp_file" "$dest" "$title" "true" "$not_ask"; then
        echo_error "Cannot sync file '$dest' for '$title'"
        return 255
    fi

    return 1
}

# End lib-bash/src/include/03_base_system_03_fs_05_sync.sh

# Start lib-bash/src/include/03_base_system_04_pkg_01_base.sh

# shellcheck disable=SC2034
export SYS_PACKAGES_ENGINE_APT="apt"
# shellcheck disable=SC2034
export SYS_PACKAGES_ENGINE_APK="apk"

if [ -z "${SYS_PACKAGES_ENGINE:-}" ]; then
    export SYS_PACKAGES_ENGINE="$SYS_PACKAGES_ENGINE_APT"
fi

# shellcheck disable=SC2329
function get_package_manager() {
    echo -n "$SYS_PACKAGES_ENGINE"
}

# shellcheck disable=SC2329
function get_package_cmd() {
    local cmd_name="$1"
    case "$SYS_PACKAGES_ENGINE" in
        "$SYS_PACKAGES_ENGINE_APT")
            true
        ;;

        "$SYS_PACKAGES_ENGINE_APK")
            true
        ;;

        *)
            echo_error "SYS_PACKAGES_ENGINE '${SYS_PACKAGES_ENGINE}' incorrect"
            return 1
        ;;
    esac

    local res="${SYS_PACKAGES_ENGINE}_${cmd_name}"

    if ! is_function_declared "$res"; then
        echo_error "Internal error: '$res' func not declared!"
        return 1
    fi

    echo -n "$res"
    return 0
}

# End lib-bash/src/include/03_base_system_04_pkg_01_base.sh

# Start lib-bash/src/include/03_base_system_04_pkg_02_apk.sh

# shellcheck disable=SC2329
function apk_upgrade() {
    if ! apk upgrade; then 
        echo_error "Cannot run apk upgrade!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function apk_update() {
    if ! apk update; then 
        echo_error "Cannot run apk update!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function apk_install() {
    if ! apk add --no-cache "$@"; then
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function apk_search() {
    if apk info -e "$1" &> /dev/null; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function apk_remove() {
    if ! apk del "$@"; then
        return 1
    fi

    return 0
}

# Check for apk packages that were automatically installed and are no longer required.
# apk does not support the "no longer required" package state, so this is a no-op
# that writes nothing to stdout.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     0 - Always succeeds.
# shellcheck disable=SC2329
function apk_get_autoremove_packages() {
    return 0
}

# Remove apk packages that were automatically installed and are no longer required.
# apk does not support the "no longer required" package state, so this is a no-op
# that returns without error.
#
#   Arguments:
#     $1 - Not-ask marker. Ignored.
#          Optional. Default: ""
#
#   Return errors:
#     0 - Always succeeds.
# shellcheck disable=SC2329
function apk_autoremove() {
    local not_ask="${1:-}"
    echo_debug "apk does not support autoremove (not_ask='${not_ask}'), skip"
    return 0
}

# Clean apk package cache
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot clean apk package cache.
# shellcheck disable=SC2329
function apk_cleanup_cache() {
    if ! apk cache clean; then
        echo_error "Cannot run apk cache clean!"
        return 1
    fi

    return 0
}

# End lib-bash/src/include/03_base_system_04_pkg_02_apk.sh

# Start lib-bash/src/include/03_base_system_04_pkg_02_apt.sh

# shellcheck disable=SC2329
function apt_update() {
    if ! apt update; then 
        echo_error "Cannot run apt update!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function apt_upgrade() {
    if ! apt upgrade -y; then 
        echo_error "Cannot run apt upgrade!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function apt_install() {
    if ! apt install -y "$@"; then
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function apt_search() {
    if dpkg-query -s "$1" &> /dev/null; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function apt_remove() {
    if ! apt purge -y --auto-remove "$@"; then
        return 1
    fi

    return 0
}

# Check for apt packages that were automatically installed and are no longer required.
# Writes newline-separated package names to stdout without a trailing newline.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot simulate apt autoremove or parse its output.
# shellcheck disable=SC2329
function apt_get_autoremove_packages() {
    local simulate_out=""
    if ! simulate_out="$(LC_ALL=C apt -s autoremove 2>/dev/null)"; then
        echo_error "Cannot check packages for apt autoremove!"
        return 1
    fi

    local packages=""
    if ! packages="$(printf '%s\n' "$simulate_out" | awk '
        /^The following packages will be REMOVED:/ {
            collecting = "true"
            next
        }
        collecting == "true" {
            if ($0 ~ /^[[:space:]]+[^[:space:]]/) {
                for (i = 1; i <= NF; i++) {
                    print $i
                }
                next
            }
            collecting = "false"
            if (NF > 0) {
                exit
            }
        }
    ')"; then
        echo_error "Cannot parse apt autoremove packages!"
        return 1
    fi

    echo -n "$packages"
    return 0
}

# Remove apt packages that were automatically installed and are no longer required.
# Checks whether such packages exist first and asks the user before removing them
# unless the not-ask marker CONST_NOT_ASK_VAL is passed as the first argument.
# Disallowing removal is not an error.
#
#   Arguments:
#     $1 - Not-ask marker (CONST_NOT_ASK_VAL) to remove without asking user.
#          Optional. Default: CONST_ASK_VAL
#
#   Return errors:
#     1 - Cannot detect packages for autoremove or apt autoremove failed.
#     254 - Cannot read user answer.
#     255 - User answer timeout expired.
# shellcheck disable=SC2329
function apt_autoremove() {
    local not_ask="${1:-$CONST_ASK_VAL}"

    local packages_str=""
    if ! packages_str="$(apt_get_autoremove_packages)"; then
        return 1
    fi

    local -a packages=()
    local pkg_name=""
    while IFS= read -r pkg_name; do
        pkg_name="$(trim_spaces "$pkg_name")"
        if ! str_empty "$pkg_name"; then
            packages+=("$pkg_name")
        fi
    done <<< "$packages_str"

    if is_array_empty "packages"; then
        echo_debug "No apt packages to autoremove"
        return 0
    fi

    echo_info "The following packages were automatically installed and are no longer required:"
    echo_info "  ${packages[*]}"

    local ask_ret_code="0"
    if ask_user "Remove packages '${packages[*]}'?" "$not_ask"; then
        true
    else
        ask_ret_code="$?"
        if num_eq "$ask_ret_code" "1"; then
            echo_info "Skip removing packages"
            return 0
        fi
        echo_error "Cannot ask user about removing packages"
        return "$ask_ret_code"
    fi

    if ! apt autoremove -y; then
        echo_error "Cannot run apt autoremove!"
        return 1
    fi

    echo_info "Packages removed"
    return 0
}

# Clean apt package cache
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot clean apt package cache.
# shellcheck disable=SC2329
function apt_cleanup_cache() {
    if ! apt clean; then
        echo_error "Cannot run apt clean!"
        return 1
    fi

    return 0
}

# Stop apt unattended upgrades
#
#   Arguments:
#     $1 - Timeout for waiting finish unattended upgrades in seconds.
#          Optional. By default: 30
#
#   Return errors:
#     [1..255] - Failed to reconfigure dpkg packages.
# shellcheck disable=SC2329
function apt_stop_unattended_upgrades() {
    local timeout_sec="${1:-30}"
    local elapsed=0
    local pids=""

    function __get_uu_pids() {
        # find unattended-upgrade (exclude grep/awk)
        ps -eo pid=,args= | awk '
            /unattended-upgrade/ && !/awk/ {
                print $1
            }
        '
    }
    trap 'unset -f __get_uu_pids' RETURN

    pids="$(__get_uu_pids)"
    if [[ -z "${pids}" ]]; then
        return 0
    fi

    echo_info "Waiting up to ${timeout_sec}s for unattended-upgrades (PIDs: ${pids//$'\n'/ })..."

    # wait finish with timeout
    while [[ ${elapsed} -lt ${timeout_sec} ]]; do
        pids="$(__get_uu_pids)"
        [[ -z "${pids}" ]] && return 0
        sleep 2
        elapsed=$((elapsed + 2))
    done

    # soft SIGTERM
    pids="$(__get_uu_pids)"
    if [[ -n "${pids}" ]]; then
        echo_warn "Timeout reached. Sending SIGTERM to unattended-upgrades..."
        # shellcheck disable=SC2086
        kill -TERM ${pids} 2>/dev/null || true
        echo_info "Sleep 5s after killing with TERM (PIDs: ${pids//$'\n'/ })..."
        sleep 5
    fi

    # SIGKILL + kill apt/dpkg
    pids="$(__get_uu_pids)"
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
        echo_info "Sleep 2s after killing with KILL (uu PIDs: ${pids//$'\n'/ }) (apt PIDs: ${child_pids//$'\n'/ })..."
        sleep 2
    fi

    echo_info "Remove dpkg locks..."

    # cleanup lock-files and fix stopped package configuration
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
}

# End lib-bash/src/include/03_base_system_04_pkg_02_apt.sh

# Start lib-bash/src/include/03_base_system_04_pkg_03_iface.sh

# shellcheck disable=SC2329
function upgrade_all_packages() {
    local update_fun=""
    if ! update_fun="$(get_package_cmd update)"; then
        return 1
    fi

    local upgrade_fun=""
    if ! upgrade_fun="$(get_package_cmd upgrade)"; then
        return 1
    fi

    if ! "$update_fun"; then
        echo_error "Cannot run update"
        return 1
    fi

    if ! "$upgrade_fun"; then
        echo_error "Cannot run apt upgrade"
        return 1
    fi
}

# shellcheck disable=SC2329
function install_packages() {
    echo_info "Install packages '$*'..."

    local update_fun=""
    if ! update_fun="$(get_package_cmd update)"; then
        return 1
    fi

    local install_fun=""
    if ! install_fun="$(get_package_cmd install)"; then
        return 1
    fi

    if ! "$update_fun"; then 
        echo_error "Cannot run update indexes!"
        return 1
    fi

    if ! "$install_fun" "$@"; then
        echo_error "Cannot run install packages!"
        return 1
    fi

    echo_info "Packages $* installed!"
}

# shellcheck disable=SC2329
function check_packages_installed() {
    local search_fun=""
    if ! search_fun="$(get_package_cmd search)"; then
        return 1
    fi

    local all="true"
    while [[ $# -gt 0 ]]; do
        local name="$1"
        if ! "$search_fun" "$name"; then
            echo_warn "$name not installed..."
            all="false"
        fi
        shift
    done

    if [[ "$all" == "false" ]]; then
        return 1
    fi
    
    return 0
}

# Check for automatically installed packages that are no longer required and
# ask the user whether to remove them. Disallowing removal is not an error.
# For package managers that do not support the "no longer required" state,
# does nothing and returns 0.
#
#   Arguments:
#     $1 - Not-ask marker (CONST_NOT_ASK_VAL) to remove packages without asking user.
#          Optional. Default: CONST_ASK_VAL
#
#   Return errors:
#     1 - Cannot resolve package manager command, detect packages, or remove packages.
#     254 - Cannot read user answer.
#     255 - User answer timeout expired.
# shellcheck disable=SC2329
function autoremove_packages() {
    local not_ask="${1:-$CONST_ASK_VAL}"

    local autoremove_fun=""
    if ! autoremove_fun="$(get_package_cmd autoremove)"; then
        return 1
    fi

    if ! "$autoremove_fun" "$not_ask"; then
        echo_error "Cannot autoremove packages!"
        return 1
    fi

    return 0
}

# Cleanup package manager cache
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot resolve package manager command or clean packages cache.
# shellcheck disable=SC2329
function cleanup_packages_cache() {
    local cleanup_fun=""
    if ! cleanup_fun="$(get_package_cmd cleanup_cache)"; then
        return 1
    fi

    if ! "$cleanup_fun"; then
        echo_error "Cannot cleanup packages cache!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function remove_packages() {
    local search_fun=""
    if ! search_fun="$(get_package_cmd search)"; then
        return 1
    fi

    local remove_fun=""
    if ! remove_fun="$(get_package_cmd remove)"; then
        return 1
    fi

    local -a for_remove=()

    while [[ $# -gt 0 ]]; do
        local name="$1"
        if "$search_fun" "$name"; then
            for_remove+=("$name")
        fi
        shift
    done

    if is_array_empty "for_remove"; then
        echo_info "All passed packages already removed"
        return 0
    fi

    echo_info "Remove packages ${for_remove[*]}"
    
    if ! "$remove_fun" "${for_remove[@]}"; then
        echo_error "Some packages not removed!"
        return 1
    fi

    return 0
}

# End lib-bash/src/include/03_base_system_04_pkg_03_iface.sh

# Start lib-bash/src/include/03_base_system_05_service.sh

# shellcheck disable=SC2034
CONST_SYS_SERVICE_ENGINE_SYSTEMD="systemctl"
# shellcheck disable=SC2034
CONST_SYS_SERVICE_ENGINE_INITD="service"

declare -A _SYS_SERVICE_ENGINES_MAP=()
_SYS_SERVICE_ENGINES_MAP["$CONST_SYS_SERVICE_ENGINE_SYSTEMD"]="true"
_SYS_SERVICE_ENGINES_MAP["$CONST_SYS_SERVICE_ENGINE_INITD"]="true"

if [ -z "${SYS_SERVICE_ENGINE:-}" ]; then
    export SYS_SERVICE_ENGINE="$CONST_SYS_SERVICE_ENGINE_SYSTEMD"
fi

# shellcheck disable=SC2034
CONST_SERVICE_SKIP_RESTART_AFTER_REVERT_RET_CODE="250"

# shellcheck disable=SC2329
function get_sys_service_engine() {
    if [[ -v _SYS_SERVICE_ENGINES_MAP["$SYS_SERVICE_ENGINE"] ]]; then
        echo -n "$SYS_SERVICE_ENGINE"
        return 0
    fi

    echo_error "SYS_SERVICE_ENGINE '${SYS_SERVICE_ENGINE}' incorrect"
    return 1
}

# shellcheck disable=SC2329
function _get_sys_service_engine_fun() {
    local fun="$1"

    if ! service_engine="$(get_sys_service_engine)"; then
        echo_error "Cannot resolve system service engine"
        return 1
    fi

    local full_fun="${service_engine}_$fun"

    if ! is_function_declared "$full_fun"; then
        echo_error "Internal error: '$full_fun' func not declared!"
        return 1
    fi 

    echo -n "$full_fun"
    return 0
}

# shellcheck disable=SC2329
function systemctl_is_active() {
    local svc="$1"

    if systemctl is-active "$svc" > /dev/null; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function systemctl_is_enabled() {
    local svc="$1"

    if systemctl is-enabled "$svc" > /dev/null; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function systemctl_disable_all() {
    local srv="$1"

    if [ -z "$srv" ]; then
        echo_error "Service to disable not passed"
        return 1
    fi

    if ! systemctl_is_active "$srv"; then
        return 0
    fi

    echo_info "systemd service $srv is active. Disable..."

    if ! systemctl disable --now "$srv"; then
        echo_error "Cannot disable $srv"
        return 1
    fi

    if ! systemctl stop "$srv"; then
        echo_error "Cannot stop $srv"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function systemctl_enable_service() {
    local srv="${1:-}"

    if [ -z "$srv" ]; then
        echo_error "Service for enable not passed"
        return 1
    fi


    if ! systemctl enable --now "$srv"; then
        echo_error "Service '$srv' cannot enable"
        return 1
    fi
}

# shellcheck disable=SC2329
function systemctl_restart_service() {
    local srv="${1:-}"

    if [ -z "$srv" ]; then
        echo_error "Service for enable not passed"
        return 255
    fi


    if ! systemctl restart "$srv"; then
        echo_error "Service '$srv' cannot restarted"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function __run_inid_service() {
    local attempts="10"
    local sleep_time="2"
    local continue_err="Command failed: Not found"

    for i in $(seq 1 "$attempts"); do
        if ! num_eq "$i" "1"; then
            echo_warn "[${i}/${attempts}] Run 'service $*' failed. Sleep ${sleep_time}s before continue"
            sleep "$sleep_time"
        fi

        local out=""
        local res_code="0"
        if out="$(service "$@" 2>&1)"; then
            return 0
        else
            res_code="$?"
        fi

        if [[ "$out" =~ $continue_err ]]; then
            continue
        fi

        return "$res_code"
    done

    echo_error "Run 'service $*' failed after $attempts attempts"
    return 255
}

# shellcheck disable=SC2329
function service_disable_all() {
    local srv="$1"

    if [ -z "$srv" ]; then
        echo_error "Service to disable not passed"
        return 1
    fi

    if ! __run_inid_service "$srv" disable; then
        echo_error "Cannot disable $srv"
        return 1
    fi

    if ! __run_inid_service "$srv" stop; then
        echo_error "Cannot stop $srv"
        return 1
    fi
    return 0
}

# shellcheck disable=SC2329
function service_enable_service() {
    local srv="${1:-}"

    if [ -z "$srv" ]; then
        echo_error "Service for enable not passed"
        return 1
    fi


    if ! __run_inid_service "$srv" enable; then
        echo_error "Service '$srv' cannot enable"
        return 1
    fi

    if ! __run_inid_service "$srv" restart; then
        echo_error "Service '$srv' cannot restarted"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function service_restart_service() {
    local srv="${1:-}"

    if [ -z "$srv" ]; then
        echo_error "Service for enable not passed"
        return 255
    fi


    if ! __run_inid_service "$srv" restart; then
        echo_error "Service '$srv' cannot restarted"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function disable_and_stop_services() {
    local disable_fun=""
    if ! disable_fun="$(_get_sys_service_engine_fun "disable_all")"; then
        echo_error "Cannot get run function for disable and sto services"
    fi

    local -a not_disabled=()

    for srv in "$@"; do
        if ! "$disable_fun" "$srv"; then
            not_disabled+=("$srv")
        fi
    done

    if [[ "${#not_disabled[@]}" == 0 ]]; then
        return 0
    fi

    echo_error "Next services not disabled: ${not_disabled[*]}"
    return 1
}


# shellcheck disable=SC2329
function restart_service_with_revert() {
    local service_name="${1}"

    if [ -z "$service_name" ]; then
        echo_error "Service name for restart with revert is not passed"
        return 255
    fi

    shift

    local revert_func="${1:-}"
    local -a revert_func_args=()


    if [ -n "$revert_func" ]; then
        if ! is_function_declared "$revert_func"; then
            echo_error "Function to revert restart service '$revert_func' is not declared."
            return 255
        fi

        shift

        for r_arg in "$@"; do
            revert_func_args+=("$r_arg")
        done
    fi

    local restart_fun=""
    if ! restart_fun="$(_get_sys_service_engine_fun "restart_service")"; then
        echo_error "Cannot get run function for restart service '$service_name'"
        return 255
    fi
    

    echo_warn "Service '$service_name' will restart"
    if "$restart_fun" "$service_name"; then
       echo_green "Service '$service_name' was restarted"
       return 0
    fi

    echo_error "Service '$service_name' restart failed"
    if [ -z "$revert_func" ]; then
        return 1
    fi

    echo_warn "Run revert service '$service_name' function '$revert_func ${revert_func_args[*]}'"

    local ret_code_revert="0"
    if "$revert_func" "${revert_func_args[@]}"; then
        echo_warn "Restart service '$service_name' after successful revert"
        if ! "$restart_fun" "$service_name"; then
            echo_error "Service '$service_name' restart failed after revert"
        fi
    else
        ret_code_revert="$?"
        if num_eq "$ret_code_revert" "$CONST_SERVICE_SKIP_RESTART_AFTER_REVERT_RET_CODE"; then
            echo_info "Revert service '$service_name' successful but service should not restart"
            return 1
        fi

        echo_error "Revert service '$service_name' function failed"
    fi

    return 1
}

# End lib-bash/src/include/03_base_system_05_service.sh

# Start lib-bash/src/include/03_base_system_06_net.sh

# shellcheck disable=SC2329
function get_hostname() {
    local hst=""
    if ! hst="$(uname -n)"; then
        hst="host"
    fi

    echo -n "$hst"

    return 0
}

# shellcheck disable=SC2329
function check_is_number_port() {
    local port="$1"

    if ! port="$(check_is_number "$port" "$CONST_ARG_PASSED")"; then
        echo_error "Port is not number"
        return 1
    fi

    if [ "$port" -gt "0" ] && [ "$port" -le "65535" ]; then
        echo -n "$port"
        return 0
    fi

    echo_error "Port '$port' should be >= 1 and <= 65535"
    return 1
}

# shellcheck disable=SC2329
function check_is_ipv4() {
    local val="$1"
    local regexp='^(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$'

    if [[ "$val" =~ $regexp ]]; then
        echo -n "$val"
        return 0
    fi 

    echo_error "Incorrect IPv4 '$val'"
    return 1
}

# shellcheck disable=SC2329
function check_is_mac_address() {
    local val="$1"

    if [[ "$val" =~ ^([0-9A-Fa-f]{2}[:-]){5}([0-9A-Fa-f]{2})$ ]]; then
        echo -n "$(str_lower "$val")"
        return 0
    fi

    if [[ "$val" =~ ^([0-9A-Fa-f]{12})$ ]]; then
        local -a parts=()
        
        for (( i=0; i<${#val}; i+=2 )); do 
            parts+=("${val:i:2}"); 
        done
        
        # shellcheck disable=SC2155
        local res="$(join_args_with_separator ":" "${parts[@]}")"

        echo -n "$(str_lower "$res")"
        
        return 0
    fi

    echo_error "Invalid MAC address $val"
    return 1
}

# shellcheck disable=SC2329
function get_net_interfaces_from_kernel() {
    local dest_arr_name="$1"

    if ! is_array_var "$dest_arr_name"; then
        echo_error "Destination interfaces array name '$dest_arr_name' is not array"
        return 1
    fi

    local net_dev_out=""
    if ! net_dev_out="$(cat /proc/net/dev)"; then
        echo_error "Cannot get interfaces from kernel"
        return 1
    fi

    local only_interfaces_out=""
    if ! only_interfaces_out="$(echo "$net_dev_out" | grep -oP " *[a-zA-Z0-9]+:")"; then
        echo_error "Cannot grep interfaces names"
        return 1
    fi

    function __trim_kernel_interfaces() {
        local iface_name="$1"
        # shellcheck disable=SC2155
        local trimmed="$(trim_spaces "$iface_name")"
        echo -n "$(trim_by_string_right ":" "1" "$trimmed")"
        return 0
    }

    local -a __get_ifaces_split=()
    if ! split_by_new_line "__get_ifaces_split" "$only_interfaces_out" "__trim_kernel_interfaces"; then
        echo_error "Cannot split interfaces out by new line"
        return 1
    fi

    local -n __get_interfaces_dest="$dest_arr_name"

    local indx="0"
    for iface in "${__get_ifaces_split[@]}"; do
        if str_empty "$iface"; then
            continue
        fi

        __get_interfaces_dest["$indx"]="$iface"
        ((indx++)) || true
    done

    return 0
}

# End lib-bash/src/include/03_base_system_06_net.sh

# Start lib-bash/src/include/03_base_system_07_kernel.sh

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

# End lib-bash/src/include/03_base_system_07_kernel.sh

# Start lib-bash/src/include/04_base_phases.sh

# shellcheck disable=SC2034
declare -A PHASES_WITH_INDEX=()
# shellcheck disable=SC2034
declare -a COMMANDS_LIST=()

# shellcheck disable=SC2034
CONST_PHASES_REORDER_FUN_NAME="global_reorder_phase"

# shellcheck disable=SC2329
function phase_get_disable_env() {
    local phase="$1"

    local env_name=""

    local env_fun="phase_${phase}_disable_env"
    if is_function_declared "$env_fun"; then
        env_name="$("$env_fun")"
    else
        return 1
    fi

    echo -n "$env_name"

    return 0
}

# shellcheck disable=SC2329
function phase_run_func() {
    local phase="$1"

    local phase_func="phase_${phase}_run"

    if ! is_function_declared "$phase_func"; then
        echo_error "Internal error: '$phase_func' func not declared for phase '$phase'!"
        return 1
    fi

    echo -n "$phase_func"
    return 0
}

# shellcheck disable=SC2329
function phase_change_order() {
    local phase="$1"
    local cur_order="$2"

    local reorder_func="$CONST_PHASES_REORDER_FUN_NAME"

    if ! is_function_declared "$reorder_func" &> /dev/null; then
        echo -n "$cur_order"
        return 0
    fi

    local new_order=""
    if ! new_order="$("$reorder_func" "$phase" "$cur_order")"; then
        echo_error "Cannot call '$reorder_func' to get order for phase '$phase'"
        return 1
    fi

    if [ -z "$new_order" ]; then
        echo_error "'$reorder_func' returned empty order for phase '$phase'"
        return 1
    fi

    echo -n "$new_order"
    return 0
}

# shellcheck disable=SC2329
function phase_print_disable_help() {
    local phase="$1"

    # shellcheck disable=SC2155
    local env_name=""
    if ! env_name="$(phase_get_disable_env "$phase")"; then
        return 1
    fi

    if [ -n "$env_name" ]; then
        echo "Can be disabled with set env ${env_name}=true"
        return 0
    fi

    echo "This phase is required and not be disabled!"
}

# shellcheck disable=SC2329
function phase_is_not_disabled() {
    local phase="$1"

     # shellcheck disable=SC2155
    local env_name="$(phase_get_disable_env "$phase")"

    if [ -z "$env_name" ]; then
        return 0
    fi

    if [ -v "$env_name" ]; then
        if [[ "${!env_name:-}" == "$CONST_FLAG_SET" ]]; then
            return 1
        fi
    fi

    return 0
}

# shellcheck disable=SC2329
function run_passed_command() {
    local cmd_name="${1-}"
    
    local found=""
    for cmd in "${COMMANDS_LIST[@]}"; do
        if [[ "$cmd_name" == "$cmd" ]]; then
            found="true"
            break
        fi
    done

    if [[ "$found" != "true" ]]; then
        echo_error "Command '$cmd_name' not found!"
        return 1
    fi

    local run_func="cmd_${cmd_name}_run"

    if ! declare -F "$run_func" > /dev/null; then
        echo_error "Run function $run_func for command $cmd_name not found!"
        return 1
    fi

    shift

    if ! "$run_func" "$@"; then
        echo_error "Command $cmd_name failed" 
        return 1
    fi

    return 0
}

# End lib-bash/src/include/04_base_phases.sh

# Start lib-bash/src/include/05_base_args.sh

# shellcheck disable=SC2034
CONST_FLAG_SET="true"
# shellcheck disable=SC2034
CONST_IS_FLAG="__is_flag__"
# shellcheck disable=SC2034
CONST_NOT_FLAG="__not_is_flag__"

# shellcheck disable=SC2034
CONST_NO_VALIDATE="__no_validate"

# shellcheck disable=SC2034
CONST_ARG_NOT_PASSED="__not_passed_arg__"
# shellcheck disable=SC2034
CONST_ARG_PASSED="__arg_passed__"

# shellcheck disable=SC2329
function __no_validate() {
    local val="$1"
    echo -n "$val"
    return 0
}

# shellcheck disable=SC2329
function is_argument_val() {
    local val="$1"

    if [ -z "$val" ]; then
        return 1
    fi

    if [[ "$val" == -* ]]; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function extract_argument() {
    local arg_name="$1"
    local env_name="$2"
    local is_flag="$3"
    local validator="$4"

    shift
    shift
    shift
    shift

    local val=""

    local arg_passed="$CONST_ARG_NOT_PASSED"

    local extract_and_break=""
    for arg in "$@"; do
        if [[ "$extract_and_break" == "true" ]]; then
            val="$arg"
            break
        fi

        if [[ "$arg" == "$arg_name" ]]; then
            arg_passed="$CONST_ARG_PASSED"
            if [[ "$is_flag" == "$CONST_IS_FLAG" ]]; then
                val="$CONST_FLAG_SET"
            else
                extract_and_break="true"
            fi
        fi
    done

    local validation_env_msg=""
    if [ -n "$env_name" ]; then
        validation_env_msg=" or env '$env_name'"
        if [ -v "$env_name" ]; then
            val="${!env_name:-}"
            arg_passed="$CONST_ARG_PASSED"
        fi
    fi

    if [[ "$is_flag" == "$CONST_IS_FLAG" ]]; then
        echo -n "$val"
        return 0
    fi

    if [[ "$validator" == "" || "$validator" == "$CONST_NO_VALIDATE" ]]; then
        echo -n "$val"
        return 0
    fi

    if ! is_function_declared "$validator"; then
        echo_error "Internal error: '$validator' func not declared!"
        return 1
    fi

    local prepared
    if ! prepared="$($validator "$val" "$arg_passed")"; then
        echo_error "Validation failed from validator '$validator' for argument '$arg_name'${validation_env_msg}"
        return 1
    fi

    echo -n "$prepared"
    return 0
}

# shellcheck disable=SC2329
function filter_arguments() { 
    local args_to_filter_arr_name="$1"
    local dest_filtered_arr_name="$2"

    if ! is_array_var "$args_to_filter_arr_name"; then
        echo_error "Args to filter array var name '$args_to_filter_arr_name' is not array"
        return 1
    fi

    if ! is_array_var "$dest_filtered_arr_name"; then
        echo_error "Destination array var name '$dest_filtered_arr_name' is not array"
        return 1
    fi

    shift
    shift

    local -n __dest_filtered="$dest_filtered_arr_name"

    local indx="-1"

    while num_great_than "$#" "0"; do
        local cur_arg="$1"
        if is_array_has_val "$args_to_filter_arr_name" "$cur_arg"; then
            shift
            if ! num_eq "$#" "0"; then
                local cur_val="$1"
                if ! is_argument_val "$cur_val"; then
                    shift
                fi
            fi

            continue
        fi

        ((indx++)) || true
        __dest_filtered["$indx"]="$cur_arg"
        shift
    done

    return 0
}

# shellcheck disable=SC2329
function extract_value_argument() { 
    local arg_name="$1"
    local env_name="$2"
    local validator="$3"

    shift
    shift
    shift

    local val=""
    if ! val="$(extract_argument "$arg_name" "$env_name" "$CONST_NOT_FLAG" "$validator" "$@")"; then
        echo -n ""
        return 1
    fi

    echo -n "$val"
    return 0
}

# shellcheck disable=SC2329
function extract_value_argument_no_validate() { 
    local arg_name="$1"
    local env_name="$2"

    shift
    shift

    local val=""
    if ! val="$(extract_argument "$arg_name" "$env_name" "$CONST_NOT_FLAG" "$CONST_NO_VALIDATE" "$@")"; then
        echo -n ""
        return 1
    fi

    echo -n "$val"
    return 0
}

# shellcheck disable=SC2329
function arg_flag_is_set() {
    local arg_name="$1"
    local env_name="${2}"

    shift
    shift

    # shellcheck disable=SC2155
    local res="$(extract_argument "$arg_name" "$env_name" "$CONST_IS_FLAG" "$CONST_NO_VALIDATE" "$@")"
    if [[ "$res" == "$CONST_FLAG_SET" ]]; then
        return 0
    fi

    return 1
}

# End lib-bash/src/include/05_base_args.sh

# Start lib-bash/src/include/06_base_validate_01_base.sh

CONST_VALIDATE_SHOULD_OPTIONAL="__optional__"
# shellcheck disable=SC2034
CONST_VALIDATE_SHOULD_PASSED="__should_passed__"

# shellcheck disable=SC2329
function call_validate_fun() {
    local is_optional="$1"
    local validate_fun="$2"
    local val="$3"
    local passed="$4"

    if ! is_function_declared "$validate_fun"; then
        echo_error "Validation function '$validate_fun' is not declared"
        return 1
    fi

    if [[ "$is_optional" == "$CONST_VALIDATE_SHOULD_OPTIONAL" ]]; then
        if [[ "$passed" == "$CONST_ARG_NOT_PASSED" || "$val" == "" ]]; then
            echo -n ""
            return 0
        fi
    fi

    if [[ "$passed" == "$CONST_ARG_NOT_PASSED" ]]; then
        echo_error "Arg not passed"
        return 1
    fi

    if [ -z "$val" ]; then
        echo_error "Empty arg val"
        return 1 
    fi

    if ! val="$("$validate_fun" "$val")"; then
        return 1
    fi

    echo -n "$val"
    return 0
}

# End lib-bash/src/include/06_base_validate_01_base.sh

# Start lib-bash/src/include/06_base_validate_02_str.sh

# shellcheck disable=SC2329
function validate_arg_not_empty() {
    local val="$1"
    local passed="$2"

    function __dummy_validate() {
        echo -n "$1"
    }

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "__dummy_validate" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_number() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "check_is_number" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_number_optional() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_OPTIONAL" "check_is_number" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_number_positive() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "is_number_positive" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_number_positive_or_zero() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "is_number_positive_or_zero" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_password() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "check_valid_password" "$val" "$passed"
    return $?
}

# End lib-bash/src/include/06_base_validate_02_str.sh

# Start lib-bash/src/include/06_base_validate_03_bash.sh

# shellcheck disable=SC2329
function validate_arg_func_declared() {
    local val="$1"
    local passed="$2"

    if ! call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "is_function_declared" "$val" "$passed"; then
        return 1
    fi
    echo -n "$val"
    return 0
}

# shellcheck disable=SC2329
function validate_arg_func_declared_optional() {
    local val="$1"
    local passed="$2"

    if ! call_validate_fun "$CONST_VALIDATE_SHOULD_OPTIONAL" "is_function_declared" "$val" "$passed"; then
        return 1
    fi
    
    echo -n "$val"
    return 0
}

# End lib-bash/src/include/06_base_validate_03_bash.sh

# Start lib-bash/src/include/06_base_validate_04_fs.sh

# shellcheck disable=SC2329
function validate_arg_not_empty_file() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "check_file_is_not_empty" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_not_empty_file_optional() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_OPTIONAL" "check_file_is_not_empty" "$val" "$passed"
    return $?
}

# End lib-bash/src/include/06_base_validate_04_fs.sh

# Start lib-bash/src/include/06_base_validate_05_net.sh

# shellcheck disable=SC2329
function validate_arg_port() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "check_is_number_port" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_port_optional() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_OPTIONAL" "check_is_number_port" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_ipv4() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "check_is_ipv4" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_ipv4_optional() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_OPTIONAL" "check_is_ipv4" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_mac_address() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "check_is_mac_address" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_arg_mac_address_optional() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_OPTIONAL" "check_is_mac_address" "$val" "$passed"
    return $?
}

# End lib-bash/src/include/06_base_validate_05_net.sh

# Start lib-bash/src/include/06_base_validate_06_user.sh

# shellcheck disable=SC2329
function validate_username() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED" "check_is_username_valid" "$val" "$passed"
    return $?
}

# shellcheck disable=SC2329
function validate_username_optional() {
    local val="$1"
    local passed="$2"

    call_validate_fun "$CONST_VALIDATE_SHOULD_OPTIONAL" "check_is_username_valid" "$val" "$passed"
    return $?
}

# End lib-bash/src/include/06_base_validate_06_user.sh

# Start lib-bash/src/include/07_base_global_args_01_help.sh

declare -a CONST_HELP_AGS=("-h" "--help")

# shellcheck disable=SC2329
function is_help_flag_set() {
    for ha in "${CONST_HELP_AGS[@]}"; do 
        if arg_flag_is_set "$ha" "" "$@"; then
            return 0
        fi
    done

    return 1
}

# shellcheck disable=SC2329
function echo_help_args_help() {
    local args_list=""

    for hah in "${CONST_HELP_AGS[@]}"; do
        if [ -z "$args_list" ]; then
            args_list="$hah"
            continue
        fi

        args_list="${args_list}|${hah}"
    done 

    echo -n "
    ${args_list}
      Show this help message.
      If passed phase or command will output help only for it."
}

# End lib-bash/src/include/07_base_global_args_01_help.sh

# Start lib-bash/src/include/07_base_global_args_02_config.sh

# shellcheck disable=SC2034
CONST_CONFIG_FILE_ARG="--config"
# shellcheck disable=SC2034
CONST_CONFIG_FILE_ENV="CONFIG_PATH"

# shellcheck disable=SC2034
CONST_SKIP_REMOVE_CONFIG_FILE_ARG="--skip-remove-config-on-phase"
# shellcheck disable=SC2034
CONST_SKIP_REMOVE_CONFIG_FILE_ENV="SKIP_REMOVE_CONFIG_ON_PHASE"

# shellcheck disable=SC2034
export PROTECTED_PASSED_CONFIG_FILE=""

# shellcheck disable=SC2329
function parse_and_apply_config_file() {
    if is_help_flag_set "$@"; then
        return 0
    fi

    local config=""

    if ! config="$(extract_value_argument "$CONST_CONFIG_FILE_ARG" "$CONST_CONFIG_FILE_ENV" "validate_arg_not_empty_file_optional" "$@")"; then
        echo_error "Passed config is incorrect: $config"
        return 1
    fi

    if [ -z "$config" ]; then
        return 0
    fi

    echo_info "Load config $config"
    
    local -A system_envs_before=()
    if ! get_envs_dict "system_envs_before"; then
        echo_warn "Cannot get current envs before source config '$config'"
    fi
    
    if ! load_envs_file "$config"; then
        echo_error "Cannot load config file '$config'"
        return 1
    fi

    local -A system_envs_after=()
    if ! get_envs_dict "system_envs_after"; then
        echo_warn "Cannot get current envs after source config '$config'"
    fi

    for env_name in "${!system_envs_after[@]}"; do
        local after_val="${system_envs_after[$env_name]}"
        if ! is_dict_has_key "system_envs_before" "$env_name"; then
            continue
        fi

        local before_val="${system_envs_before[$env_name]}"

        if [[ "$before_val" == "$after_val" ]]; then
            continue
        fi

        echo_warn "Config env '$env_name' found in system env passed before load config and changed. Restore to before load config val"
        export "$env_name"="$before_val"
    done

    PROTECTED_PASSED_CONFIG_FILE="$config"
}

# shellcheck disable=SC2329
function is_disable_remove_config_file() {
    if arg_flag_is_set "$CONST_SKIP_REMOVE_CONFIG_FILE_ARG" "$CONST_SKIP_REMOVE_CONFIG_FILE_ENV" "$@"; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function check_config_file_set_and_get() {
    if [ -z "${PROTECTED_PASSED_CONFIG_FILE:-}" ]; then
        return 1
    fi

    echo -n "$PROTECTED_PASSED_CONFIG_FILE"
    return 0
}

# shellcheck disable=SC2329
function config_file_help() {
    echo -e "
    ${CONST_COLOR_GREEN}Config file options:${CONST_COLOR_NO}
    ${CONST_CONFIG_FILE_ARG} PATH
      Path to config with envs to settings.
      Should be .env format
      Env $CONST_CONFIG_FILE_ENV for set.
    ${CONST_SKIP_REMOVE_CONFIG_FILE_ARG}
      Disable 'remove_passed_config' phase
      if run only one phase
      Env ${CONST_SKIP_REMOVE_CONFIG_FILE_ENV}=true for set."
}

# End lib-bash/src/include/07_base_global_args_02_config.sh

# Start lib-bash/src/include/07_base_global_args_04_not_ask.sh

# shellcheck disable=SC2034
CONST_NOT_ASK_ARG="--not-ask"
# shellcheck disable=SC2034
CONST_NOT_ASK_ENV="NOT_ASK"

# shellcheck disable=SC2329
function parse_not_ask() {
    if arg_flag_is_set "$CONST_NOT_ASK_ARG" "$CONST_NOT_ASK_ENV" "$@"; then
        echo -n "$CONST_NOT_ASK_VAL"
        return 0
    fi

    echo "$CONST_ASK_VAL"
    return 0
}

# shellcheck disable=SC2329
function not_ask_help() {
    echo -e "
    ${CONST_COLOR_GREEN}Ask user options:${CONST_COLOR_NO}
    ${CONST_NOT_ASK_ARG}
      If passed will not ask user about actions.
      Env ${CONST_NOT_ASK_ENV}=true for set."
}

# End lib-bash/src/include/07_base_global_args_04_not_ask.sh

# Start lib-bash/src/include/07_base_global_args_05_log.sh

# shellcheck disable=SC2034
CONST_LOG_ARG_ENABLE_DEBUG="--log-enable-debug"
# shellcheck disable=SC2034
CONST_LOG_ENV_ENABLE_DEBUG="LOG_ENABLE_DEBUG"
# shellcheck disable=SC2034
CONST_LOG_ARG_FILE="--log-file"
# shellcheck disable=SC2034
CONST_LOG_ENV_FILE="LOG_SCRIPT_FILE"
# shellcheck disable=SC2034
CONST_LOG_ARG_UNIX_SECONDS="--log-add-unix-seconds-to-file-path"
# shellcheck disable=SC2034
CONST_LOG_ENV_UNIX_SECONDS="LOG_UNIX_SECONDS_TO_PATH"

# shellcheck disable=SC2329
function parse_and_apply_log_settings() {
    if arg_flag_is_set "$CONST_LOG_ARG_ENABLE_DEBUG" "$CONST_LOG_ENV_ENABLE_DEBUG" "$@"; then
        __enable_debug_log "true"
    fi

    local log_file=""
    if ! log_file="$(extract_value_argument_no_validate "$CONST_LOG_ARG_FILE" "$CONST_LOG_ENV_FILE" "$@")"; then
        echo_error "Cannot extract log file argument"
        return 1
    fi

    if [ -n "$log_file" ]; then
        if arg_flag_is_set "$CONST_LOG_ARG_UNIX_SECONDS" "$CONST_LOG_ENV_UNIX_SECONDS" "$@"; then
            local log_file_suf=""
            if ! log_file_suf="$(date +%s)"; then
                echo_error "Cannot get suffix for log file"
                return 1
            fi
            log_file="${log_file}.${log_file_suf}"
        fi

        if ! __set_log_file "$log_file"; then
            echo_error "Cannot set log file '$log_file'"
            return 1
        fi
    fi

    return 0
}

# shellcheck disable=SC2329
function log_settings_help() {
    echo -e "
    ${CONST_COLOR_GREEN}Log options:${CONST_COLOR_NO}
    $CONST_LOG_ARG_ENABLE_DEBUG
      If passed will output debug log information to terminal.
      Env ${CONST_LOG_ENV_ENABLE_DEBUG}=true for set.

    $CONST_LOG_ARG_FILE PATH
      If set, all log include debug will write to file in format:
      [\$date] || [\$level]: \$msg
      Env $CONST_LOG_ENV_FILE

    $CONST_LOG_ARG_UNIX_SECONDS
      If set and pass log file path, will add unix time seconds
      as suffix of file path like (log file is /tmp/init-log.log):
        /tmp/init-log.log.1790520136
      Env ${CONST_LOG_ENV_UNIX_SECONDS}=true for set."
 }

# End lib-bash/src/include/07_base_global_args_05_log.sh

# Start lib-bash/src/include/07_base_global_args_06_screen.sh

# shellcheck disable=SC2034
CONST_SCREEN_ARG_ENABLE="--screen-enable-run-via-screen"
# shellcheck disable=SC2034
CONST_SCREEN_ENV_ENABLE="SCREEN_ENABLE_RUN_VIA_SCREEN"

# shellcheck disable=SC2034
CONST_SCREEN_ARG_RECORD_DIR="--screen-records-dir"
# shellcheck disable=SC2034
CONST_SCREEN_ENV_RECORD_DIR="SCREEN_RECORDS_DIR"

# shellcheck disable=SC2034
CONST_SCREEN_ARG_SESS_NAME="--screen-session-name-prefix"
# shellcheck disable=SC2034
CONST_SCREEN_ENV_SESS_NAME="SCREEN_SESSION_NAME_PREFIX"

# shellcheck disable=SC2329
function __screen_sess_prefix_default() {
    local screen_sess_name="$1"
    local passed="${2:-}"

    if [[ "$screen_sess_name" == "" || "$passed" == "$CONST_ARG_NOT_PASSED" ]]; then
        screen_sess_name="$CONST_SCREEN_DEFAULT_SESS_NAME"
    fi

    echo -n "$screen_sess_name"
    return 0
}

# shellcheck disable=SC2329
function __screen_root_dir_default() {
    local screen_records_dir="$1"
    local sess_name="${2}"

    if [ -z "$screen_records_dir" ]; then
        if [ -n "${HOME:-}" ]; then
            screen_records_dir="${HOME}/${sess_name}"
        else
            screen_records_dir="/root"
        fi
    fi

    echo -n "$screen_records_dir"
    return 0
}

# shellcheck disable=SC2329
function parse_screen_args() {
    local enable_screen_dest_name="$1"
    local screen_records_dir_dest_name="$2"
    local screen_sess_name_dest_name="$3"

    if [ -z "$enable_screen_dest_name" ]; then
        echo_error "enable screen dest name variable is empty"
        return 1
    fi

    if [ -z "$screen_records_dir_dest_name" ]; then
        echo_error "screen records dest name variable is empty"
        return 1
    fi

    if [ -z "$screen_sess_name_dest_name" ]; then
        echo_error "screen session name variable name is empty"
        return 1
    fi

    local -n enable_screen_ref="$enable_screen_dest_name"
    local -n screen_records_dir_ref="$screen_records_dir_dest_name"
    local -n screen_sess_name_ref="$screen_sess_name_dest_name"

    enable_screen_ref="$CONST_SCREEN_NOT_RUN_IN_SCREEN"
    screen_records_dir_ref=""
    screen_sess_name_ref=""

    shift
    shift
    shift

    if arg_flag_is_set "$CONST_SCREEN_ARG_ENABLE" "$CONST_SCREEN_ENV_ENABLE" "$@"; then
        # shellcheck disable=SC2034
        if ! screen_sess_name_ref="$(extract_value_argument "$CONST_SCREEN_ARG_SESS_NAME" "$CONST_SCREEN_ENV_SESS_NAME" "__screen_sess_prefix_default" "$@")"; then
            echo_error "Cannot extract screen session name  argument"
            return 1
        fi

        if ! screen_records_dir_ref="$(extract_value_argument_no_validate "$CONST_SCREEN_ARG_RECORD_DIR" "$CONST_SCREEN_ENV_RECORD_DIR" "$@")"; then
            echo_error "Cannot extract screen records log dir argument"
            return 1
        fi

        # shellcheck disable=SC2034
        if ! screen_records_dir_ref="$(__screen_root_dir_default "$screen_records_dir_ref" "$screen_sess_name_ref")"; then
            echo_error "Cannot apply screen records log dir argument"
            return 1
        fi
        # shellcheck disable=SC2034
        enable_screen_ref="$CONST_SCREEN_SHOULD_REPLACED"
    fi
    
    return 0
}

# shellcheck disable=SC2329
function screen_args_help() {
    echo -e "
    ${CONST_COLOR_GREEN}Run via GNU screen options:${CONST_COLOR_NO}
    $CONST_SCREEN_ARG_ENABLE
      By default, script run without GNU screen.
      If passed, enable run via screen.
      Env ${CONST_SCREEN_ENV_ENABLE}=true for set.
    $CONST_SCREEN_ARG_RECORD_DIR 'DIR_PATH'
      Dir for save output screen.
      If dir not exists, it will create.
      By default, \${HOME} is set, will be \${HOME}/\${session_name_prefix}, else /root
      Env $CONST_SCREEN_ENV_RECORD_DIR for set.
    $CONST_SCREEN_ARG_SESS_NAME 'NAME'
      Screen session name prefix.
      By default, $CONST_SCREEN_DEFAULT_SESS_NAME
      Env $CONST_SCREEN_ENV_SESS_NAME for set."
}

# End lib-bash/src/include/07_base_global_args_06_screen.sh

# Start lib-bash/src/include/07_base_global_args_07_tmp_dir.sh

# shellcheck disable=SC2034
CONST_TMPDIR_ARG="--tmp-dir"
# shellcheck disable=SC2034
CONST_TMPDIR_ENV="SYNC_FS_TMP_DIR"

# shellcheck disable=SC2329
function parse_and_apply_temp_dir_global_args() {
    if is_help_flag_set "$@"; then
        return 0
    fi

    local tmpdir=""

    if ! tmpdir="$(extract_value_argument_no_validate "$CONST_TMPDIR_ARG" "$CONST_TMPDIR_ENV" "$@")"; then
        echo_error "Passed tmp dir is incorrect"
        return 1
    fi

    if str_empty "$tmpdir"; then
        tmpdir="$CONST_FS_SYNC_TMP_DIR_DEFAULT"
    fi

    if ! sync_fs_set_tmp_dir "$tmpdir"; then
        echo_error "Cannot create temp dir '$tmpdir'"
        return 1
    fi

    echo_info "Tmp dir is $tmpdir"
    return 0    
}

# shellcheck disable=SC2329
function tmp_dir_help() {
    echo -e "
    ${CONST_COLOR_GREEN}Temp files options:${CONST_COLOR_NO}
    ${CONST_TMPDIR_ARG} PATH
      Path to save temp files and directories.
      If not exists, will create.
      Optional. Default $CONST_FS_SYNC_TMP_DIR_DEFAULT
      Env $CONST_TMPDIR_ENV for set."
}

# End lib-bash/src/include/07_base_global_args_07_tmp_dir.sh

# Start lib-bash/src/include/08_base_expect.sh

# shellcheck disable=SC2034
CONST_EXPECT_ACTIONS_DELIMITER="||||"
# shellcheck disable=SC2034
CONST_EXPECT_ACTION_INPUT="action_input"
# shellcheck disable=SC2034
CONST_EXPECT_ACTION_INPUT_EXIT="action_input_exit"
# shellcheck disable=SC2034
CONST_EXPECT_ACTION_GET_EXIT="action_get_exit"
# shellcheck disable=SC2034
CONST_EXPECT_GREP_SHOULD_EXIT="_VrAUEE4vkhOP__should_exit_grep_RSUe5masA2o3_"

## expect command string
# ACTION||||Expected string||||Input for send [ ||||Sleep after input||||Timeout in seconds for get expected string ]
## for action action_get_exit
# action_get_exit||||Expected string [ ||||Sleep before exit||||Timeout in seconds for get expected string ]

# shellcheck disable=SC2034
CONST_EXPECT_PROCESS_KILLED_RET_CODE="143"

# shellcheck disable=SC2034
CONST_EXPECT_READ_ERROR_RET_CODE="1"
# shellcheck disable=SC2034
CONST_EXPECT_READ_TIMEOUT_RET_CODE="2"
# shellcheck disable=SC2034
CONST_EXPECT_READ_WAIT_TIMEOUT_RET_CODE="3"
# shellcheck disable=SC2034
CONST_EXPECT_HAS_UNEXPECTED_STRINGS_RET_CODE="4"
# shellcheck disable=SC2034
CONST_EXPECT_HAS_UNEXPECTED_EXIT_RET_CODE="5"

# shellcheck disable=SC2329
function __kill_coprocess() {
    local should_exit_pid="$1"
    local echo_err_fun="$2"

    local kill_out=""

    if ! kill_out="$(kill -TERM "${should_exit_pid}" 2>&1)"; then
        "$echo_err_fun" "Cannot send kill -TERM '$should_exit_pid': $kill_out"
    fi
}

# shellcheck disable=SC2329
function __expect_validate_sleep() {
    local val="$1"

    if str_empty "$val"; then
        echo -n ""
        return 0
    fi

    if ! is_number_positive_or_zero "$val" > /dev/null; then
        return 1
    fi

    if num_eq "$val" "0"; then
        val=""
    fi

    echo -n "$val"

    return 0
}

# shellcheck disable=SC2329
function __input_to_coprocess() {
    local fd="$1"
    local next_input="$2"
    local next_sleep="${3:-}"
    local should_exit_pid="${4:-}"

    if ! str_empty "$next_input"; then
        echo_debug "Echo '$next_input' to fd '$fd'"
        echo "$next_input" >&"$fd"
    fi

    if ! str_empty "$next_sleep"; then
        echo_debug "Got sleep after input '$next_sleep'. Do sleep"
        sleep "$next_sleep"
    fi

    if ! str_empty "$should_exit_pid" ; then
        echo_debug "Got exit coprocess pid '$should_exit_pid'. Kill child process"
        __kill_coprocess "$should_exit_pid" "echo_debug"
    fi

    echo ""

    return 0
}

# shellcheck disable=SC2329
function run_cmd_with_expect_script() {
    local cmd="$1"
    local expect_script_arr_name="$2"

    if str_empty "$cmd"; then
        echo_error "Cmd for expect run not passed"
        return 255
    fi

    if is_array_empty "$expect_script_arr_name"; then
        echo_error "Expects command array '$expect_script_arr_name' not array or is empty for cmd '$cmd'"
        return 255
    fi

    shift
    shift

    local -n __expects="$expect_script_arr_name"

    local -a grep_for_input=()
    local -a input_for_grep=()
    local -a sleep_for_grep=()
    local -a sleep_wait_for_grep=()

    local -a grep_for_exit=()
    local -a input_for_exit=()
    local -a sleep_for_exit=()
    local -a sleep_wait_for_exit=()

    local -a __expect_parse_err=()

    local indx="-1"
    for cmd_str in "${__expects[@]}"; do
        ((indx++))

        local -a __split_expect_cmd=()
        if ! split_by "$CONST_EXPECT_ACTIONS_DELIMITER" "__split_expect_cmd" "$cmd_str"; then
            __expect_parse_err+=("Cannot split expected string $indx for cmd '$cmd'")
            continue
        fi

        if is_array_has_len "__split_expect_cmd" "1"; then
            __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': should len > 1")
            continue
        fi

        local expect_cmd="${__split_expect_cmd[0]}"
        local cmd_out="${__split_expect_cmd[1]}"

        case "$expect_cmd" in
            "$CONST_EXPECT_ACTION_INPUT")
                local len_exp="${#__split_expect_cmd[@]}"
                local input_for_ex=""
                local sleep_for_ex=""
                local sleep_for_wait=""
                case "$len_exp" in
                    3)
                        input_for_ex="${__split_expect_cmd[2]}"
                    ;;

                    4)
                        input_for_ex="${__split_expect_cmd[2]}"
                        sleep_for_ex="${__split_expect_cmd[3]}"
                    ;;

                    5)
                        input_for_ex="${__split_expect_cmd[2]}"
                        sleep_for_ex="${__split_expect_cmd[3]}"
                        sleep_for_wait="${__split_expect_cmd[4]}"
                    ;;

                esac

                local should_continue=""

                if ! sleep_for_ex="$(__expect_validate_sleep "$sleep_for_ex")"; then
                     should_continue="true"
                    __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': incorrect sleep '$sleep_for_ex'")
                fi

                if ! sleep_for_wait="$(__expect_validate_sleep "$sleep_for_wait")"; then
                     should_continue="true"
                    __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': incorrect sleep for wait '$sleep_for_wait'")
                fi

                if str_eq "$should_continue" "true"; then
                    continue
                fi

                grep_for_input+=("$cmd_out")
                input_for_grep+=("$input_for_ex")
                sleep_for_grep+=("$sleep_for_ex")
                sleep_wait_for_grep+=("$sleep_for_wait")
            ;;

            "$CONST_EXPECT_ACTION_INPUT_EXIT")
                local len_exp="${#__split_expect_cmd[@]}"
                local input_for_ex=""
                local sleep_for_ex=""
                local sleep_for_wait=""
                case "$len_exp" in
                    3)
                        input_for_ex="${__split_expect_cmd[2]}"
                    ;;
                    4)
                        input_for_ex="${__split_expect_cmd[2]}"
                        sleep_for_ex="${__split_expect_cmd[3]}"
                    ;;

                    5)
                        input_for_ex="${__split_expect_cmd[2]}"
                        sleep_for_ex="${__split_expect_cmd[3]}"
                        sleep_for_wait="${__split_expect_cmd[4]}"
                    ;;

                esac

                local should_continue=""

                if ! sleep_for_ex="$(__expect_validate_sleep "$sleep_for_ex")"; then
                     should_continue="true"
                    __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': incorrect sleep '$sleep_for_ex'")
                fi

                if ! sleep_for_wait="$(__expect_validate_sleep "$sleep_for_wait")"; then
                     should_continue="true"
                    __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': incorrect sleep for wait '$sleep_for_wait'")
                fi

                if str_empty "$input_for_ex"; then
                    should_continue="true"
                    __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': empty input")
                fi

                if str_eq "$should_continue" "true"; then
                    continue
                fi

                grep_for_exit+=("$cmd_out")
                input_for_exit+=("$input_for_ex")
                sleep_for_exit+=("$sleep_for_ex")
                sleep_wait_for_exit+=("$sleep_for_wait")
            ;;

            "$CONST_EXPECT_ACTION_GET_EXIT")
                local len_exp="${#__split_expect_cmd[@]}"
                local sleep_for_ex=""
                local sleep_for_wait=""
                case "$len_exp" in
                    3)
                        sleep_for_ex="${__split_expect_cmd[2]}"
                    ;;
                    4)
                        sleep_for_wait="${__split_expect_cmd[3]}"
                    ;;

                esac

                local should_continue="false"

                if ! sleep_for_ex="$(__expect_validate_sleep "$sleep_for_ex")"; then
                     should_continue="true"
                    __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': incorrect sleep '$sleep_for_ex'")
                fi

                if ! sleep_for_wait="$(__expect_validate_sleep "$sleep_for_wait")"; then
                     should_continue="true"
                    __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': incorrect sleep for wait '$sleep_for_wait'")
                fi

                if str_eq "$should_continue" "true"; then
                    continue
                fi

                grep_for_exit+=("$cmd_out")
                input_for_exit+=("$CONST_EXPECT_GREP_SHOULD_EXIT")
                sleep_for_exit+=("$sleep_for_ex")
                sleep_wait_for_exit+=("$sleep_for_wait")
            ;;

            *)
                __expect_parse_err+=("Incorrect expected string $indx for cmd '$cmd': incorrect command '$expect_cmd")
                continue
            ;;
        esac

    done

    if ! is_array_empty "__expect_parse_err"; then
        echo_error "Cannot parse expected commands array:"
        for __err_msg in "${__expect_parse_err[@]}"; do 
            echo_error "  ${__err_msg}"
        done

        return 1
    fi

    local __indx_debug="-1"
    for eg in "${grep_for_input[@]}"; do
        ((__indx_debug++)) || true
        echo_debug "Expect for grep '$eg': sleep timeout '${sleep_for_grep[$__indx_debug]}'; wait timeout '${sleep_wait_for_grep[$__indx_debug]}'"
    done

    __indx_debug="-1"
    for ee in "${grep_for_exit[@]}"; do
        ((__indx_debug++)) || true
        echo_debug "Expect for exit '$ee': sleep timeout '${sleep_for_exit[$__indx_debug]}'; wait timeout '${sleep_wait_for_exit[$__indx_debug]}'"
    done

    local len_grep_for_input="${#grep_for_input[@]}"
    local len_grep_for_exit="${#grep_for_exit[@]}"

    local child_pid=""

    function __sleep_and_exit_coprocess(){
        sleep 2
        exit "$1"
    }

    coproc __EXPECT_COPROC {
        sleep 2; 
        "$cmd" "$@" && __sleep_and_exit_coprocess "$?"; 
    } 2>&1

    child_pid="${__EXPECT_COPROC_PID}"

    echo_debug "Got pid $child_pid for cmd '$cmd'"

    local __expect_char=""

    local cur_grep_for_input="0"
    local cur_grep_for_exit="0"

    local cur_str=""

    local read_fd="${__EXPECT_COPROC[0]}"
    local write_fd="${__EXPECT_COPROC[1]}"

    local start_wait=""
    local cur_wait=""

    local res_ret_code="0"

    while true; do
        local wait_timeout_for_set="0"

        if ! num_eq "$len_grep_for_input" "0" && ! num_great_eq "$cur_grep_for_input" "$len_grep_for_input"; then
             has_grep="true"

             local cur_wait_for_grep="${sleep_wait_for_grep[$cur_grep_for_input]}"
             if ! str_empty "$cur_wait_for_grep"; then
                wait_timeout_for_set="$cur_wait_for_grep"
             fi
        fi

        if ! num_eq "$len_grep_for_exit" "0" && ! num_great_eq "$cur_grep_for_exit" "$len_grep_for_exit"; then
            local got_break=""
            for ii in $(seq "$cur_grep_for_exit" "$((len_grep_for_exit - 1))"); do
                local cur_wait_for_grep="${sleep_wait_for_exit[$ii]}"
                if ! str_empty "$cur_wait_for_grep"; then
                    if num_great_than "$cur_wait_for_grep" "$wait_timeout_for_set"; then
                        wait_timeout_for_set="$cur_wait_for_grep"
                    fi
                fi
            done
        fi

        if num_eq "$wait_timeout_for_set" "0"; then
            start_wait=""
            cur_wait=""
        else
            if str_empty "$start_wait"; then
                start_wait="$(get_unix_timestamp)"
            fi

            cur_wait="$wait_timeout_for_set"
        fi

        local read_timeout="60"
        if ! str_empty "$cur_wait"; then
            read_timeout="$cur_wait"
            if ! str_empty "$start_wait" && is_timeout_exceeded "$cur_wait" "$start_wait"; then
                echo_error "Timeout ${cur_wait}'s for expect with index '$cur_grep_for_input' or exit exceeded. Kill process'"
                __kill_coprocess "$child_pid" "echo_warn"
                res_ret_code="$CONST_EXPECT_READ_WAIT_TIMEOUT_RET_CODE"
                break
            fi
        fi

        local ret_code_read="0"
        if read -t "$read_timeout" -N 1 -u "$read_fd" -r __expect_char 2>/dev/null; then
            true
        else
            ret_code_read="$?"
            if num_eq "$ret_code_read" "1"; then
                echo_debug "Got read error 1. Probable descriptor has closed or command exit"
                __kill_coprocess "$child_pid" "echo_debug"
                res_ret_code="$CONST_EXPECT_READ_ERROR_RET_CODE"
            else
                echo ""
                echo_warn "Has read error '$ret_code_read' or timeout. Terminate cmd '$cmd'"
                __kill_coprocess "$child_pid" "echo_warn"
                if ! str_empty "$cur_wait"; then
                    echo_warn "Timeout ${cur_wait}s for expect with index '$cur_grep_for_input' or exit exceeded"
                    res_ret_code="$CONST_EXPECT_READ_WAIT_TIMEOUT_RET_CODE"
                else
                    res_ret_code="$CONST_EXPECT_READ_WAIT_TIMEOUT_RET_CODE"
                fi 
            fi
            break
        fi

        local str_for_check="${cur_str}"
        if [[ "$__expect_char" != "$CONST_NEW_LINE" ]]; then
            cur_str="${cur_str}${__expect_char}"
            str_for_check="${cur_str}"
            printf "%s" "$__expect_char"
        else
            cur_str=""
            echo ""
        fi

        str_for_check="$(remove_color_commands_from_string "$str_for_check")"

        local has_grep=""
        if ! num_eq "$len_grep_for_input" "0" && ! num_great_eq "$cur_grep_for_input" "$len_grep_for_input"; then
             has_grep="true"

             if echo -n "$str_for_check" | grep -qP "${grep_for_input[$cur_grep_for_input]}"; then
                local next_input="${input_for_grep[$cur_grep_for_input]}"
                local next_sleep="${sleep_for_grep[$cur_grep_for_input]}"
                ((cur_grep_for_input++)) || true
                cur_str=""
                start_wait=""
                __input_to_coprocess "$write_fd" "$next_input" "$next_sleep"
                continue
             fi
        fi
        if ! num_eq "$len_grep_for_exit" "0" && ! num_great_eq "$cur_grep_for_exit" "$len_grep_for_exit"; then
            local got_break=""
            for ii in $(seq "$cur_grep_for_exit" "$((len_grep_for_exit - 1))"); do
                local next_input="${input_for_exit[$ii]}"
                local next_sleep="${sleep_for_exit[$ii]}"

                local cur_wait_for_grep="${sleep_wait_for_exit[$ii]}"

                if echo -n "$str_for_check" | grep -qP "${grep_for_exit[$ii]}"; then
                    if str_eq "$next_input" "$CONST_EXPECT_GREP_SHOULD_EXIT"; then
                        next_input=""
                    fi

                    ((cur_grep_for_exit++)) || true
                    cur_str=""
                    start_wait=""
                    __input_to_coprocess "$write_fd" "$next_input" "$next_sleep" "$child_pid"
                    got_break="true"
                    wait_timeout_for_set="0"
                    break
                fi
            done
            has_grep="true"
            if str_eq "$got_break" "true"; then
                res_ret_code="0"
                break
            fi
        fi
        if ! str_eq "$has_grep" "true"; then
            __kill_coprocess "$child_pid" "echo_warn"
            break
        fi
    done

    local ret_code="0"
    local killed="false"

    if wait "$child_pid"; then
        echo_debug "Command '$cmd' ran successfully"
    else
        ret_code="$?"
        if num_eq "$ret_code" "$CONST_EXPECT_PROCESS_KILLED_RET_CODE"; then
            echo_debug "Command '$cmd' killed"
            killed="true"
        fi
    fi

    if str_eq "$killed" "true"; then
        return "$res_ret_code"
    fi

    if ! num_eq "$cur_grep_for_input" "$len_grep_for_input"; then
        if ! num_eq "$ret_code" "0"; then
            echo_warn "Command '$cmd' return with error code '$ret_code' and has unexpected strings for input"
            return "$CONST_EXPECT_HAS_UNEXPECTED_EXIT_RET_CODE"
        fi
        echo_warn "Command '$cmd' return with code '$ret_code' and has unexpected strings for input"
        return "$CONST_EXPECT_HAS_UNEXPECTED_STRINGS_RET_CODE"
    fi

    if num_less_than "$cur_grep_for_exit" "$len_grep_for_exit"; then
        if ! num_eq "$ret_code" "0"; then
            echo_warn "Command '$cmd' return with error code '$ret_code' and has unexpected strings for input"
            return "$CONST_EXPECT_HAS_UNEXPECTED_EXIT_RET_CODE"
        fi
        echo_warn "Command '$cmd' return with code '$ret_code' and has unexpected strings for exit"
        return "$CONST_EXPECT_HAS_UNEXPECTED_STRINGS_RET_CODE"
    fi

    if num_eq "$ret_code" "0"; then
        return 0
    fi

    return "$CONST_EXPECT_HAS_UNEXPECTED_EXIT_RET_CODE"
}

# End lib-bash/src/include/08_base_expect.sh

# Start lib-bash/src/include/08_base_screen.sh

# shellcheck disable=SC2034
declare -A CONST_PRIVATE_SCREEN_PACKAGES=()

CONST_PRIVATE_SCREEN_PACKAGES["$SYS_PACKAGES_ENGINE_APT"]="screen"
CONST_PRIVATE_SCREEN_PACKAGES["$SYS_PACKAGES_ENGINE_APK"]="screen"

# shellcheck disable=SC2034
CONST_SCREEN_REPLACED_VAL="__in_screen__"
# shellcheck disable=SC2034
CONST_SCREEN_SHOULD_REPLACED="__should_run_in_screen__"
# shellcheck disable=SC2034
CONST_SCREEN_NOT_RUN_IN_SCREEN="__not_run_in_screen__"
# shellcheck disable=SC2034
CONST_SCREEN_DEFAULT_SESS_NAME="server-init"
# shellcheck disable=SC2034
CONST_FAIL_MAIN_EXIT_CODE_PREFIX="Main returns exit code:"

# shellcheck disable=SC2329
function screen_install() {
    # shellcheck disable=SC2155
    local pkg_manager="$(get_package_manager)"
    local screen_pkg=""
    if [[ -v CONST_PRIVATE_SCREEN_PACKAGES["$pkg_manager"] ]]; then
        screen_pkg="${CONST_PRIVATE_SCREEN_PACKAGES["$pkg_manager"]}"
    else
        echo_error "Cannot find screen package for package manager '$pkg_manager'"
        return 1
    fi

    if check_packages_installed "$screen_pkg"; then
        echo_debug "screen package '$screen_pkg' already installed"
        return 0
    fi

    if ! install_packages "$screen_pkg"; then
        echo_error "Cannot install screen package '$screen_pkg'"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function screen_print_exit_code_for_extract() {
    local exit_code="${1:-}"
    
    if [[ "${SYNC_SCREEN_REPLACED:-}" != "$CONST_SCREEN_REPLACED_VAL" ]]; then
        return 0
    fi

    if [ -z "$exit_code" ]; then
        exit_code="1"
    fi

    exit_code="$(trim_spaces "$exit_code")"

    if ! exit_code="$(is_number_positive_or_zero "$exit_code")"; then
        exit_code="1"
    fi

    echo "${CONST_FAIL_MAIN_EXIT_CODE_PREFIX}${exit_code}"

    return 0
}

# shellcheck disable=SC2329
function screen_replace_run_with_screen() {
    local need_screen_run="${1}"
    local screen_sess_name="${2:-}"
    local screen_records_dir="${3:-}"
    local script_file="${4:-}"

    shift
    shift
    shift
    shift

    local envs_set_str=""
    if envs_set_str="$(env)"; then
        local -a screen_envs_list=()
        if split_by_new_line "screen_envs_list" "$envs_set_str"; then
            for se_e in "${screen_envs_list[@]}"; do
                local screen_env=""
                if screen_env="$(echo "$se_e" | grep -i "_screen")"; then
                    true
                elif screen_env="$(echo "$se_e" | grep -iP "^term=")"; then
                    true
                else
                    continue
                fi
                echo_debug "Found screen env: '$screen_env'"
            done
        else
            echo_debug "Error split envs for out screen envs"
        fi
    else
        echo_debug "Error 'env' run for out screen envs"
    fi


    if [[ "$need_screen_run" == "$CONST_SCREEN_NOT_RUN_IN_SCREEN"  ]]; then
        echo_debug "Disable run in screen. Skip replace"
        return 0
    fi

    if [[ "${SYNC_SCREEN_REPLACED:-}" == "$CONST_SCREEN_REPLACED_VAL" || "${TERM:-}" == screen* ]]; then
        echo_debug "Already run with screen. Skip replace"
        return 0
    fi

    if ! screen_install; then
        echo_error "Cannot install screen"
        return 1
    fi

    if ! screen_sess_name="$(__screen_sess_prefix_default "$screen_sess_name" "$CONST_ARG_PASSED")"; then
        echo_error "Cannot apply screen session name"
        return 1
    fi


    if ! screen_records_dir="$(__screen_root_dir_default "$screen_records_dir" "$screen_sess_name")"; then
        echo_error "Cannot apply screen records log dir argument"
        return 1
    fi

    if [ ! -d "$screen_records_dir" ]; then
        if ! mkdir -p "$screen_records_dir"; then
            echo_error "Cannot create screen records log '$screen_records_dir'"
            return 1
        fi
    fi

    local dt=""
    if dt="$(date +'%Y-%m-%d_%H-%M-%S')"; then
        dt="${dt}-"
    else
        dt=""
    fi

    # shellcheck disable=SC2155
    export SYNC_ID="${screen_sess_name}-$(__rand_str_n "6")"

    export SYNC_SCREEN_SESS_NAME="$SYNC_ID"

    export SYNC_SCREEN_SESS_LOG_FILE="${screen_records_dir}/${dt}record-${SYNC_SCREEN_SESS_NAME}.log"

    if [ -z "$script_file" ]; then
        script_file="$CONST_SCRIPT_NAME"
    fi

    echo_debug "Star replace to screen"
    export SYNC_SCREEN_REPLACED="$CONST_SCREEN_REPLACED_VAL"

    local ret_code_screen="0"
    # shellcheck disable=SC2091
    # shellcheck disable=SC2154
    if $(exec screen -S "$SYNC_SCREEN_SESS_NAME" -L -Logfile "$SYNC_SCREEN_SESS_LOG_FILE" "$script_file" "$@"); then
        true
    else
        ret_code_screen="$?"
        echo_warn "screen returns error code $ret_code_screen"
    fi

    local exit_code="255"

    if [ -f "$SYNC_SCREEN_SESS_LOG_FILE" ]; then
        cat "$SYNC_SCREEN_SESS_LOG_FILE" || true
        echo_warn "Screen log: '$SYNC_SCREEN_SESS_LOG_FILE'. If need, remove with command"
        echo_warn "  rm -fv '$SYNC_SCREEN_SESS_LOG_FILE'"
        local exit_code_msg=""
        if exit_code_msg="$(grep -Po "${CONST_FAIL_MAIN_EXIT_CODE_PREFIX}\\d+" "$SYNC_SCREEN_SESS_LOG_FILE")"; then
            local exit_code_num=""
            if exit_code_num="$(echo "$exit_code_msg" | grep -Po "\\d+")"; then
                exit_code="$(trim_spaces "$exit_code_num")"
                echo_debug "Extracted exit code from screen log: '$exit_code'"
            fi
        else
            exit_code="0"
        fi
    fi

    exit "$exit_code"
}

# shellcheck disable=SC2329
function screen_get_session() {
    if [ -z "${SYNC_SCREEN_SESS_NAME:-}" ]; then
        return 1
    fi

    echo -n "$SYNC_SCREEN_SESS_NAME"
    return 0
}

# shellcheck disable=SC2329
function screen_get_session_log() {
    if [ -z "${SYNC_SCREEN_SESS_LOG_FILE:-}" ]; then
        return 1
    fi

    echo -n "$SYNC_SCREEN_SESS_LOG_FILE"
    return 0
}

# shellcheck disable=SC2329
function screen_ask_user_no_screen_run() {
    local action_name="$1"
    local not_ask="${2:-false}"

    if str_eq "${SYNC_SCREEN_REPLACED:-}" "$CONST_SCREEN_REPLACED_VAL"; then
        return 0
    fi

    echo_warn "Start '$action_name'"
    echo_warn "This action can lost ssh connection and sync started without screen."
    echo_warn "If connection lost, sync can exit immediately and revert will not start"
    echo_warn "You can LOST access to host!"

    if ! ask_user "Do you continue?"; then
        echo_error "Disallow continue without screen" "$not_ask"
        return 1
    fi

    return 0
}

# End lib-bash/src/include/08_base_screen.sh

# Start lib-bash/src/include/09_base_run_ask_or_revert.sh

# shellcheck disable=SC2034
DEFAULT_LOST_CONNECTION_WAIT_SEC="200"

# shellcheck disable=SC2329
function _do_action_print_screen_log() { 
    local log_file="${1:-}"

    if [ -z "$log_file" ]; then
        return 0
    fi

    echo_warn "Screen log: '$log_file'. If need, remove with command"
    echo_warn "  rm -fv '$log_file'"
}

# shellcheck disable=SC2329
function do_action_with_with_wait_to_continue() {
    local wait_reconnect_sec="$1"
    local action_name="$2"
    local new_address="$3"
    local action_func="$4"
    local action_func_args_arr_name="${5:-}"
    local revert_func="${6:-}"
    local revert_func_args_arr_name="${7:-}"

    if ! wait_reconnect_sec="$(is_number_positive "$wait_reconnect_sec")"; then
        echo_error "Wait timeout '$wait_reconnect_sec' is not positive number"
        return 1
    fi

    if [ -z "$action_name" ]; then
        echo_error "Action name not passed"
        return 1    
    fi

    if ! is_function_declared "$action_func"; then
        echo_error "Action function '$action_func' is not declared"
        return 1
    fi

    local -a __action_args=()

    if [ -n "$action_func_args_arr_name" ]; then
        if ! is_array_var "$action_func_args_arr_name"; then
            echo_error "Passed action function args array var '$action_func_args_arr_name' is not array"
            return 1
        fi

        local -n do_action_action_func_args_arr="$action_func_args_arr_name"

        for a_arg in "${do_action_action_func_args_arr[@]}"; do
            __action_args+=("$a_arg")
        done
    fi

    local -a __revert_args=()

    if [ -n "$revert_func" ]; then
        if ! is_function_declared "$revert_func"; then
            echo_error "Revert function '$revert_func' is not declared"
            return 1
        fi

         if [ -n "$revert_func_args_arr_name" ]; then
            if ! is_array_var "$revert_func_args_arr_name"; then
                echo_error "Passed revert function args array var '$revert_func_args_arr_name' is not array"
                return 1
            fi

            local -n do_action_revert_func_args_arr="$revert_func_args_arr_name"

            for r_arg in "${do_action_revert_func_args_arr[@]}"; do
                __revert_args+=("$r_arg")
            done
        fi
    fi

    local reconnect_address_msg=" "
    if [ -n "$new_address" ]; then
        reconnect_address_msg=" or reconnect (with re-plug if need) to '$new_address' "
    fi

    local continue_msg="$action_name done. You not lost connection${reconnect_address_msg}and we can continue?" 

    local screen_session=""
    if ! screen_session="$(screen_get_session)"; then
        screen_session=""
    fi

    local screen_record_log=""
    local screen_record_msg=""
    if screen_record_log="$(screen_get_session_log)"; then
        screen_record_msg="; cat '$screen_record_log'"
    fi

    echo_warn "Run $action_name"
    echo_warn "You can lost current connection!"
    echo ""
    echo_warn "If you do not see this message long time (20 seconds):"
    echo ""
    echo_warn "[Read timeout ${wait_reconnect_sec}s] '$continue_msg'"
    echo ""
    echo_warn "or ssh connection closed because use ServerAliveInterval and ServerAliveCountMax options"
    echo_warn "use instructions below:"
    echo ""
    
    if [ -n "$screen_session" ]; then
        echo_warn "Script started in screen with session name '$screen_session'"
        echo_warn "Script will wait ${wait_reconnect_sec}s to allow continue"
        if [ -n "$new_address" ]; then
            echo_warn "$(trim_spaces "$reconnect_address_msg")"
        fi
        echo_warn "With ask message '$continue_msg'."
        echo_warn "After connect, do be root and run:"
        echo_warn "  screen -d -r '$screen_session'${screen_record_msg}"
        echo_warn "and allow continue with enter 'y'"
    else
        local reconnect_msg=""
        if [ -n "$new_address" ]; then
            reconnect_msg=" with $(trim_spaces "$reconnect_address_msg")"
        fi
        echo_warn "Script started NOT in screen session"
        echo_warn "Re-connect to target${reconnect_msg}"
        echo_warn "Script wait ${wait_reconnect_sec}s to allow continue and exit script after timeout"
        echo_warn "Waiting exit script or kill it manually"
    fi

    echo ""
    echo_warn "If you disallow continue manually, revert function will not called!"
    echo ""

    echo_debug "Run action '$action_name' with '$action_func ${__action_args[*]}'"
    if ! "$action_func" "${__action_args[@]}"; then
        echo_error "Action '$action_name' returns error"
        return 1
    fi

    local continue_ret="0"
    if ask_user "$continue_msg" "$CONST_ASK_VAL" "$wait_reconnect_sec"; then
        true
    else
        continue_ret="$?"
        if [[ "$continue_ret" == "1" ]]; then
            echo_error "Disallow continue."
            _do_action_print_screen_log "$screen_record_log"
            echo_error "Exit script with error and not run revert function"
            exit 1
        fi

        echo_error "Timeout ${wait_reconnect_sec}s exceeded for action '$action_name'"
        if [ -n "$revert_func" ]; then
            echo_warn "Run revert function '$revert_func ${__revert_args[*]}'..."
            if "$revert_func" "${__revert_args[@]}"; then
                echo_warn "Revert function '$revert_func' ran successfully"
            else
                echo_error "Revert function '$revert_func' returns error!"
            fi
        else
            echo_warn "Revert function not passed. Skip revert"
        fi
        
        _do_action_print_screen_log "$screen_record_log"

        echo_error "Exit script with error"
        exit 1
    fi

    return 0
}

# End lib-bash/src/include/09_base_run_ask_or_revert.sh

# Start lib-bash/src/include/11_base_download.sh

# shellcheck disable=SC2329
function download_url(){
    local url="$1"
    local dest="$2"

    if ! curl -fsSL "$url" -o "$dest"; then
        return 1 
    fi

    return 0
}

# shellcheck disable=SC2329
function download_script_and_run() {
    local url="$1"
    local not_ask="$2"

    shift
    shift

    local script_args=()

    if [ "$#" -gt 2 ]; then
        script_args=( "$@" )
    fi

    # shellcheck disable=SC2155
    local script_path=
    if ! script_path="$(create_tmp_executable_file)"; then
        echo_error "Cannot create temp file for download '$url'"
        return 1
    fi

    echo_info "Download script '$url' to '${script_path}'..."

    download_url "$url" "$script_path"

    chmod 700 "$script_path"

    # shellcheck disable=SC2154
    if [[ "$not_ask" == "$CONST_NOT_ASK_VAL" ]]; then
        echo_info "Run script ${script_path} without ask..."
        "$script_path" "${script_args[@]}"
        return $?
    fi

    echo_info "If you do not output script (big file) now you can use 'less ${script_path}' before approve"

    if ask_user "Output $script_path ?"; then
        cat "$script_path"
    fi

    if ! ask_user "Run $script_path ?"; then
        echo_error "Disallow run $script_path"
        delete_file "$script_path" || true
        return 1
    fi

    if ! "$script_path" "${script_args[@]}"; then 
        echo_error "Run $script_path failed!"
        delete_file "$script_path" || true
        return 1
    fi

    delete_file "$script_path" || true
    return 0
}

# End lib-bash/src/include/11_base_download.sh

# Start lib-bash/src/include/11_base_jq.sh

# shellcheck disable=SC2329
function jq_get_key_or_empty() { 
    local raw_out="$1"
    local key="$2"
    local required="${3-false}"

    local val=""
    local exit_code="128"

    val="$(jq -er "$key" <<<"$raw_out")"
    exit_code="$?"

    case "$exit_code" in
        "0")
            echo -n "$val"
            return 0
        ;;

        "1")
            if [[ "$required" == "true" ]]; then
                echo_error "Key not found $key"
                return 1
            fi

            echo -n ""
            return 0
    esac

    echo_error "Cannot get json key $key"
    return 1
}

# End lib-bash/src/include/11_base_jq.sh

# Start lib-bash/src/include/11_base_yaml.sh

# Default transform callback that outputs the value unchanged.
#
#   Arguments:
#     $1 - Input value string.
#          Optional. Default: ""
#
#   Return errors:
#     0 - Always succeeds.
# shellcheck disable=SC2329
function __yaml_no_transform() {
    local val="${1:-}"
    echo -n "$val"
    return 0
}

# Resolve path to the yq binary and verify it is executable.
# Outputs the resolved binary path to stdout.
#
#   Arguments:
#     No arguments
#
#   Envs:
#     YQ_BIN=path - Optional custom path or command name for yq binary.
#                   Default: "yq"
#
#   Return errors:
#     1 - yq binary is not found or not executable.
# shellcheck disable=SC2329
function __yq_get_bin() {
    local yq_cmd="${YQ_BIN:-yq}"
    local yq_path=""

    if ! yq_path="$(command -v "$yq_cmd" 2> /dev/null)"; then
        echo_error "yq binary '${yq_cmd}' not found in PATH"
        return 1
    fi

    if [ ! -x "$yq_path" ]; then
        echo_error "yq binary '${yq_path}' is not executable"
        return 1
    fi

    echo -n "$yq_path"
    return 0
}

# Execute yq against a YAML/JSON content string passed via stdin.
#
#   Arguments:
#     $1 - YAML or JSON content string.
#          Required.
#     $... - Additional arguments forwarded directly to yq.
#            Optional.
#
#   Envs:
#     YQ_BIN=path - Optional custom path or command name for yq binary.
#
#   Return errors:
#     [1-254] - yq binary missing or yq command execution failed.
#     255 - Content argument is missing.
# shellcheck disable=SC2329
function __yq_run_content() {
    if [ "$#" -lt "1" ]; then
        echo_error "yaml content argument is required"
        return 255
    fi

    local content="$1"
    shift

    local yq_b=""
    if ! yq_b="$(__yq_get_bin)"; then
        return 1
    fi

    local ret_code="0"
    if printf '%s\n' "$content" | "$yq_b" "$@"; then
        return 0
    else
        ret_code="$?"
        return "$ret_code"
    fi
}

# Execute yq against a YAML/JSON file on disk.
#
#   Arguments:
#     $1 - Path to YAML or JSON file.
#          Required.
#     $... - Additional arguments forwarded directly to yq before the file path.
#            Optional.
#
#   Envs:
#     YQ_BIN=path - Optional custom path or command name for yq binary.
#
#   Return errors:
#     [1-254] - yq binary missing or yq command execution failed.
#     255 - File path argument is empty.
# shellcheck disable=SC2329
function __yq_run_file() {
    local yaml_file="${1:-}"
    if [ -z "$yaml_file" ]; then
        echo_error "yaml file path is empty"
        return 255
    fi
    shift

    local yq_b=""
    if ! yq_b="$(__yq_get_bin)"; then
        return 1
    fi

    local ret_code="0"
    if "$yq_b" "$@" "$yaml_file"; then
        return 0
    else
        ret_code="$?"
        return "$ret_code"
    fi
}

# Validate that a string contains syntactically valid YAML or JSON.
#
#   Arguments:
#     $1 - YAML or JSON content string.
#          Required.
#     $2 - Description or label used in error log messages.
#          Optional. Default: ""
#
#   Return errors:
#     1 - Content is not valid YAML/JSON.
#     255 - Content argument is missing.
# shellcheck disable=SC2329
function yaml_check_valid() {
    if [ "$#" -lt "1" ]; then
        echo_error "yaml content argument is required"
        return 255
    fi

    local content="$1"
    local desc="${2:-}"

    if ! __yq_run_content "$content" '.' > /dev/null; then
        echo_error "yaml ${desc} is invalid"
        return 1
    fi

    return 0
}

# Validate that a file exists and contains syntactically valid YAML or JSON.
#
#   Arguments:
#     $1 - Path to YAML or JSON file.
#          Required.
#     $2 - Allow empty file flag ("true" to treat an empty file as valid).
#          Optional. Default: ""
#
#   Return errors:
#     1 - File is missing, unexpectedly empty, or contains invalid YAML/JSON.
#     255 - File path argument is empty.
# shellcheck disable=SC2329
function yaml_check_valid_file() {
    local file_to_check="${1:-}"
    local can_empty_file="${2:-}"

    if [ -z "$file_to_check" ]; then
        echo_error "yaml file path is empty"
        return 255
    fi

    if [[ "$can_empty_file" == "true" ]]; then
        if [ ! -f "$file_to_check" ]; then
            echo_error "yaml file '${file_to_check}' not found"
            return 1
        fi
        if [ ! -s "$file_to_check" ]; then
            return 0
        fi
    else
        if [ ! -s "$file_to_check" ]; then
            echo_error "yaml file '${file_to_check}' not found or empty"
            return 1
        fi
    fi

    if ! __yq_run_file "$file_to_check" '.' > /dev/null; then
        echo_error "yaml file '${file_to_check}' is invalid"
        return 1
    fi

    return 0
}

# Extract a scalar value by key path from a YAML or JSON content string.
# Outputs the extracted value to stdout (or empty string when OPTIONAL=true and key is missing/null).
#
#   Arguments:
#     $1 - YAML or JSON content string.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "version", "services.api.image", "items[0].name").
#          Required.
#
#   Envs:
#     OPTIONAL=true - Return 0 and output empty string instead of failing when key is missing or null.
#
#   Return errors:
#     1 - Content is invalid YAML/JSON, key is missing/null (unless OPTIONAL=true), or extraction failed.
#     255 - Content argument is missing or key path is empty.
# shellcheck disable=SC2329
function yaml_extract_val() {
    if [ "$#" -lt "1" ]; then
        echo_error "yaml content argument is required"
        return 255
    fi

    local content="$1"
    local key_path="${2:-}"

    if [ -z "$key_path" ]; then
        echo_error "yaml key path is empty"
        return 255
    fi

    if ! yaml_check_valid "$content"; then
        echo_error "cannot extract val for key '${key_path}'"
        return 1
    fi

    local val=""
    if ! val="$(__yq_run_content "$content" -r ".${key_path}")"; then
        echo_error "cannot extract val for key '${key_path}'"
        return 1
    fi

    if [[ "$val" == "null" ]]; then
        if [[ "${OPTIONAL:-}" == "true" ]]; then
            return 0
        fi
        echo_error "key '${key_path}' is missing or null"
        return 1
    fi

    echo -n "$val"
    return 0
}

# Extract a scalar value by key path from a YAML or JSON file.
# Outputs the extracted value to stdout (or empty string when OPTIONAL=true and key is missing/null).
#
#   Arguments:
#     $1 - Path to YAML or JSON file.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "version", "services.api.image", "items[0].name").
#          Required.
#
#   Envs:
#     OPTIONAL=true - Return 0 and output empty string instead of failing when key is missing or null.
#
#   Return errors:
#     1 - File is missing/invalid YAML/JSON, key is missing/null (unless OPTIONAL=true), or extraction failed.
#     255 - File path or key path is empty.
# shellcheck disable=SC2329
function yaml_extract_val_from_file() {
    local file_path="${1:-}"
    local key_path="${2:-}"

    if [ -z "$file_path" ]; then
        echo_error "yaml file path is empty"
        return 255
    fi

    if [ -z "$key_path" ]; then
        echo_error "yaml key path is empty"
        return 255
    fi

    if ! yaml_check_valid_file "$file_path"; then
        echo_error "cannot extract val for key '${key_path}' from yaml file '${file_path}'"
        return 1
    fi

    local val=""
    if ! val="$(__yq_run_file "$file_path" -r ".${key_path}")"; then
        echo_error "cannot extract val for key '${key_path}' from yaml file '${file_path}'"
        return 1
    fi

    if [[ "$val" == "null" ]]; then
        if [[ "${OPTIONAL:-}" == "true" ]]; then
            return 0
        fi
        echo_error "key '${key_path}' is missing or null in yaml file '${file_path}'"
        return 1
    fi

    echo -n "$val"
    return 0
}

# Internal helper to extract top-level key-value pairs into a destination associative array.
# Do not call inside a subshell because the destination variable is mutated via nameref.
#
#   Arguments:
#     $1 - Runner function name ("__yq_run_content" or "__yq_run_file").
#          Required.
#     $2 - YAML/JSON content string or file path.
#          Required.
#     $3 - Name of destination associative array variable (declare -A).
#          Required.
#     $4 - Optional value transform callback function name.
#          Optional. Default: "__yaml_no_transform"
#          Arguments:
#            $1 - Extracted value string
#            $2 - Key string
#          Function can return next codes:
#            0 - Success; transformed value written to stdout.
#            [1-255] - Transform failed; abort extraction.
#
#   Envs:
#     OPTIONAL=true - Return 0 without modifying destination dict when document has no keys.
#
#   Return errors:
#     1 - Key or value extraction or transformation failed, or document has no keys (unless OPTIONAL=true).
#     255 - Invalid arguments, destination is not dict, or callback is undeclared.
# shellcheck disable=SC2329
function __yaml_extract_key_val() {
    local run_fun="${1:-}"
    local yaml_str_or_file="${2:-}"
    local dest_dict_name="${3:-}"
    local transform_vals_fun="${4:-}"

    if [ -z "$run_fun" ]; then
        echo_error "yaml runner function name is empty"
        return 255
    fi

    if ! is_dict_var "$dest_dict_name"; then
        echo_error "yaml kv dest dict name '${dest_dict_name}' is not dict"
        return 255
    fi

    if [ -z "$transform_vals_fun" ]; then
        transform_vals_fun="__yaml_no_transform"
    fi

    if ! is_function_declared "$transform_vals_fun"; then
        echo_error "yaml kv transform vals func '${transform_vals_fun}' is not declared"
        return 255
    fi

    local keys_raw=""
    if ! keys_raw="$("$run_fun" "$yaml_str_or_file" -r '. | keys[]')"; then
        echo_error "cannot extract keys from yaml"
        return 1
    fi

    local -a keys=()
    if [ -n "$keys_raw" ]; then
        readarray -t keys <<< "$keys_raw"
    fi

    if [ "${#keys[@]}" -eq "0" ]; then
        if [[ "${OPTIONAL:-}" == "true" ]]; then
            return 0
        fi
        echo_error "yaml document contains no keys"
        return 1
    fi

    local -n __yaml_extract_key_val_dest_dict="$dest_dict_name"
    local k=""
    for k in "${keys[@]}"; do
        local v_pat=".[\"${k}\"]"
        local v=""
        if ! v="$("$run_fun" "$yaml_str_or_file" -r "$v_pat")"; then
            echo_error "cannot extract value for key '${k}'"
            return 1
        fi
        if ! v="$("$transform_vals_fun" "$v" "$k")"; then
            echo_error "cannot transform value for key '${k}'"
            return 1
        fi
        __yaml_extract_key_val_dest_dict["$k"]="$v"
    done

    return 0
}

# Extract top-level key-value pairs from a YAML or JSON string into a Bash associative array.
# Do not call inside a subshell because the destination variable is mutated via nameref.
#
#   Arguments:
#     $1 - YAML or JSON content string.
#          Required.
#     $2 - Name of destination associative array variable (declare -A).
#          Required.
#     $3 - Value transform callback function name.
#          Optional. Default: "__yaml_no_transform"
#          Arguments:
#            $1 - Extracted value string
#            $2 - Key string
#          Function can return next codes:
#            0 - Success; transformed value written to stdout.
#            [1-255] - Transform failed; abort extraction.
#
#   Envs:
#     OPTIONAL=true - Return 0 without modifying destination dict when document has no keys.
#
#   Return errors:
#     1 - Content is invalid YAML/JSON, document has no keys (unless OPTIONAL=true), or extraction/transform failed.
#     255 - Invalid arguments, destination is not dict, or callback is undeclared.
# shellcheck disable=SC2329
function yaml_extract_key_val() {
    if [ "$#" -lt "1" ]; then
        echo_error "yaml content argument is required"
        return 255
    fi

    local content="$1"
    local dest_dict_name="${2:-}"
    local transform_vals_fun="${3:-}"

    if ! yaml_check_valid "$content"; then
        echo_error "cannot extract dict from yaml"
        return 1
    fi

    local ret_code="0"
    if __yaml_extract_key_val "__yq_run_content" "$content" "$dest_dict_name" "$transform_vals_fun"; then
        return 0
    else
        ret_code="$?"
        return "$ret_code"
    fi
}

# Extract top-level key-value pairs from a YAML or JSON file into a Bash associative array.
# Do not call inside a subshell because the destination variable is mutated via nameref.
#
#   Arguments:
#     $1 - Path to YAML or JSON file.
#          Required.
#     $2 - Name of destination associative array variable (declare -A).
#          Required.
#     $3 - Value transform callback function name.
#          Optional. Default: "__yaml_no_transform"
#          Arguments:
#            $1 - Extracted value string
#            $2 - Key string
#          Function can return next codes:
#            0 - Success; transformed value written to stdout.
#            [1-255] - Transform failed; abort extraction.
#
#   Envs:
#     CAN_EMPTY_YAML_FILE=true - Allow empty YAML/JSON file without error (dest dict remains untouched).
#     OPTIONAL=true - Return 0 without modifying destination dict when document has no keys.
#
#   Return errors:
#     1 - File is missing/invalid YAML/JSON, document has no keys (unless OPTIONAL=true), or extraction/transform failed.
#     255 - Invalid arguments, destination is not dict, or callback is undeclared.
# shellcheck disable=SC2329
function yaml_extract_key_val_from_file() {
    local file_path="${1:-}"
    local dest_dict_name="${2:-}"
    local transform_vals_fun="${3:-}"

    if [ -z "$file_path" ]; then
        echo_error "yaml file path is empty"
        return 255
    fi

    if ! yaml_check_valid_file "$file_path" "${CAN_EMPTY_YAML_FILE:-}"; then
        echo_error "cannot extract dict from yaml file '${file_path}'"
        return 1
    fi

    if [ ! -s "$file_path" ]; then
        return 0
    fi

    local ret_code="0"
    if __yaml_extract_key_val "__yq_run_file" "$file_path" "$dest_dict_name" "$transform_vals_fun"; then
        return 0
    else
        ret_code="$?"
        echo_error "cannot extract dict from yaml file '${file_path}'"
        return "$ret_code"
    fi
}

# Internal helper to extract array elements by key path into a destination indexed array.
# Do not call inside a subshell because the destination variable is mutated via nameref.
#
#   Arguments:
#     $1 - Runner function name ("__yq_run_content" or "__yq_run_file").
#          Required.
#     $2 - YAML/JSON content string or file path.
#          Required.
#     $3 - Key name or nested path without leading dot '.'.
#          Required.
#     $4 - Name of destination indexed array variable (declare -a).
#          Required.
#     $5 - Optional value transform callback function name.
#          Optional. Default: "__yaml_no_transform"
#          Arguments:
#            $1 - Extracted element value string
#          Function can return next codes:
#            0 - Success; transformed value written to stdout.
#            [1-255] - Transform failed; abort extraction.
#
#   Envs:
#     OPTIONAL=true - Return 0 without modifying destination array when key is missing, null, or empty array.
#
#   Return errors:
#     1 - Array extraction or transformation failed, or key is missing/empty (unless OPTIONAL=true).
#     255 - Invalid arguments, destination is not array, or callback is undeclared.
# shellcheck disable=SC2329
function __yaml_extract_array() {
    local run_fun="${1:-}"
    local yaml_str_or_file="${2:-}"
    local key_path="${3:-}"
    local dest_arr_name="${4:-}"
    local transform_vals_fun="${5:-}"

    if [ -z "$run_fun" ] || [ -z "$key_path" ]; then
        echo_error "yaml runner function or key path is empty"
        return 255
    fi

    if ! is_array_var "$dest_arr_name"; then
        echo_error "yaml array dest name '${dest_arr_name}' is not array"
        return 255
    fi

    if [ -z "$transform_vals_fun" ]; then
        transform_vals_fun="__yaml_no_transform"
    fi

    if ! is_function_declared "$transform_vals_fun"; then
        echo_error "yaml array transform vals func '${transform_vals_fun}' is not declared"
        return 255
    fi

    local key_type=""
    if ! key_type="$("$run_fun" "$yaml_str_or_file" -r ".${key_path} | type")"; then
        echo_error "cannot determine type for key '${key_path}'"
        return 1
    fi

    if [[ "$key_type" == "null" ]]; then
        if [[ "${OPTIONAL:-}" == "true" ]]; then
            return 0
        fi
        echo_error "array key '${key_path}' is missing or null"
        return 1
    fi

    local vals_raw=""
    if ! vals_raw="$("$run_fun" "$yaml_str_or_file" -r ".${key_path}[]")"; then
        echo_error "cannot extract array elements for key '${key_path}'"
        return 1
    fi

    local -a raw_items=()
    if [ -n "$vals_raw" ]; then
        readarray -t raw_items <<< "$vals_raw"
    fi

    if [ "${#raw_items[@]}" -eq "0" ]; then
        if [[ "${OPTIONAL:-}" == "true" ]]; then
            return 0
        fi
        echo_error "array for key '${key_path}' is empty"
        return 1
    fi

    local -n __yaml_extract_array_dest_arr="$dest_arr_name"
    local indx="-1"
    local v=""
    for v in "${raw_items[@]}"; do
        ((indx++)) || true
        if ! v="$("$transform_vals_fun" "$v")"; then
            echo_error "cannot transform value for index ${indx}"
            return 1
        fi
        __yaml_extract_array_dest_arr["$indx"]="$v"
    done

    return 0
}

# Extract array elements by key path from a YAML or JSON string into a Bash indexed array.
# Do not call inside a subshell because the destination variable is mutated via nameref.
#
#   Arguments:
#     $1 - YAML or JSON content string.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "tags", "services.web.ports").
#          Required.
#     $3 - Name of destination indexed array variable (declare -a).
#          Required.
#     $4 - Value transform callback function name.
#          Optional. Default: "__yaml_no_transform"
#          Arguments:
#            $1 - Extracted element value string
#          Function can return next codes:
#            0 - Success; transformed value written to stdout.
#            [1-255] - Transform failed; abort extraction.
#
#   Envs:
#     OPTIONAL=true - Return 0 without modifying destination array when key is missing, null, or empty array.
#
#   Return errors:
#     1 - Content is invalid YAML/JSON, key is missing/empty (unless OPTIONAL=true), or extraction/transform failed.
#     255 - Invalid arguments, destination is not array, or callback is undeclared.
# shellcheck disable=SC2329
function yaml_extract_array() {
    if [ "$#" -lt "1" ]; then
        echo_error "yaml content argument is required"
        return 255
    fi

    local content="$1"
    local key_path="${2:-}"
    local dest_arr_name="${3:-}"
    local transform_vals_fun="${4:-}"

    if ! yaml_check_valid "$content"; then
        echo_error "cannot extract array val for key '${key_path}'"
        return 1
    fi

    local ret_code="0"
    if __yaml_extract_array "__yq_run_content" "$content" "$key_path" "$dest_arr_name" "$transform_vals_fun"; then
        return 0
    else
        ret_code="$?"
        echo_error "cannot extract array for key '${key_path}'"
        return "$ret_code"
    fi
}

# Extract array elements by key path from a YAML or JSON file into a Bash indexed array.
# Do not call inside a subshell because the destination variable is mutated via nameref.
#
#   Arguments:
#     $1 - Path to YAML or JSON file.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "tags", "services.web.ports").
#          Required.
#     $3 - Name of destination indexed array variable (declare -a).
#          Required.
#     $4 - Value transform callback function name.
#          Optional. Default: "__yaml_no_transform"
#          Arguments:
#            $1 - Extracted element value string
#          Function can return next codes:
#            0 - Success; transformed value written to stdout.
#            [1-255] - Transform failed; abort extraction.
#
#   Envs:
#     OPTIONAL=true - Return 0 without modifying destination array when key is missing, null, or empty array.
#
#   Return errors:
#     1 - File is missing/invalid YAML/JSON, key is missing/empty (unless OPTIONAL=true), or extraction/transform failed.
#     255 - Invalid arguments, destination is not array, or callback is undeclared.
# shellcheck disable=SC2329
function yaml_extract_array_from_file() {
    local file_path="${1:-}"
    local key_path="${2:-}"
    local dest_arr_name="${3:-}"
    local transform_vals_fun="${4:-}"

    if [ -z "$file_path" ]; then
        echo_error "yaml file path is empty"
        return 255
    fi

    if ! yaml_check_valid_file "$file_path"; then
        echo_error "cannot extract array val for key '${key_path}' from yaml file '${file_path}'"
        return 1
    fi

    local ret_code="0"
    if __yaml_extract_array "__yq_run_file" "$file_path" "$key_path" "$dest_arr_name" "$transform_vals_fun"; then
        return 0
    else
        ret_code="$?"
        echo_error "cannot extract array for key '${key_path}' from yaml file '${file_path}'"
        return "$ret_code"
    fi
}

# Build a yq assignment expression string for a given key path, value, and value type.
# Outputs the yq expression to stdout.
#
#   Arguments:
#     $1 - Key name or nested path without leading dot '.'.
#          Required.
#     $2 - Value to assign (ignored when type is "null").
#          Optional. Default: ""
#     $3 - Value type: "str", "num", "bool", "null", or "raw".
#          Optional. Default: "${YAML_SET_TYPE:-str}"
#
#   Envs:
#     YAML_SET_TYPE=type - Default value type when $3 is omitted ("str", "num", "bool", "null", "raw").
#
#   Return errors:
#     1 - Value does not match requested type or type is unknown.
#     255 - Key path is empty.
# shellcheck disable=SC2329
function __yaml_build_set_expr() {
    local key_path="${1:-}"
    local val="${2:-}"
    local val_type="${3:-${YAML_SET_TYPE:-str}}"

    if [ -z "$key_path" ]; then
        echo_error "yaml key path is empty"
        return 255
    fi

    case "$val_type" in
        str)
            echo -n ".${key_path} = strenv(__YQ_SET_STR_VAL)"
            return 0
            ;;
        num)
            if ! [[ "$val" =~ ^-?[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?$ ]]; then
                echo_error "value '${val}' for key '${key_path}' is not valid number"
                return 1
            fi
            echo -n ".${key_path} = ${val}"
            return 0
            ;;
        bool)
            if [[ "$val" != "true" && "$val" != "false" ]]; then
                echo_error "value '${val}' for key '${key_path}' is not valid bool (expected true or false)"
                return 1
            fi
            echo -n ".${key_path} = ${val}"
            return 0
            ;;
        null)
            echo -n ".${key_path} = null"
            return 0
            ;;
        raw)
            if [ -z "$val" ]; then
                echo_error "raw value for key '${key_path}' cannot be empty"
                return 1
            fi
            echo -n ".${key_path} = ${val}"
            return 0
            ;;
        *)
            echo_error "unknown val type '${val_type}' for key '${key_path}' (supported: str, num, bool, null, raw)"
            return 1
            ;;
    esac
}

# Set a value by key path in a YAML or JSON content string.
# Outputs updated YAML (or JSON when AS_JSON is non-empty) to stdout.
#
#   Arguments:
#     $1 - YAML or JSON content string.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "version", "services.api.replicas").
#          Required.
#     $3 - Value to set (ignored if type is "null").
#          Optional. Default: ""
#     $4 - Value type: "str", "num", "bool", "null", or "raw" (yq expression).
#          Optional. Default: "${YAML_SET_TYPE:-str}"
#
#   Envs:
#     AS_JSON=true - Output result in JSON format instead of YAML.
#     YAML_SET_TYPE=type - Default value type ("str", "num", "bool", "null", "raw").
#
#   Return errors:
#     [1-254] - Content is invalid YAML/JSON, value type validation failed, or yq failed.
#     255 - Content argument is missing or key path is empty.
# shellcheck disable=SC2329
function yaml_set_key() {
    if [ "$#" -lt "2" ]; then
        echo_error "yaml content and key path arguments are required"
        return 255
    fi

    local content="$1"
    local key_path="$2"
    local val="${3:-}"
    local val_type="${4:-${YAML_SET_TYPE:-str}}"

    if [ -z "$key_path" ]; then
        echo_error "yaml key path is empty"
        return 255
    fi

    if ! yaml_check_valid "$content"; then
        echo_error "cannot set val for key '${key_path}'"
        return 1
    fi

    local expr=""
    if ! expr="$(__yaml_build_set_expr "$key_path" "$val" "$val_type")"; then
        return 1
    fi

    local -a yq_args=()
    if [ -n "${AS_JSON:-}" ]; then
        yq_args+=("-o=json")
    else
        yq_args+=("-o=yaml")
    fi

    export __YQ_SET_STR_VAL="$val"
    local ret_code="0"
    if __yq_run_content "$content" "${yq_args[@]}" "$expr"; then
        unset __YQ_SET_STR_VAL
        return 0
    else
        ret_code="$?"
        unset __YQ_SET_STR_VAL
        echo_error "cannot set val for key '${key_path}'"
        return "$ret_code"
    fi
}

# Set a value by key path in a YAML or JSON file in-place.
# Creates the file initialized with '{}' if it does not exist or is empty.
#
#   Arguments:
#     $1 - Path to YAML or JSON file.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "version", "services.api.replicas").
#          Required.
#     $3 - Value to set (ignored if type is "null").
#          Optional. Default: ""
#     $4 - Value type: "str", "num", "bool", "null", or "raw" (yq expression).
#          Optional. Default: "${YAML_SET_TYPE:-str}"
#
#   Envs:
#     AS_JSON=true - Keep file in JSON format instead of YAML.
#     YAML_SET_TYPE=type - Default value type ("str", "num", "bool", "null", "raw").
#
#   Return errors:
#     [1-254] - File creation failed, file is invalid YAML/JSON, value type validation failed, or yq failed.
#     255 - File path or key path is empty.
# shellcheck disable=SC2329
function yaml_set_key_in_file() {
    local file_path="${1:-}"
    local key_path="${2:-}"
    local val="${3:-}"
    local val_type="${4:-${YAML_SET_TYPE:-str}}"

    if [ -z "$file_path" ] || [ -z "$key_path" ]; then
        echo_error "yaml file path or key path is empty"
        return 255
    fi

    if [ ! -f "$file_path" ]; then
        local parent_dir=""
        parent_dir="$(dirname "$file_path")"
        if [ -n "$parent_dir" ] && [ ! -d "$parent_dir" ]; then
            if ! mkdir -p "$parent_dir"; then
                echo_error "cannot create parent directory '${parent_dir}' for yaml file '${file_path}'"
                return 1
            fi
        fi
        if ! touch "$file_path"; then
            echo_error "cannot create yaml file '${file_path}'"
            return 1
        fi
    fi

    if [ ! -s "$file_path" ]; then
        if ! printf '{}\n' > "$file_path"; then
            echo_error "cannot initialize empty yaml file '${file_path}'"
            return 1
        fi
    fi

    if ! yaml_check_valid_file "$file_path"; then
        echo_error "cannot set val for key '${key_path}' in yaml file '${file_path}'"
        return 1
    fi

    local expr=""
    if ! expr="$(__yaml_build_set_expr "$key_path" "$val" "$val_type")"; then
        return 1
    fi

    local -a yq_args=("-i")
    if [ -n "${AS_JSON:-}" ]; then
        yq_args+=("-o=json")
    else
        yq_args+=("-o=yaml")
    fi

    export __YQ_SET_STR_VAL="$val"
    local ret_code="0"
    if __yq_run_file "$file_path" "${yq_args[@]}" "$expr" > /dev/null; then
        unset __YQ_SET_STR_VAL
        return 0
    else
        ret_code="$?"
        unset __YQ_SET_STR_VAL
        echo_error "cannot set val for key '${key_path}' in yaml file '${file_path}'"
        return "$ret_code"
    fi
}

# Delete a key by key path from a YAML or JSON content string.
# Outputs updated YAML (or JSON when AS_JSON is non-empty) to stdout.
#
#   Arguments:
#     $1 - YAML or JSON content string.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "debug", "services.api.env").
#          Required.
#
#   Envs:
#     AS_JSON=true - Output result in JSON format instead of YAML.
#
#   Return errors:
#     [1-254] - Content is invalid YAML/JSON or yq deletion failed.
#     255 - Content argument is missing or key path is empty.
# shellcheck disable=SC2329
function yaml_delete_key() {
    if [ "$#" -lt "2" ]; then
        echo_error "yaml content and key path arguments are required"
        return 255
    fi

    local content="$1"
    local key_path="$2"

    if [ -z "$key_path" ]; then
        echo_error "yaml key path is empty"
        return 255
    fi

    if ! yaml_check_valid "$content"; then
        echo_error "cannot delete key '${key_path}'"
        return 1
    fi

    local -a yq_args=()
    if [ -n "${AS_JSON:-}" ]; then
        yq_args+=("-o=json")
    else
        yq_args+=("-o=yaml")
    fi

    local ret_code="0"
    if __yq_run_content "$content" "${yq_args[@]}" "del(.${key_path})"; then
        return 0
    else
        ret_code="$?"
        echo_error "cannot delete key '${key_path}'"
        return "$ret_code"
    fi
}

# Delete a key by key path from a YAML or JSON file in-place.
#
#   Arguments:
#     $1 - Path to YAML or JSON file.
#          Required.
#     $2 - Key name or nested path without leading dot '.' (e.g. "debug", "services.api.env").
#          Required.
#
#   Envs:
#     AS_JSON=true - Keep file in JSON format instead of YAML.
#
#   Return errors:
#     [1-254] - File is missing/invalid YAML/JSON or yq deletion failed.
#     255 - File path or key path is empty.
# shellcheck disable=SC2329
function yaml_delete_key_in_file() {
    local file_path="${1:-}"
    local key_path="${2:-}"

    if [ -z "$file_path" ] || [ -z "$key_path" ]; then
        echo_error "yaml file path or key path is empty"
        return 255
    fi

    if ! yaml_check_valid_file "$file_path"; then
        echo_error "cannot delete key '${key_path}' in yaml file '${file_path}'"
        return 1
    fi

    local -a yq_args=("-i")
    if [ -n "${AS_JSON:-}" ]; then
        yq_args+=("-o=json")
    else
        yq_args+=("-o=yaml")
    fi

    local ret_code="0"
    if __yq_run_file "$file_path" "${yq_args[@]}" "del(.${key_path})" > /dev/null; then
        return 0
    else
        ret_code="$?"
        echo_error "cannot delete key '${key_path}' in yaml file '${file_path}'"
        return "$ret_code"
    fi
}

# End lib-bash/src/include/11_base_yaml.sh

# Start lib-bash/src/include/12_base_sub_args.sh

# Extract ordered sub-arg names from sub-args yaml description into indexed array.
#
#   Arguments:
#     $1 - YAML string describing sub-args as dict of sub-arg name -> object.
#          Required.
#     $2 - Name of destination indexed array variable (declare -a).
#          Required.
#     $3 - Description label used in error messages.
#          Optional. Default: "sub-args"
#
#   Return errors:
#     1 - YAML value extraction or splitting failed.
#     255 - Invalid arguments, destination is not array, yaml is invalid, not a dict, or empty.
# shellcheck disable=SC2329
function __sub_args_get_names() {
    local sub_args_yaml="${1:-}"
    local dest_arr_name="${2:-}"
    local desc="${3:-sub-args}"

    if [ -z "$sub_args_yaml" ]; then
        echo_error "sub-args yaml is empty for ${desc}"
        return 255
    fi

    if ! is_array_var "$dest_arr_name"; then
        echo_error "sub-args names destination '${dest_arr_name}' is not array"
        return 255
    fi

    if ! yaml_check_valid "$sub_args_yaml" "$desc"; then
        echo_error "sub-args yaml is invalid for ${desc}"
        return 255
    fi

    local yaml_type=""
    if ! yaml_type="$(yaml_extract_val "$sub_args_yaml" " | type")"; then
        echo_error "cannot determine yaml type for ${desc}"
        return 1
    fi

    if [[ "$yaml_type" != "!!map" ]] && [[ "$yaml_type" != "object" ]]; then
        echo_error "sub-args yaml for ${desc} should be dict, but got '${yaml_type}'"
        return 255
    fi

    local keys_raw=""
    if ! keys_raw="$(yaml_extract_val "$sub_args_yaml" " | keys[]")"; then
        echo_error "cannot extract sub-arg names for ${desc}"
        return 1
    fi

    local -a tmp_names=()
    if [ -n "$keys_raw" ]; then
        if ! split_by_new_line "tmp_names" "$keys_raw"; then
            echo_error "cannot split sub-arg names for ${desc}"
            return 1
        fi
    fi

    local -n __sub_args_get_names_dest_arr="$dest_arr_name"
    __sub_args_get_names_dest_arr=()

    local nm=""
    for nm in "${tmp_names[@]}"; do
        if [ -n "$nm" ]; then
            __sub_args_get_names_dest_arr+=("$nm")
        fi
    done

    if [ "${#__sub_args_get_names_dest_arr[@]}" -eq "0" ]; then
        echo_error "sub-args yaml for ${desc} contains no sub-args"
        return 255
    fi

    return 0
}

# Extract a field value for one sub-arg from sub-args yaml description.
# Missing or null fields are returned as empty string.
#
#   Arguments:
#     $1 - YAML string describing sub-args.
#          Required.
#     $2 - Sub-arg key name.
#          Required.
#     $3 - Field name to extract (e.g. "dest_dict", "env", "is_flag").
#          Required.
#
#   Envs:
#     OPTIONAL=true - Passed to yaml_extract_val to allow missing/null fields.
#
#   Return errors:
#     1 - Field extraction failed.
#     255 - Invalid arguments or yaml content error.
# shellcheck disable=SC2329
function __sub_args_get_field() {
    local sub_args_yaml="${1:-}"
    local sub_arg_name="${2:-}"
    local field_name="${3:-}"

    local field_val=""
    if ! field_val="$(OPTIONAL="true" yaml_extract_val "$sub_args_yaml" "[\"${sub_arg_name}\"].${field_name}")"; then
        echo_error "cannot extract field '${field_name}' for sub-arg '${sub_arg_name}'"
        return 1
    fi

    echo -n "$field_val"
    return 0
}

# Set a key-value pair in an associative array variable by name.
#
#   Arguments:
#     $1 - Name of destination associative array variable (declare -A).
#          Required.
#     $2 - Key string.
#          Required.
#     $3 - Value string.
#          Optional. Default: ""
#
#   Return errors:
#     0 - Always succeeds.
# shellcheck disable=SC2329
function __sub_args_dict_set() {
    local dict_name="${1:-}"
    local key="${2:-}"
    local val="${3:-}"

    local -n __sub_args_dict_set_ref="$dict_name"
    __sub_args_dict_set_ref["$key"]="$val"
    return 0
}

# Get a value by key from an associative array variable by name.
# Outputs an empty string when key is not present.
#
#   Arguments:
#     $1 - Name of associative array variable (declare -A).
#          Required.
#     $2 - Key string.
#          Required.
#
#   Return errors:
#     0 - Always succeeds.
# shellcheck disable=SC2329
function __sub_args_dict_get() {
    local dict_name="${1:-}"
    local key="${2:-}"

    local -n __sub_args_dict_get_ref="$dict_name"
    echo -n "${__sub_args_dict_get_ref[$key]:-}"
    return 0
}

# Validate sub-args yaml description schema and runtime dependencies.
# Checks that yaml is a non-empty dict, has exactly one non-flag `is_dict_key: true`
# sub-arg, all sub-args declare unique existing dict `dest_dict` and `env`, and
# validation callbacks (for non-flag sub-args) are declared.
#
#   Arguments:
#     $1 - YAML string describing sub-args as dict of sub-arg name -> object.
#          Required.
#     $2 - Description label used in error messages.
#          Optional. Default: "sub-args"
#
#   Return errors:
#     1 - Failed to extract yaml fields.
#     255 - Invalid yaml or sub-args schema.
# shellcheck disable=SC2329
function validate_arg_with_sub_args_yaml() {
    local sub_args_yaml="${1:-}"
    local desc="${2:-sub-args}"

    if [ -z "$sub_args_yaml" ]; then
        echo_error "sub-args yaml is empty for ${desc}"
        return 255
    fi

    if ! yaml_check_valid "$sub_args_yaml" "$desc"; then
        echo_error "sub-args yaml is invalid for ${desc}"
        return 255
    fi

    local -a sub_names=()
    if ! __sub_args_get_names "$sub_args_yaml" "sub_names" "$desc"; then
        return 255
    fi

    local failed="false"
    local dict_key_count="0"
    local -A seen_dest_dicts=()

    local sk=""
    for sk in "${sub_names[@]}"; do
        local dest_dict=""
        local is_dict_key=""
        local is_flag=""
        local env_name=""
        local validation=""

        if ! dest_dict="$(__sub_args_get_field "$sub_args_yaml" "$sk" "dest_dict")"; then
            return 1
        fi
        if ! is_dict_key="$(__sub_args_get_field "$sub_args_yaml" "$sk" "is_dict_key")"; then
            return 1
        fi
        if ! is_flag="$(__sub_args_get_field "$sub_args_yaml" "$sk" "is_flag")"; then
            return 1
        fi
        if ! env_name="$(__sub_args_get_field "$sub_args_yaml" "$sk" "env")"; then
            return 1
        fi
        if ! validation="$(__sub_args_get_field "$sub_args_yaml" "$sk" "validation")"; then
            return 1
        fi

        if [ -z "$dest_dict" ]; then
            echo_error "sub-arg '${sk}' for ${desc} has no dest_dict"
            failed="true"
        else
            if [[ -v seen_dest_dicts["$dest_dict"] ]]; then
                local prev_sk="${seen_dest_dicts[$dest_dict]}"
                echo_error "sub-arg '${sk}' for ${desc} uses dest_dict '${dest_dict}' already used by '${prev_sk}'"
                failed="true"
            else
                seen_dest_dicts["$dest_dict"]="$sk"
            fi

            if ! is_dict_var "$dest_dict"; then
                echo_error "dest_dict '${dest_dict}' for sub-arg '${sk}' in ${desc} is not dict"
                failed="true"
            fi
        fi

        if [ -z "$env_name" ]; then
            echo_error "sub-arg '${sk}' for ${desc} has no env"
            failed="true"
        fi

        if [ -n "$is_dict_key" ] && [[ "$is_dict_key" != "true" && "$is_dict_key" != "false" ]]; then
            echo_error "sub-arg '${sk}' for ${desc} has invalid is_dict_key '${is_dict_key}' (expected true or false)"
            failed="true"
        fi

        if [ -n "$is_flag" ] && [[ "$is_flag" != "true" && "$is_flag" != "false" ]]; then
            echo_error "sub-arg '${sk}' for ${desc} has invalid is_flag '${is_flag}' (expected true or false)"
            failed="true"
        fi

        if [[ "$is_dict_key" == "true" ]]; then
            ((dict_key_count++)) || true
            if [[ "$is_flag" == "true" ]]; then
                echo_error "sub-arg '${sk}' for ${desc} has is_dict_key=true and is_flag=true, but dict key cannot be flag"
                failed="true"
            fi
        fi

        if [[ "$is_flag" != "true" ]] && [ -n "$validation" ]; then
            if ! is_function_declared "$validation"; then
                echo_error "validation function '${validation}' for sub-arg '${sk}' in ${desc} is not declared"
                failed="true"
            fi
        fi
    done

    if [ "$dict_key_count" -ne "1" ]; then
        echo_error "sub-args yaml for ${desc} should contain exactly one sub-arg with is_dict_key=true, but found ${dict_key_count}"
        failed="true"
    fi

    if [[ "$failed" == "true" ]]; then
        return 255
    fi

    return 0
}


# Parse CLI args and env variables with sub-arguments as described by yaml config.
# Base argument is passed as `--<base_arg_name>` and can appear multiple times.
# Each sub-argument is separated by `--` and passed as `--<sub_arg_name>`
# (value args consume the next token, flag args take no value).
# Env variables are read in `${env_prefix}_${INDEX}_${env}` format starting at INDEX=0
# and stop on first empty dict-key env value.
# All parse errors are collected and reported together; defaults are filled only on success.
#
#   Arguments:
#     $1 - Base argument name without leading `--` (e.g. "add-user").
#          Required.
#     $2 - Env prefix without trailing `_` (e.g. "ADD_USER").
#          Required.
#     $3 - YAML string with sub-args description dict (key -> object).
#          Required.
#     $4 - Name of destination indexed array variable (declare -a) to store arg keys.
#          Required.
#     $... - Arguments to scan for `--<base_arg_name>` occurrences (usually "$@").
#            Optional.
#
#   Envs:
#     ${env_prefix}_${INDEX}_${env} - Env representation of each sub-arg value.
#
#   Return errors:
#     1 - One or more parsing or validation errors occurred.
#     255 - Invalid arguments, destination type error, or invalid sub-args yaml schema.
# shellcheck disable=SC2329
function parse_arg_with_sub_args() {
    local base_arg_name="${1:-}"
    local env_prefix="${2:-}"
    local sub_args_yaml="${3:-}"
    local keys_dest_arr_name="${4:-}"

    if [ -z "$base_arg_name" ]; then
        echo_error "base argument name not passed for parse_arg_with_sub_args"
        return 255
    fi

    if [ -z "$env_prefix" ]; then
        echo_error "env prefix not passed for parse_arg_with_sub_args of '--${base_arg_name}'"
        return 255
    fi

    if [ -z "$sub_args_yaml" ]; then
        echo_error "sub-args yaml not passed for '--${base_arg_name}'"
        return 255
    fi

    if ! is_array_var "$keys_dest_arr_name"; then
        echo_error "destination keys array '${keys_dest_arr_name}' for '--${base_arg_name}' is not array"
        return 255
    fi

    local desc="--${base_arg_name} sub-args"
    if ! validate_arg_with_sub_args_yaml "$sub_args_yaml" "$desc"; then
        return 255
    fi

    shift 4

    local -a sub_names=()
    if ! __sub_args_get_names "$sub_args_yaml" "sub_names" "$desc"; then
        return 255
    fi

    local -A cfg_dest_dict=()
    local -A cfg_is_flag=()
    local -A cfg_env=()
    local -A cfg_validation=()
    local -A cfg_default=()
    local -A sub_arg_by_flag=()
    local dict_key_arg=""

    local sk=""
    for sk in "${sub_names[@]}"; do
        local field_val=""

        if ! field_val="$(__sub_args_get_field "$sub_args_yaml" "$sk" "dest_dict")"; then
            return 1
        fi
        cfg_dest_dict["$sk"]="$field_val"

        if ! field_val="$(__sub_args_get_field "$sub_args_yaml" "$sk" "is_flag")"; then
            return 1
        fi
        cfg_is_flag["$sk"]="$field_val"

        if ! field_val="$(__sub_args_get_field "$sub_args_yaml" "$sk" "env")"; then
            return 1
        fi
        cfg_env["$sk"]="$field_val"

        if ! field_val="$(__sub_args_get_field "$sub_args_yaml" "$sk" "validation")"; then
            return 1
        fi
        cfg_validation["$sk"]="$field_val"

        if ! field_val="$(__sub_args_get_field "$sub_args_yaml" "$sk" "default")"; then
            return 1
        fi
        cfg_default["$sk"]="$field_val"

        if ! field_val="$(__sub_args_get_field "$sub_args_yaml" "$sk" "is_dict_key")"; then
            return 1
        fi
        if [[ "$field_val" == "true" ]]; then
            dict_key_arg="$sk"
        fi

        sub_arg_by_flag["--${sk}"]="$sk"
    done

    local -a errors=()
    local occ_sep=$'\x1f'
    local -A occ_vals=()
    local -A occ_passed=()
    local occ_count="0"


    local env_index="0"
    while true; do
        echo_debug "Try to extract --${base_arg_name} from envs with index ${env_index} ..."

        local key_env_name="${env_prefix}_${env_index}_${cfg_env[$dict_key_arg]}"
        local key_env_val=""
        key_env_val="$(get_env_value_or_default "$key_env_name" "")"
        if [ -z "$key_env_val" ]; then
            echo_debug "No value for env '${key_env_name}' with index ${env_index}. Done getting --${base_arg_name} from envs"
            break
        fi

        local cur_rel_occ="$occ_count"
        ((occ_count++)) || true

        occ_vals["${cur_rel_occ}${occ_sep}${dict_key_arg}"]="$key_env_val"
        occ_passed["${cur_rel_occ}${occ_sep}${dict_key_arg}"]="true"

        for sk in "${sub_names[@]}"; do
            if [[ "$sk" == "$dict_key_arg" ]]; then
                continue
            fi

            local sub_env_name="${env_prefix}_${env_index}_${cfg_env[$sk]}"
            local sub_env_val=""
            sub_env_val="$(get_env_value_or_default "$sub_env_name" "")"

            if [[ "${cfg_is_flag[$sk]}" == "true" ]]; then
                if [[ "$sub_env_val" == "$CONST_FLAG_SET" ]]; then
                    occ_vals["${cur_rel_occ}${occ_sep}${sk}"]="$CONST_FLAG_SET"
                    occ_passed["${cur_rel_occ}${occ_sep}${sk}"]="true"
                else
                    occ_vals["${cur_rel_occ}${occ_sep}${sk}"]=""
                    occ_passed["${cur_rel_occ}${occ_sep}${sk}"]="false"
                fi
            else
                if [ -v "$sub_env_name" ]; then
                    occ_vals["${cur_rel_occ}${occ_sep}${sk}"]="$sub_env_val"
                    occ_passed["${cur_rel_occ}${occ_sep}${sk}"]="true"
                else
                    occ_vals["${cur_rel_occ}${occ_sep}${sk}"]=""
                    occ_passed["${cur_rel_occ}${occ_sep}${sk}"]="false"
                fi
            fi
        done

        ((env_index++)) || true
    done


    echo_debug "Try to extract --${base_arg_name} from args..."
    while true; do
        if [ "$#" -eq "0" ]; then
            break
        fi

        if [[ "${1-}" != "--${base_arg_name}" ]]; then
            shift
            continue
        fi

        shift

        local cur_cli_occ="$occ_count"
        ((occ_count++)) || true

        local arg="${1-}"
        while [[ "$arg" == "--" ]]; do
            shift

            local sub_flag="${1-}"
            if [ -z "$sub_flag" ]; then
                errors+=("Missing sub-argument after '--' for --${base_arg_name}")
                arg=""
                break
            fi

            local sub_name="${sub_arg_by_flag[$sub_flag]:-}"
            if [ -z "$sub_name" ]; then
                errors+=("Invalid sub-argument '${sub_flag}' for --${base_arg_name}")
                shift
                arg="${1-}"
                continue
            fi

            if [[ "${cfg_is_flag[$sub_name]}" == "true" ]]; then
                occ_vals["${cur_cli_occ}${occ_sep}${sub_name}"]="$CONST_FLAG_SET"
                occ_passed["${cur_cli_occ}${occ_sep}${sub_name}"]="true"
                shift
            else
                if [ "$#" -lt "2" ]; then
                    errors+=("Value for sub-argument '${sub_flag}' of --${base_arg_name} is not passed")
                    shift
                    arg=""
                    break
                fi

                local sub_val="${2-}"
                if [[ "$sub_val" == "--" ]]; then
                    errors+=("Value for sub-argument '${sub_flag}' of --${base_arg_name} is missing")
                    shift
                    shift
                    arg="${1-}"
                    continue
                fi

                occ_vals["${cur_cli_occ}${occ_sep}${sub_name}"]="$sub_val"
                occ_passed["${cur_cli_occ}${occ_sep}${sub_name}"]="true"
                shift
                shift
            fi

            arg="${1-}"
        done
    done


    local -n __parse_arg_with_sub_args_keys_arr="$keys_dest_arr_name"
    local -A seen_keys=()
    local -A skip_default=()
    local -a parsed_keys=()

    local occ="0"
    while [ "$occ" -lt "$occ_count" ]; do
        for sk in "${sub_names[@]}"; do
            local val="${occ_vals["${occ}${occ_sep}${sk}"]:-}"
            local passed_flag="${occ_passed["${occ}${occ_sep}${sk}"]:-false}"

            if [[ "${cfg_is_flag[$sk]}" == "true" ]]; then
                if [[ "$passed_flag" == "true" ]]; then
                    val="$CONST_FLAG_SET"
                else
                    val=""
                fi
            else
                local validator="${cfg_validation[$sk]}"
                if [ -n "$validator" ]; then
                    local passed_marker="$CONST_ARG_NOT_PASSED"
                    if [[ "$passed_flag" == "true" ]]; then
                        passed_marker="$CONST_ARG_PASSED"
                    fi

                    local prepared=""
                    if ! prepared="$("$validator" "$val" "$passed_marker")"; then
                        errors+=("Validation failed from validator '${validator}' for sub-arg '${sk}' of --${base_arg_name}")
                    else
                        val="$prepared"
                    fi
                fi
            fi

            occ_vals["${occ}${occ_sep}${sk}"]="$val"
            if [[ "$passed_flag" == "true" ]]; then
                skip_default["${occ}${occ_sep}${sk}"]="true"
            fi
        done

        local record_key="${occ_vals["${occ}${occ_sep}${dict_key_arg}"]:-}"
        if [ -z "$record_key" ]; then
            errors+=("Value for key sub-arg '${dict_key_arg}' of --${base_arg_name} is not passed")
            ((occ++)) || true
            continue
        fi

        if [[ -v seen_keys["$record_key"] ]]; then
            errors+=("Key '${record_key}' for --${base_arg_name} already present")
            ((occ++)) || true
            continue
        fi

        if is_array_has_val "$keys_dest_arr_name" "$record_key"; then
            errors+=("Key '${record_key}' for --${base_arg_name} already present in '${keys_dest_arr_name}'")
            ((occ++)) || true
            continue
        fi

        seen_keys["$record_key"]="true"
        parsed_keys+=("$record_key")

        local cur_keys_len="${#__parse_arg_with_sub_args_keys_arr[@]}"
        __parse_arg_with_sub_args_keys_arr["$cur_keys_len"]="$record_key"

        for sk in "${sub_names[@]}"; do
            local dest_dict="${cfg_dest_dict[$sk]}"
            local val="${occ_vals["${occ}${occ_sep}${sk}"]:-}"
            __sub_args_dict_set "$dest_dict" "$record_key" "$val"
        done

        ((occ++)) || true
    done

    if [ "${#errors[@]}" -gt "0" ]; then
        local err=""
        for err in "${errors[@]}"; do
            echo_error "$err"
        done
        return 1
    fi

    for sk in "${sub_names[@]}"; do
        local def_val="${cfg_default[$sk]}"
        if [ -z "$def_val" ]; then
            continue
        fi

        local dest_dict="${cfg_dest_dict[$sk]}"
        local pk=""
        for pk in "${parsed_keys[@]}"; do
            if [[ -v skip_default["${pk}${occ_sep}${sk}"] ]]; then
                continue
            fi

            local cur_val=""
            cur_val="$(__sub_args_dict_get "$dest_dict" "$pk")"
            if [ -z "$cur_val" ]; then
                __sub_args_dict_set "$dest_dict" "$pk" "$def_val"
            fi
        done
    done

    return 0
}


# Output help for an argument with sub-arguments in users_configuration_help-like format.
# Validates yaml structure and that every sub-arg has a `help` key before printing anything.
#
#   Arguments:
#     $1 - Base argument name without leading `--` (e.g. "add-user").
#          Required.
#     $2 - Env prefix without trailing `_` (e.g. "ADD_USER").
#          Required.
#     $3 - YAML string with sub-args description dict (key -> object).
#          Required.
#
#   Return errors:
#     1 - Failed to extract yaml fields.
#     255 - Invalid arguments, invalid yaml/schema, or some sub-arg has no `help` key.
# shellcheck disable=SC2329
function help_arg_with_sub_args() {
    local base_arg_name="${1:-}"
    local env_prefix="${2:-}"
    local sub_args_yaml="${3:-}"

    if [ -z "$base_arg_name" ]; then
        echo_error "base argument name not passed for help_arg_with_sub_args"
        return 255
    fi

    if [ -z "$env_prefix" ]; then
        echo_error "env prefix not passed for help_arg_with_sub_args of '--${base_arg_name}'"
        return 255
    fi

    if [ -z "$sub_args_yaml" ]; then
        echo_error "sub-args yaml not passed for '--${base_arg_name}'"
        return 255
    fi

    local desc="--${base_arg_name} sub-args"
    if ! yaml_check_valid "$sub_args_yaml" "$desc"; then
        echo_error "sub-args yaml is invalid for ${desc}"
        return 255
    fi

    local -a sub_names=()
    if ! __sub_args_get_names "$sub_args_yaml" "sub_names" "$desc"; then
        return 255
    fi

    local -A help_vals=()
    local -A is_flag_vals=()
    local -A env_vals=()
    local dict_key_arg=""
    local dict_key_count="0"
    local failed="false"

    local sk=""
    for sk in "${sub_names[@]}"; do
        local has_help=""
        if ! has_help="$(yaml_extract_val "$sub_args_yaml" "[\"${sk}\"] | has(\"help\")")"; then
            echo_error "cannot check help key for sub-arg '${sk}' of ${desc}"
            return 1
        fi
        if [[ "$has_help" != "true" ]]; then
            echo_error "sub-arg '${sk}' for ${desc} has no help key"
            failed="true"
        fi

        local help_val=""
        if ! help_val="$(__sub_args_get_field "$sub_args_yaml" "$sk" "help")"; then
            return 1
        fi
        help_vals["$sk"]="$help_val"

        local is_flag=""
        if ! is_flag="$(__sub_args_get_field "$sub_args_yaml" "$sk" "is_flag")"; then
            return 1
        fi
        is_flag_vals["$sk"]="$is_flag"

        local is_dict_key=""
        if ! is_dict_key="$(__sub_args_get_field "$sub_args_yaml" "$sk" "is_dict_key")"; then
            return 1
        fi
        if [[ "$is_dict_key" == "true" ]]; then
            ((dict_key_count++)) || true
            dict_key_arg="$sk"
        fi

        local env_name=""
        if ! env_name="$(__sub_args_get_field "$sub_args_yaml" "$sk" "env")"; then
            return 1
        fi
        if [ -z "$env_name" ]; then
            echo_error "sub-arg '${sk}' for ${desc} has no env"
            failed="true"
        fi
        env_vals["$sk"]="$env_name"
    done

    if [ "$dict_key_count" -ne "1" ]; then
        echo_error "sub-args yaml for ${desc} should contain exactly one sub-arg with is_dict_key=true, but found ${dict_key_count}"
        failed="true"
    fi

    if [[ "$failed" == "true" ]]; then
        return 255
    fi


    local usage_line="      --${base_arg_name} -- --${dict_key_arg} VALUE"
    local max_sub_len="0"
    local max_env_len="0"
    local cur_sk=""
    for cur_sk in "${sub_names[@]}"; do
        if [[ "$cur_sk" != "$dict_key_arg" ]]; then
            if [[ "${is_flag_vals[$cur_sk]}" == "true" ]]; then
                usage_line="${usage_line} [-- --${cur_sk}]"
            else
                usage_line="${usage_line} [-- --${cur_sk} VALUE]"
            fi
        fi

        local cur_sub_len="${#cur_sk}"
        if [ "$cur_sub_len" -gt "$max_sub_len" ]; then
            max_sub_len="$cur_sub_len"
        fi

        local env_label="${env_prefix}_\${INDEX}_${env_vals[$cur_sk]}"
        local cur_env_len="${#env_label}"
        if [ "$cur_env_len" -gt "$max_env_len" ]; then
            max_env_len="$cur_env_len"
        fi
    done

    echo ""
    echo "    Options:"
    echo "${usage_line}"
    echo "        Provide '--${base_arg_name}' settings."
    echo "        Can be multiple time."
    echo "        Sub args:"
    for cur_sk in "${sub_names[@]}"; do
        printf '          --%-*s - %s\n' "$max_sub_len" "$cur_sk" "${help_vals[$cur_sk]}"
    done
    echo "    You can use next envs for '--${base_arg_name}'."
    echo "    every env should has prefix ${env_prefix}_\${INDEX}_ when INDEX index for '--${base_arg_name}' started from 0"
    echo "    Script can try to get env ${env_prefix}_\${INDEX}_${env_vals[$dict_key_arg]} and if next index env is not found stop adding"
    echo "    Envs:"
    for cur_sk in "${sub_names[@]}"; do
        local env_label="${env_prefix}_\${INDEX}_${env_vals[$cur_sk]}"
        printf '      %-*s - %s\n' "$max_env_len" "$env_label" "${help_vals[$cur_sk]}"
    done

    return 0
}

# End lib-bash/src/include/12_base_sub_args.sh

# Start lib-bash/src/include/20_base_users_01_fn.sh

# shellcheck disable=SC2034
CONST_REMOVE_PASSWORD="true"
# shellcheck disable=SC2034
CONST_SUDO_NO_PASS="true"
# shellcheck disable=SC2034
CONST_SHOULD_SUDO="true"

# shellcheck disable=SC2329
function update_passwd_for_user() {
    local name="$1"
    local remove_password="${2-false}"
    local password="${3-}"

     if [[ "$remove_password" == "$CONST_REMOVE_PASSWORD" ]]; then
        echo_info "Remove password for user ${name}..."
        if ! passwd -d "$name"; then
            echo_error "Password not removed for $name"
            return 1
        fi

        return 0
    fi

    if [ -z "$password" ]; then
        echo_info "Please set password for ${name}:"
        if ! passwd "${name}"; then
            echo_error "Password not set for $name"
            return 1
        fi

        return 0
    fi

    local enter_pass=""
    printf -v enter_pass "%s\n%s" "$password" "$password"

    if ! passwd "$name" <<<"$enter_pass"; then
        echo_error "Cannot update passed password for $name"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function get_passwd_str_for_user() {
    local user_name="${1:-}"

    local user_passwd=""
    if ! user_passwd="$(grep "^${user_name}:" "/etc/passwd")"; then
        return 1
    fi

    if [ -z "$user_passwd" ]; then
        return 1
    fi

    echo -n "$user_passwd"
    return 0
}

# shellcheck disable=SC2329
function get_user_home(){
    local name="$1"

    local user_passwd=""
    if ! user_passwd="$(get_passwd_str_for_user "$name")"; then
        echo_error "cannot get passwd ent for $name"
        return 1
    fi

    local user_home=""
    if ! user_home="$(cut -d: -f6 <<<"$user_passwd")"; then 
        echo_error "cannot extract home for $name"
        return 1
    fi

    if [ -z "$user_home" ]; then
        echo_error "User home not found for $name"
        return 1
    fi

    if [ ! -d "$user_home" ]; then
        echo_error "User home $user_home is not directory for $name"
        return 1
    fi

    echo -n "$user_home"
    return 0
}

# shellcheck disable=SC2329
function add_user() {
    local name="$1"
    local remove_password="${2-false}"
    local not_ask="${3-false}"
    local password="${4-}"

    if ! check_is_username_valid "$name" > /dev/null; then
        echo_error "User '$name' is incorrect"
        return 1
    fi

    local user_exists="true"

    if ! get_passwd_str_for_user "$name" > /dev/null; then
        echo_info "Add user ${name}..."

        if ! useradd -m -s /bin/bash "$name"; then
            echo_error "User $name not added!"
            return 1
        fi

        user_exists="false"
    fi

    if str_eq "$user_exists" "true"; then
        if ! ask_user "User '$name' exists. Update password?" "$not_ask"; then
            echo_warn "Skip update password for $name"
            echo_info "User '${name}' updated!"
            return 0
        fi
    fi
    
    if ! update_passwd_for_user "$name" "$remove_password" "$password"; then 
        return 1
    fi

    echo_info "User ${name} added or updated!"
}

# shellcheck disable=SC2329
function get_group_str() {
    local group_name="$1"
    local res_str=""

    if ! res_str="$(grep "^${group_name}:" /etc/group)"; then
        return 1
    fi

    if [ -z "$res_str" ]; then
        return 1
    fi

    echo -n "$res_str"
    return 0
}

# shellcheck disable=SC2329
function add_user_to_group() {
    local user_name="$1"
    local group_name="$2"

    if get_group_str "$group_name" | grep -q "\b$user_name\b"; then
        echo_info "User $user_name already in group $group_name"
        return 0
    fi

    echo_info "Add user $user_name to group ${group_name}..."

    if ! usermod -aG "$group_name" "$user_name"; then
        echo_error "Cannot add user $user_name to group ${group_name}!"
        return 1
    fi

    echo_info "User $user_name added to group ${group_name}!"
}

# shellcheck disable=SC2329
function add_user_to_sudoers() {
    local name="$1"
    local no_password="${2-no}"
    local not_ask="${3-no}"

    if [ -z "$name" ]; then
        echo_error "user name did not pass"
        return 1
    fi

    local sudoers_str="$name    ALL=(ALL:ALL) ALL"
    if [[ "$no_password" == "$CONST_SUDO_NO_PASS" ]]; then
        sudoers_str="$name    ALL=(ALL) NOPASSWD: ALL"
    fi

    local sudoers_path="/etc/sudoers"

    if grep -q "$sudoers_str" "$sudoers_path"; then
        echo_info "User '$name' already add to $sudoers_path"
        return 0
    fi

    # shellcheck disable=SC2155
    local tmp_file=""
    if ! tmp_file="$(create_tmp_file "sudo_$name")"; then
        echo_error "Cannot create temp file for sudoers for user '$name'"
        return 1
    fi

    if ! cp "$sudoers_path" "$tmp_file"; then
        delete_file "$tmp_file" || true
        echo_error "Cannot copy $sudoers_path to '$tmp_file' for check for user $name"
        return 1
    fi

    if [ ! -s "$tmp_file" ]; then
        delete_file "$tmp_file" || true
        echo_error "'$tmp_file' is empty after copy sudoers for user $name"
        return 1
    fi

    {
    echo ""
    echo "# Add sudo for user $name"
    echo ""
    echo "$sudoers_str"
    echo ""
    } >> "$tmp_file"

    if ! visudo -q -c -f "$tmp_file"; then
        echo_error "'$tmp_file'  sudoers for user '$name' is invalid. Tmp file not deleted"
        return 1
    fi

    if ! replace_file "$tmp_file" "$sudoers_path" "Add sudo for user $name" "true" "$not_ask"; then
        return 1
    fi

    return 0
 }

# shellcheck disable=SC2329
function add_pubkey_for_user() { 
    local name="$1"
    local ssh_key_file="$2"
    local not_ask="${3-no}"

    if [ -z "$name" ]; then
        echo_error "user name did not pass"
        return 1
    fi

    local ssh_key=""

    if [ -n "$ssh_key_file" ]; then
         if [ -f "$ssh_key_file" ]; then
            if ! ssh_key="$(cat "$ssh_key_file")"; then
                echo_warn "$ssh_key_file is not file. Skip add ssh pub key for $name"
                return 0
            fi
        else
            ssh_key="$ssh_key_file"
        fi
    fi
   
    if [ -z "$ssh_key" ]; then
        echo_warn "$ssh_key_file is empty. Skip add ssh pub key for $name"
        return 0
    fi

    local user_home=""
    if ! user_home="$(get_user_home "$name")"; then 
        echo_error "$user_home"
        return 1
    fi 

    local ssh_dir="${user_home}/.ssh"

    if ! mkdir -p "$ssh_dir"; then
        echo_error "cannot create $ssh_dir dir for $name"
        return 1
    fi

    if ! set_only_user_perm_for_path "$ssh_dir" "$name"; then
        echo_error "Cannot set permissions only for user for ssh dir '$ssh_dir' for user ${name}"
        return 1
    fi

    local auth_keys_file="${ssh_dir}/authorized_keys"

    # shellcheck disable=SC2155
    local tmp_file=""
    if ! tmp_file="$(create_tmp_file "auth_key")"; then
        echo_error "Cannot create temp file for auth keys for user '$name'"
        return 1
    fi

    if [ -f "$auth_keys_file" ]; then
        if grep -q "$ssh_key" "$auth_keys_file"; then
            delete_file "$tmp_file" || true
            echo_green "SSH key '$ssh_key' already present in '$auth_keys_file'. Content:"
            tee_log_command_out_force cat "$auth_keys_file" || true
            return 0
        fi

        if ! cp "$auth_keys_file" "$tmp_file"; then
            delete_file "$tmp_file" || true
            echo_error "cannot copy '$auth_keys_file' to '$tmp_file' for add key for '$name'"
            return 1
        fi
        echo "" >> "$tmp_file"
    fi

    {
        echo "$ssh_key"
        echo ""
    } >> "$tmp_file"

    if ! replace_file "$tmp_file" "$auth_keys_file" "Add public key from $ssh_key_file for $name" "true" "$not_ask"; then
        return 1
    fi

    if ! set_only_user_perm_for_path "$auth_keys_file" "$name"; then
        echo_error "Cannot set permissions only for user for auth keys file '$auth_keys_file' for user ${name}"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function get_loginable_users() {
    local passwd_out=""
    if ! passwd_out="$(cat /etc/passwd)"; then
        echo_error "Failed to cat /etc/passwd for getting loginable users"
        return 1
    fi

    local users_passwd_list=""
    if ! users_passwd_list="$(grep -E -v '(false|nologin)$' <<<"$passwd_out")"; then
        echo -n ""
        return 0
    fi

    local users_raw_list=""
    if ! users_raw_list="$(cut -d: -f1 <<<"$users_passwd_list")"; then
        echo_error "Failed to extract users names loginable users"
        return 1
    fi


    local -a users_list=()
    IFS=$'\n' read -rd '' -a users_list <<< "$users_raw_list"

    local -a prepared_users=()

    for uu in "${users_list[@]}"; do
        if [ -z "$uu" ]; then
            continue
        fi
        prepared_users+=("$uu")
    done

    # shellcheck disable=SC2155
    local res="$(IFS=":"; echo "${prepared_users[*]}")"

    echo -n "$res"
    return 0
}

# End lib-bash/src/include/20_base_users_01_fn.sh

# Start lib-bash/src/include/20_base_users_02_extract_config.sh

# shellcheck disable=SC2329
function users_extract_configuration() {
    local users_dest="$1"
    if [ -z "$users_dest" ]; then
        echo_error "users destination array name not passed"
        return 1
    fi
    shift

    local users_no_pass_dest="$1"
    if [ -z "$users_no_pass_dest" ]; then
        echo_error "users no pass setting destination array name not passed"
        return 1
    fi
    shift
    
    local users_passwords_dest="$1"
    if [ -z "$users_passwords_dest" ]; then
        echo_error "users password setting destination array name not passed"
        return 1
    fi
    shift
    
    local users_sudo_dest="$1"
    if [ -z "$users_sudo_dest" ]; then
        echo_error "users sudo setting destination array name not passed"
        return 1
    fi
    shift
    
    local users_sudo_no_pass_dest="$1"
    if [ -z "$users_sudo_no_pass_dest" ]; then
        echo_error "users sudo no password setting destination array name not passed"
        return 1
    fi
    shift
    
    local users_keys_dest="$1"
    if [ -z "$users_keys_dest" ]; then
        echo_error "users keys setting destination array name not passed"
        return 1
    fi
    shift

    local -n users_arr="$users_dest"
    local -n users_no_pass_arr="$users_no_pass_dest"
    local -n users_passwords_arr="$users_passwords_dest"
    local -n users_sudo_arr="$users_sudo_dest"
    local -n users_sudo_no_pass_arr="$users_sudo_no_pass_dest"
    local -n users_keys_arr="$users_keys_dest"

    local cur_index=0

    while true; do
        echo_debug "Try to extract user from envs with index ${cur_index} ..."
        local username_env="ADD_USER_${cur_index}_NAME"
        # shellcheck disable=SC2155
        local username="$(get_env_value_or_default "$username_env" "")"
        if [ -z "$username" ]; then
            echo_info "No get value with index $cur_index Done getting users from envs"
            break
        fi

        if [[ -v users_arr["$username"] ]]; then
            echo_error "$username already present!"
            return 1
        fi

        local no_pass_env="ADD_USER_${cur_index}_NO_PASSWORD"
        # shellcheck disable=SC2155
        local no_pass="$(get_env_value_or_default "$no_pass_env" "false")"

        local pass_env="ADD_USER_${cur_index}_PASSWORD"
        # shellcheck disable=SC2155
        local pass="$(get_env_value_or_default "$pass_env" "")"

        local sudo_env="ADD_USER_${cur_index}_SUDO"
        # shellcheck disable=SC2155
        local should_sudo="$(get_env_value_or_default "$sudo_env" "false")"

        local sudo_no_pass_env="ADD_USER_${cur_index}_SUDO_NO_PASS"
        # shellcheck disable=SC2155
        local sudo_no_pass="$(get_env_value_or_default "$sudo_no_pass_env" "false")"

        local ssh_env="ADD_USER_${cur_index}_SSH_KEY"
        # shellcheck disable=SC2155
        local ssh_key="$(get_env_value_or_default "$ssh_env" "")"

        users_arr["$username"]="true"
        users_no_pass_arr["$username"]="$no_pass"
        users_passwords_arr["$username"]="$pass"
        users_sudo_arr["$username"]="$should_sudo"
        users_sudo_no_pass_arr["$username"]="$sudo_no_pass"
        users_keys_arr["$username"]="$ssh_key"

        ((cur_index++)) || true
    done

    echo_debug "Try to extract users from args..."
    local cur_user_add_arg=0
    while [[ $# -gt 0 ]]; do
        if [[ "${1-}" != "--add-user" ]]; then
            shift
            continue
        fi

        shift

        local arg_username=""
        local arg_no_pass="false"
        local arg_pass=""
        local arg_should_sudo="false"
        local arg_sudo_no_pass="false"
        local arg_ssh_key=""

        local arg="${1-}"
        while [[ "$arg" == "--" ]]; do
            shift
            case "$1" in
                "--name")
                    arg_username="${2-}"
                    shift
                    shift
                ;;

                "--sudo")
                    arg_should_sudo="$CONST_SHOULD_SUDO"
                    shift
                ;;

                "--sudo-no-pass")
                    arg_sudo_no_pass="$CONST_SUDO_NO_PASS"
                    shift
                ;;

                "--password")
                    arg_pass="${2-}"
                    shift
                    shift
                ;;

                "--remove-password")
                    arg_no_pass="$CONST_REMOVE_PASSWORD"
                    shift
                ;;

                "--ssh-pub-key")
                    arg_ssh_key="${2-}"
                    shift
                    shift
                ;;

                *)
                    phase_users_help
                    echo_error "Invalid argument for --add-user $1"
                    return 1
                ;;
            esac

            arg="${1-}"
        done

        if [ -z "$arg_username" ]; then
            echo_error "Username not found for $cur_user_add_arg --add-user argument"
            return 1
        fi

        if [[ "$arg_username" == "--" ]]; then
            echo_error "Username for $cur_user_add_arg --add-user argument is incorrect: --"
            return 1  
        fi

        if [[ -v users_arr["$arg_username"] ]]; then
            echo_error "$arg_username already present!"
            return 1
        fi

        if [[ "$arg_ssh_key" == "--" || "$arg_ssh_key" == "--"* ]]; then
            echo_error "ssh key path $arg_ssh_key for $cur_user_add_arg --add-user argument is incorrect: -- or start from --"
            return 1
        fi

        if [[ "$arg_pass" == "--" || "$arg_pass" == "--"* ]]; then
            echo_warn "User password for $cur_user_add_arg --add-user argument equal -- or start from --"
            if ! ask_user "It is correct password?" "$CONST_ASK_VAL"; then
                echo_error "Disallow continue with password"
                return 1
            fi
        fi

        users_arr["$arg_username"]="true"
        # shellcheck disable=SC2034
        users_no_pass_arr["$arg_username"]="$arg_no_pass"
        # shellcheck disable=SC2034
        users_passwords_arr["$arg_username"]="$arg_pass"
        # shellcheck disable=SC2034
        users_sudo_arr["$arg_username"]="$arg_should_sudo"
        # shellcheck disable=SC2034
        users_sudo_no_pass_arr["$arg_username"]="$arg_sudo_no_pass"
        # shellcheck disable=SC2034
        users_keys_arr["$arg_username"]="$arg_ssh_key"

        ((cur_user_add_arg++)) || true
    done

    return 0
}

# shellcheck disable=SC2329
function users_configuration_help() {
    echo -n "
    Add users
    Options:
      --add-user -- --name 'name' [-- --sudo | -- --password 'PASSWORD' | -- --remove-password -- | --ssh-pub-key PATH_OR_KEY]
        Provide user settings.
        Can be multiple time.
        Script parse every own sub arguments while get -- argument
        Sub args:
          --name            - name of user. required
          --sudo            - if passed add user to sudo group and sudoers.
          --sudo-no-pass    - if passed remove ask sudo password for user.
          --password        - if passed use PASSWORD as password. If not passed 
                              and not use --remove-password ask run passwd as not interactive
          --remove-password - if passed remove password for user.
          --ssh-pub-key     - path to ssh public key to add for user (should suffix .pub) for authorized keys file or key string
    You can use next envs for add users.
    every env should has prefix ADD_USER_\${INDEX}_ when INDEX index for user started from 0 
    Script can try to get env ADD_USER_\${INDEX}_NAME and if next index env is not found stop adding
    Envs:
      ADD_USER_\${INDEX}_NAME         - user name
      ADD_USER_\${INDEX}_SUDO         - if has '$CONST_SHOULD_SUDO' value add to sudo, otherwise not add 
      ADD_USER_\${INDEX}_SUDO_NO_PASS - if has '$CONST_SUDO_NO_PASS' value add to sudo, otherwise not add 
      ADD_USER_\${INDEX}_PASSWORD     - password for set
      ADD_USER_\${INDEX}_NO_PASSWORD  - if has '$CONST_REMOVE_PASSWORD' value - remove password
      ADD_USER_\${INDEX}_SSH_KEY      - path to ssh pub key (should suffix .pub) for authorized keys file or key string
"
}

# End lib-bash/src/include/20_base_users_02_extract_config.sh

# Start lib-bash/src/include/99_base_main.sh

function enter_in_screen() {
    local enable_screen="$CONST_SCREEN_SHOULD_REPLACED"
    local screen_records_dir=""
    local screen_sess_name=""

    if ! parse_screen_args "enable_screen" "screen_records_dir" "screen_sess_name" "$@"; then
        echo_error "Cannot parse screen arguments"
        return 1
    fi

    echo_debug "Screen enabled: $enable_screen"
    echo_debug "Screen record dir: $screen_records_dir"
    echo_debug "Screen session name prefix: $screen_sess_name"

     if [[ "$enable_screen" == "$CONST_SCREEN_SHOULD_REPLACED" ]]; then
        if ! screen_replace_run_with_screen "$enable_screen" "$screen_sess_name" "$screen_records_dir" "" "$@"; then
            echo_error "Cannot replace to run in screen"
            return 1
        fi
        return 0
    fi

    return 0
}

# shellcheck disable=SC2120
function usage() {
    local init_msg="Init ubuntu server."
    if [ -n "${INIT_MSG_HELP:-}" ]; then
        init_msg="$INIT_MSG_HELP"
    fi

    local only_phase_help=""
    if ! only_phase_help="$(extract_value_argument_no_validate "--__only_phase" "" "$@")"; then
        true
    fi

    local only_cmd_help=""
    if ! only_cmd_help="$(extract_value_argument_no_validate "--__only_cmd" "" "$@")"; then
        true
    fi

    function __print_phase_help() {
        local p="$1"
        
        local help_fun="phase_${p}_help"
        local disable_help_str=""
        if ! disable_help_str="$(phase_print_disable_help "$p")"; then
            echo_error "Cannot get disable help string for phase $p"
            exit 1
        fi

        if ! is_function_declared "$help_fun"; then
            echo_error "Help function not found for phase $p"
            exit 1
        fi

        echo ""
        echo -n "  Phase " 
        echo_yellow "$p"
        "$help_fun"
        echo ""
        echo "    $disable_help_str"
    }

    function __print_cmd_help() {
        local cm="$1"

        local cmd_help_fun="cmd_${cm}_help"
        if ! declare -F "$cmd_help_fun" > /dev/null; then
            echo_error "Help function not found for command $cm"
            exit 1
        fi
        echo ""
        echo -n "  Command " 
        echo_yellow "$cm"
        "$cmd_help_fun"
    }

    # shellcheck disable=SC2154
    echo "$init_msg"
    echo ""

    # shellcheck disable=SC2155
    # shellcheck disable=SC2034
    local script_name="$(get_original_script_name)"
    
    # shellcheck disable=SC2154
    echo "Usage: $script_name [ [global parameters] phase PHASE_FOR_RUN | [global parameters] cmd CMD_FOR_RUN] [args...]"
    echo ""

    # shellcheck disable=SC2155
    local help_about_help="$(echo_help_args_help)"
    help_about_help="$(trim_spaces_left "$help_about_help")"

    echo_green "Global parameters:"
    echo "    $help_about_help
  $(config_file_help)
  $(not_ask_help)
  $(log_settings_help)
  $(screen_args_help)
  $(tmp_dir_help)
"
    if ! str_empty "$only_phase_help"; then
        __print_phase_help "$only_phase_help"
        return 0
    fi

    if ! str_empty "$only_cmd_help"; then
        if [[ "${#COMMANDS_LIST[@]}" == "0" ]]; then
            echo_yellow "Not any commands found for run."
            return 0
        fi

        __print_cmd_help "$only_cmd_help"
        return 0
    fi

    echo_green "Phases."
    echo_green "If passed 'phase' as first arg and name of phase as second"
    echo_green "  only run only one phase."
    echo_green "Otherwise, run all phases. For disable some phase"
    echo_green "  you can use disable env variable (see phase params)."
    echo_yellow "If you run one phase pass global parameters before 'phase' argument or use envs."
    echo_green  "Phases for run in order:"

    for ph in "$@"; do
        __print_phase_help "$ph"
    done

    echo ""

    if [[ "${#COMMANDS_LIST[@]}" == "0" ]]; then
        echo_yellow "Not any commands found for run."
        return 0
    fi

    echo_green "Commands."
    echo_green "If passed 'cmd' as first argument and name as command as second will run command"
    echo_yellow "If you run cmd pass global parameters before 'cmd' argument or use envs."
    echo_green "Commands available:"

    for cm_h in "${COMMANDS_LIST[@]}"; do
        __print_cmd_help "$cm_h"
    done
}

# shellcheck disable=SC2329
function is_sort_is_gnu_sort() {
    if ! command -v sort > /dev/null; then
        echo_error "sort is not installed"
        return 1
    fi

    local out=""
    if ! out="$(sort --help)"; then
        echo_error "Cannot get help for sort for check it is GNU sort"
        return 1
    fi

    local gnu_pat="\\-h,"

    # shellcheck disable=SC2337
    if ! echo "$out" | grep -q "$gnu_pat"; then
        echo_error "Probably sort is not GNU sort."
        echo_error "Help not contains '$gnu_pat'. Help out:"
        echo "$out"
        return 1
    fi

    return 0
}

function check_binaries_for_main() {
    local -a funcs_to_check=(
        "is_sort_is_gnu_sort"
    )

    local -a errs=()
    
    for fn_c in "${funcs_to_check[@]}"; do
        if ! "$fn_c"; then
            errs+=("$fn_c")
        fi
    done

    if num_eq "${#errs[@]}" "0"; then
        return 0
    fi

    echo_error "Check binaries before run failed for:"
    for e_fn in "${errs[@]}"; do
        echo_error "  $e_fn"
    done

    return 1
}

function main() {
    if ! check_binaries_for_main; then
        return 1
    fi

    if ! parse_and_apply_config_file "$@"; then
        echo_error "Cannot apply config"
        return 1
    fi

    if ! is_help_flag_set "$@"; then
        if ! parse_and_apply_temp_dir_global_args "$@"; then
            echo_error "Cannot apply tmp dir settings"
            return 1
        fi
    fi

    if ! is_help_flag_set "$@"; then
        if ! parse_and_apply_log_settings "$@"; then
            echo_error "Cannot apply log settings"
            return 1
        fi
    fi

    if ! enter_in_screen "$@"; then
        echo_error "Cannot restart script"
        return 1
    fi

    print_debug_log_file

    local -a not_ordered_phases=()

    for pi in "${!PHASES_WITH_INDEX[@]}"; do
        if [ -z "$pi" ]; then
            echo_error "Got empty phase name!"
            return 1
        fi

        local phase_index="${PHASES_WITH_INDEX[$pi]}"
        local index_for_set=""
        if ! index_for_set="$(phase_change_order "$pi" "$phase_index")"; then
            return 1
        fi

        if [ -z "$index_for_set" ]; then
            echo_error "Empty index for phase '$pi'"
            return 1
        fi

        not_ordered_phases+=("${index_for_set}:${pi}")
    done

    local -a phases_sorted=()
    readarray -t phases_sorted < <(printf '%s\n' "${not_ordered_phases[@]}" | sort -V)

    local -a phases=()
    for ps in "${phases_sorted[@]}"; do
        local phase_to_add="${ps#*:}"
        local func_err=""
        if ! func_err="$(phase_run_func "$phase_to_add")"; then
            echo_error "$func_err"
            return 1
        fi 
        phases+=("$phase_to_add")
    done

    local help_passed="false"

    if is_help_flag_set "$@"; then
        help_passed="true"
    fi

    local not_ask=""
    not_ask="$(parse_not_ask "$@")" || true

    local disable_remove_conf_on_phase="false"
    if is_disable_remove_config_file "$@"; then
        disable_remove_conf_on_phase="true"
    fi

    local got_run_one_phase=""
    local got_run_cmd=""

    local -a args_to_pass=()

    while [[ $# -gt 0 ]]; do
        local got_arg="${1}"
        shift

        if [[ "$got_arg" == "phase" ]]; then
            got_run_one_phase="${1-}"
            if [ -z "$got_run_one_phase" ]; then
                usage "${phases[@]}"
                echo_error "Pass 'phase' arg without phase"
                return 1
            fi

            if ! is_dict_has_key "PHASES_WITH_INDEX" "$got_run_one_phase"; then
                usage "${phases[@]}"
                echo_error "Not found phase $got_run_one_phase"
                return 1
            fi

            shift

            args_to_pass=()
            continue
        elif [[ "$got_arg" == "cmd" ]]; then
            got_run_cmd="${1-}"
            if [ -z "$got_run_cmd" ]; then
                usage "${phases[@]}"
                echo_error "Pass 'cmd' arg without cmd name"
                return 1
            fi

            shift

            args_to_pass=()
            continue
        fi
        args_to_pass+=("$got_arg")
    done

    if [[ "$got_run_one_phase" != "" || "$got_run_cmd" != ""  ]]; then
        if [[ "$not_ask" == "$CONST_NOT_ASK_VAL" ]]; then
            args_to_pass+=("$CONST_NOT_ASK_ARG")
        fi
    fi

    if [[ "$got_run_cmd" != "" ]]; then
        if str_eq "$help_passed" "true"; then
            usage "--__only_cmd" "$got_run_cmd"
            return 0
        fi

        if ! run_passed_command "$got_run_cmd" "${args_to_pass[@]}"; then
            return 1
        fi

        return 0
    fi

    local -a phases_to_run=()

    if str_empty "$got_run_one_phase"; then
        if str_eq "$help_passed" "true"; then
            usage "${phases[@]}"
            return 0
        fi

        for pp in "${phases[@]}"; do
            if phase_is_not_disabled "$pp"; then
                phases_to_run+=("$pp")
            else
                echo_warn "Phase $pp is skipped!"
            fi
        done
    else
        if str_eq "$help_passed" "true"; then
            usage "--__only_phase" "$got_run_one_phase"
            return 0
        fi

        phases_to_run=("$got_run_one_phase")
        if str_eq "$disable_remove_conf_on_phase" "false"; then
            local remove_phase="remove_passed_config"
            if is_dict_has_key "PHASES_WITH_INDEX" "$remove_phase"; then
                phases_to_run+=("$remove_phase")
            fi
        fi
    fi

    if [[ "${#phases_to_run[@]}" == "0" ]]; then
        echo_error "No one phase to run found!"
        return 1
    fi

    # shellcheck disable=SC2155
    local old_hostname="$(get_hostname)"

    echo_info "Have next phases for run:"
    for ph_p in "${phases_to_run[@]}"; do
        echo_info "  $ph_p"
    done
    if ! ask_user "Start init '${old_hostname}'?" "$not_ask"; then
        echo_error "Disallow start!"
        return 1
    fi

    for ph in "${phases_to_run[@]}"; do
        local phase_run=""

        if ! phase_run="$(phase_run_func "$ph")"; then
            echo_error "$phase_run"
            return 1
        fi 

        echo ""
        echo_info "Run phase ${ph} with func '$phase_run'..."

        if ! "$phase_run" "${args_to_pass[@]}"; then
            echo_error "Phase $ph failed! Exit"
            return 1
        fi
        
        echo_info "Phase ${ph} succeeded!"
        echo ""
    done

    # shellcheck disable=SC2155
    local new_hostname="$(get_hostname)"

    echo_green "Init server $old_hostname done! New hostname: $new_hostname"
    return 0
}

# End lib-bash/src/include/99_base_main.sh

# Start vps-init/src/include/99_phase_base_docker_01_base.sh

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

# End vps-init/src/include/99_phase_base_docker_01_base.sh

# Start vps-init/src/include/99_phase_base_docker_02_daemon_conf.sh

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

# End vps-init/src/include/99_phase_base_docker_02_daemon_conf.sh

# Start vps-init/src/include/99_phase_base_docker_03_registry_proxy.sh

# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_DIR="/srv/docker-proxy"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_STORE_DIR="/srv/docker-proxy/store"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE="/srv/docker-proxy/.tmp-image.tar"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE="/srv/docker-proxy/image.tar"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT="/srv/docker-proxy/start.sh"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME="registry-proxy"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE="local/registry-proxy:pinned"
# nobody:nogroup UID:GID used by the registry proxy container.
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_RUN_AS="65534:65534"
# shellcheck disable=SC2034
CONST_DOCKER_REGISTRY_PROXY_MIRROR_PORT="5000"
CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL="http://127.0.0.1:${CONST_DOCKER_REGISTRY_PROXY_MIRROR_PORT}"

# Create registry proxy directories, secure the parent as root:root mode 700,
# and give the store directory nobody ownership with mode 700 for container writes.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Directory creation or permission update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_prepare_dirs() {
    if ! mkdir -p "$CONST_DOCKER_REGISTRY_PROXY_DIR"; then
        echo_error "Cannot create docker registry proxy directory '$CONST_DOCKER_REGISTRY_PROXY_DIR'"
        return 1
    fi

    if ! set_only_root_perm_for_path "$CONST_DOCKER_REGISTRY_PROXY_DIR"; then
        echo_error "Cannot set root:root mode 700 on docker registry proxy directory '$CONST_DOCKER_REGISTRY_PROXY_DIR'"
        return 1
    fi

    if ! mkdir -p "$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR"; then
        echo_error "Cannot create docker registry proxy store directory '$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR'"
        return 1
    fi

    if ! set_path_perm_with_owner "$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR" "700" "$CONST_DOCKER_REGISTRY_PROXY_RUN_AS"; then
        echo_error "Cannot set $CONST_DOCKER_REGISTRY_PROXY_RUN_AS mode 700 on docker registry proxy store directory '$CONST_DOCKER_REGISTRY_PROXY_STORE_DIR'"
        return 1
    fi

    return 0
}

# Write the executable registry proxy start script and set root:root mode 700.
#
#   Arguments:
#     $1 - Docker registry proxy username for upstream registry authentication.
#          Optional. Default: ""
#     $2 - Docker registry proxy token (password) for upstream registry authentication.
#          Optional. Default: ""
#     $3 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Username is set without token, or start script sync or permission update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_sync_start_script() {
    local proxy_username="${1:-}"
    local proxy_token="${2:-}"
    local not_ask="${3:-false}"

    if ! str_empty "$proxy_username" && str_empty "$proxy_token"; then
        echo_error "Docker registry proxy token is required when username is set"
        return 1
    fi

    local registry_proxy_username_env=""
    local registry_proxy_password_env=""
    if ! str_empty "$proxy_username" && ! str_empty "$proxy_token"; then
        local escaped_username=""
        local escaped_password=""
        printf -v escaped_username '%q' "$proxy_username"
        printf -v escaped_password '%q' "$proxy_token"
        registry_proxy_username_env="-e REGISTRY_PROXY_USERNAME=${escaped_username}"
        registry_proxy_password_env="-e REGISTRY_PROXY_PASSWORD=${escaped_password}"
    fi

    local script_content=""
    script_content="$(
        printf '%s%s\n\n%s%s\n\n' \
            '#!' '/usr/bin/env bash' \
            'se' 't -Eeuo pipefail'
        cat <<__DOCKER_REGISTRY_PROXY_START_SCRIPT__
image_file="$CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE"
image_tag="$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE"
container_name="$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME"

if [ -f "\$image_file" ] && ! docker image inspect "\$image_tag" >/dev/null 2>&1; then
  if ! docker load -i "\$image_file"; then
      echo "Cannot load image file \$image_file"
      exit 1
  fi
fi

if ! docker container inspect "\$container_name" >/dev/null 2>&1; then
  docker run -d \\
      --name "\$container_name" \\
      --restart=always \\
      --pull=never \\
      --user ${CONST_DOCKER_REGISTRY_PROXY_RUN_AS} \\
      -p 127.0.0.1:${CONST_DOCKER_REGISTRY_PROXY_MIRROR_PORT}:5000 \\
      -v ${CONST_DOCKER_REGISTRY_PROXY_STORE_DIR}:/var/lib/registry \\
      -e REGISTRY_PROXY_REMOTEURL=https://registry-1.docker.io \\
      -e REGISTRY_STORAGE_DELETE_ENABLED=true \\
      ${registry_proxy_username_env} \\
      ${registry_proxy_password_env} \\
      "\$image_tag"
  exit \$?
fi
__DOCKER_REGISTRY_PROXY_START_SCRIPT__
)"

    if ! sync_file_content "$script_content" "$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT" "Docker registry proxy start script" "$not_ask"; then
        echo_error "Cannot sync docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT'"
        return 1
    fi

    if ! set_path_perm_with_owner "$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT" "700" "root:root"; then
        echo_error "Cannot set root:root mode 700 on docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT'"
        return 1
    fi

    return 0
}

# Pull the requested registry image, save it, write the start script, and start the container.
# On pull failure logs a warning and skips proxy image/container changes without removing
# any existing container.
#
#   Arguments:
#     $1 - Upstream registry image such as registry:3.1.4.
#          Required.
#     $2 - Skip image pull/save. Pass "true" to skip image sync.
#          Optional. Default: "false"
#     $3 - Docker registry proxy username for upstream registry authentication.
#          Optional. Default: ""
#     $4 - Docker registry proxy token (password) for upstream registry authentication.
#          Optional. Default: ""
#     $5 - Value returned by parse_not_ask used by sync_file_content.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Proxy directories, image tar, start script, old container removal, or start failed.
# shellcheck disable=SC2329
function docker_registry_proxy_pull_and_install() {
    local source_image="${1:-}"
    local skip_sync_image="${2:-false}"
    local proxy_username="${3:-}"
    local proxy_token="${4:-}"
    local not_ask="${5:-false}"

    if str_empty "$source_image"; then
        echo_error "Docker registry proxy image tag is empty"
        return 1
    fi

    if ! docker_registry_proxy_prepare_dirs; then
        return 1
    fi

    if [[ "$skip_sync_image" != "true" ]]; then
        echo_info "Pull and save docker registry proxy image '$source_image'..."

        if ! docker_tag_and_save_image "$source_image" "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_FILE" "$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE" "$CONST_DOCKER_REGISTRY_PROXY_IMAGE_TMP_FILE"; then
            return 1
        fi
    fi

    if ! docker_registry_proxy_sync_start_script "$proxy_username" "$proxy_token" "$not_ask"; then
        return 1
    fi

    if docker_container_exists "$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME"; then
        echo_info "Remove existing docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME'..."
        if ! docker container rm -f "$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME"; then
            echo_error "Cannot remove existing docker registry proxy container '$CONST_DOCKER_REGISTRY_PROXY_CONTAINER_NAME'"
            return 1
        fi
    fi

    echo_info "Run docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT'..."
    if ! "$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT"; then
        echo_error "Docker registry proxy start script '$CONST_DOCKER_REGISTRY_PROXY_START_SCRIPT' failed"
        return 1
    fi

    return 0
}

# Apply registry proxy installation/update and docker daemon mirror configuration.
# Compares remote image config digest with the local pinned image to decide whether
# image pull/save is required. Only an exact configure value "true" enables the mirror;
# unset or any other value removes the proxy mirror from docker daemon config.
#
#   Arguments:
#     $1 - Upstream registry image tag; empty skips container management.
#          Optional. Default: ""
#     $2 - Configure flag value; exact "true" enables proxy mirror.
#          Optional. Default: "false"
#     $3 - Docker registry proxy username for upstream registry authentication.
#          Optional. Default: ""
#     $4 - Docker registry proxy token (password) for upstream registry authentication.
#          Optional. Default: ""
#     $5 - Value returned by parse_not_ask.
#          Optional. Default: "false"
#
#   Return errors:
#     1 - Username is set without token, or registry proxy installation/update or docker daemon config update failed.
# shellcheck disable=SC2329
function docker_registry_proxy_apply() {
    local proxy_tag="${1:-}"
    local configure="${2:-false}"
    local proxy_username="${3:-}"
    local proxy_token="${4:-}"
    local not_ask="${5:-false}"

    if ! str_empty "$proxy_username" && str_empty "$proxy_token"; then
        echo_error "Docker registry proxy token is required when username is set"
        return 1
    fi

    if str_empty "$proxy_tag"; then
        echo_info "Docker registry proxy tag is not set. Skip registry proxy setup"
    else
        echo_info "Docker registry proxy image tag '$proxy_tag' is set"

        local source_image="registry:${proxy_tag}"
        local skip_sync_image="false"

        if docker_check_image_sha_equal "$source_image" "$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE"; then
            echo_info "Docker registry proxy image '$source_image' already in sync with local '$CONST_DOCKER_REGISTRY_PROXY_PINNED_IMAGE'"
            echo_info "Sync start script and restart"
            skip_sync_image="true"
        else
            echo_info "Docker registry proxy image needs update to '$source_image'"
            skip_sync_image="false"
        fi

        if ! docker_registry_proxy_pull_and_install "$source_image" "$skip_sync_image" "$proxy_username" "$proxy_token" "$not_ask"; then
            echo_error "Cannot update docker registry proxy container"
            return 1
        fi
    fi

    if str_eq "$configure" "true"; then
        if ! docker_daemon_conf_ensure_proxy_mirror "$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL" "$not_ask"; then
            echo_error "Cannot configure docker daemon registry proxy mirror"
            return 1
        fi

        return 0
    fi

    if ! docker_daemon_conf_remove_proxy_mirror "$CONST_DOCKER_REGISTRY_PROXY_MIRROR_URL" "$not_ask"; then
        echo_error "Cannot remove docker daemon registry proxy mirror"
        return 1
    fi

    return 0
}

# End vps-init/src/include/99_phase_base_docker_03_registry_proxy.sh

# Start vps-init/src/include/99_phase_base_docker_04_api_proxy.sh

# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_BIN_NAME="docker-api-proxy"
# shellcheck disable=SC2034
CONST_DOCKER_API_PROXY_CONFIG_DIR="/etc/docker-api-proxy"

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
only configures the 'Checker' user ('healthChecker' role) with a placeholder token.
You must edit '/etc/docker-api-proxy/users.conf.yaml'
to set strong tokens (minimum 16 characters)
and add your own users/roles (such as 'composeDeployer' or 'root')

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

    local install_script="${extract_tmp_dir}/install.sh"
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
        if ! arch="$(get_system_arch)"; then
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

# End vps-init/src/include/99_phase_base_docker_04_api_proxy.sh

# Start vps-init/src/include/99_phase_base_sshd_01_base.sh

# shellcheck disable=SC2034
CONST_BASE_SSHD_CONFIG="/etc/ssh/sshd_config.d"
# shellcheck disable=SC2034
CONST_SSHD_FILE_CONF_PREFIX="99_z_"

# shellcheck disable=SC2034
CONST_SSHD_PRIVATE_SYSTEMD_SERVICE="ssh.service"

# shellcheck disable=SC2034
declare -A _SSH_SERVICE_NAME=()
# shellcheck disable=SC2034
_SSH_SERVICE_NAME["$CONST_SYS_SERVICE_ENGINE_SYSTEMD"]="$CONST_SSHD_PRIVATE_SYSTEMD_SERVICE"
# shellcheck disable=SC2034
_SSH_SERVICE_NAME["$CONST_SYS_SERVICE_ENGINE_INITD"]="sshd"

# shellcheck disable=SC2329
function sshd_get_conf_path() {
    local name="$1"

    echo -n "${CONST_BASE_SSHD_CONFIG}/${CONST_SSHD_FILE_CONF_PREFIX}${name}.conf" 
}

# shellcheck disable=SC2329
function sshd_full_path() {
    local full_p=""
    if ! full_p="$(which sshd)"; then
        echo_error "Cannot which sshd"
        return 1
    fi

    if [ -z "$full_p" ]; then
        echo_error "which sshd is empty"
        return 1
    fi

    echo -n "$full_p"
    return 0
}

# shellcheck disable=SC2329
function sshd_check_config() {
    local settings="${1:-}"

    local sshd_bin=""
    if ! sshd_bin="$(sshd_full_path)"; then
        echo_error "Cannot get full path of sshd"
        return 1
    fi

    if ! "$sshd_bin" -t; then
        echo_error "Test sshd config failed!"
        return 1 
    fi

    if str_empty "$settings"; then
        echo_info "SSHD config is valid!"
        return 0
    fi

    local -a __sshd_settings_for_check=()
    if ! split_by_new_line "__sshd_settings_for_check" "$settings" "trim_spaces"; then
        echo_error "Cannot verify that configuration is present in sshd config. Cannot split configuration for check"
        echo_error "$settings"
        return 1
    fi

    local conf_for_check=""
    if ! conf_for_check="$("$sshd_bin" -T)"; then
        echo_error "Cannot get sshd config from sshd!"
        return 1 
    fi

    local failed="false"

    for st_str in "${__sshd_settings_for_check[@]}"; do
        if str_empty "$st_str"; then
            continue
        fi

        st_str="$(str_lower "$st_str")"

        if ! grep -qi "$st_str" <<<"$conf_for_check"; then
            echo_error "Cannot found setting '$st_str' in sshd config!"
            failed="true"
        fi
    done


    if str_eq "$failed" "true"; then
        echo_error "^^Not found setting in sshd!"
        return 1
    fi

    echo_info "SSHD config is valid!"

    return 0
}

# shellcheck disable=SC2329
function sshd_restart() {
    local service_engine=""
    if ! service_engine="$(get_sys_service_engine)"; then
        echo_error "Cannot resolve system service engine"
        return 1
    fi

    local svc_name=""
    if [[ -v _SSH_SERVICE_NAME["$service_engine"] ]]; then
        svc_name="${_SSH_SERVICE_NAME["$service_engine"]}"
    else
        echo_error "Restart sshd service name not found for service engine '$service_engine'"
        return 1
    fi

    # no revert
    if ! restart_service_with_revert "$svc_name"; then
        echo_error "!!! SSHD was not restarted !!!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function sshd_remove_settings_from_not_own_config() {
    local settings_dict_name="$1"
    local dest_sett_file_dict="$2"
    local not_ask="${3:-false}"

    if ! is_dict_var "$settings_dict_name"; then
        echo_error "Setting dict name '$settings_dict_name' is not dict for sshd_remove_setting_from_not_own_config"
        return 1
    fi

    if ! is_dict_var "$dest_sett_file_dict"; then
        echo_error "Destination backup files dict '$dest_sett_file_dict' is not dict for sshd_remove_setting_from_not_own_config"
        return 1
    fi

    local failed="false"

    local -n __sshd_settings_dict_to_remove="$settings_dict_name"

    local -A sett_present_in=()
    # shellcheck disable=SC2044
    for conf_path in $(find "$CONST_BASE_SSHD_CONFIG" -name "*.conf"); do 
        if [ ! -s "$conf_path" ]; then
            continue
        fi
        
        local conf_file=""
        if ! conf_file="$(basename "$conf_path")"; then
            echo_error "Cannot get base name for ssd conf file '$conf_path'"
            return 1
        fi

        if [[ "$conf_file" == "$CONST_SSHD_FILE_CONF_PREFIX"* ]]; then
            echo_debug "Found own ssh config file '$conf_file'. Skip"
            continue
        fi

        local -A setts_to_remove=()

        for sett_name in "${!__sshd_settings_dict_to_remove[@]}"; do
            local grep_out=""
            if grep_out="$(grep -iP "^$sett_name" "$conf_path")"; then
                setts_to_remove["$sett_name"]="$grep_out"
            fi
        done

        if is_dict_has_len "setts_to_remove" "0"; then
            echo_debug "Not found any passed settings in config file '$conf_path'. Skip"
            continue
        fi

        echo_warn "Found setting next settings in non-own config file '$conf_path':"
        for sett_name_o in "${!setts_to_remove[@]}"; do
            echo "${setts_to_remove[$sett_name_o]}"
        done

        if ! ask_user "Backup file '$conf_file' and remove settings" "$not_ask"; then
            echo_error "Disallow remove sshd settings from '$conf_path'"
            failed="true"
            continue
        fi

        local bkp_file=""
        if ! bkp_file="$(tmp_backup_file "$conf_path" "sshd")"; then
            echo_error "Cannot backup sshd conf file '$conf_path'"
            failed="true"
            continue
        fi

        sett_present_in["$bkp_file"]="$conf_path"

        for sett_name_r in "${!setts_to_remove[@]}"; do
            if ! sed -i "/^$sett_name_r/Id" "$conf_path"; then
                echo_error "Cannot remove setting '$sett_name_r' from '$conf_path'"
                failed="true"
                continue
            fi
        done
    done

    if str_eq "$failed" "true"; then
        echo_error "Fail remove sshd setting '$sett_name'. Revert files"
        for src in "${!sett_present_in[@]}"; do
            echo_warn "Revert '$dest' from '$src'"
            local dest="${sett_present_in[$src]}"
            if ! mv "$src" "$dest"; then
                echo_error "Cannot revert '$dest' from '$src'"
            fi
        done

        return 1
    fi

    local -n __sshd_settings_bkps="$dest_sett_file_dict"

    for src_f in "${!sett_present_in[@]}"; do
        __sshd_settings_bkps["$src_f"]="${sett_present_in[$src_f]}"
    done

    return 0
}

# shellcheck disable=SC2329
function sshd_has_authorized_keys_for_non_rot_users() { 
    local auth_present=""
    # shellcheck disable=SC2044
    for auth_file in $(find /home -name "authorized_keys"); do 
        if [ -s "$auth_file" ]; then
            echo_info "Found not empty authorized_keys $auth_file"
            auth_present="true"
        fi 
    done

    if ! str_eq "$auth_present" "true"; then
        echo_error "Not found any non zero authorized_keys files"
        return 1
    fi

    return 0
}
# Extract the sshd version line from sshd version output.
# Writes the normalized version string to stdout without a trailing newline.
#
#   Arguments:
#     $1 - Raw sshd version output.
#          Required.
#
#   Return errors:
#     Always returns 0.
# shellcheck disable=SC2329
function __sshd_extract_version_from_output() {
    local raw_out="${1:-}"

    if str_empty "$raw_out"; then
        echo -n ""
        return 0
    fi

    local first_line="${raw_out%%$'\n'*}"
    first_line="$(trim_spaces "$first_line")"
    first_line="${first_line%%,*}"
    first_line="$(trim_spaces "$first_line")"

    echo -n "$first_line"
    return 0
}

# Get the version of the installed sshd binary.
# Writes the version string to stdout without a trailing newline.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Cannot get installed sshd path or version.
# shellcheck disable=SC2329
function get_installed_sshd_version() {
    local sshd_bin=""
    if ! sshd_bin="$(sshd_full_path)"; then
        echo_error "Cannot get installed sshd path"
        return 1
    fi

    local version_out=""
    version_out="$("$sshd_bin" -V 2>&1)" || true

    local sshd_version=""
    sshd_version="$(__sshd_extract_version_from_output "$version_out")"

    if str_empty "$sshd_version"; then
        echo_error "Cannot get installed sshd version"
        return 1
    fi

    echo -n "$sshd_version"
    return 0
}

# Get the version of the currently running sshd process.
# Executes the binary referenced by /proc/PID/exe to get the version of the
# process image before package upgrade replaced the binary on disk.
# Writes the version string to stdout without a trailing newline.
#
#   Arguments:
#     No arguments
#
#   Return errors:
#     1 - Running sshd process not found or its version cannot be resolved.
# shellcheck disable=SC2329
function get_running_sshd_version() {
    local ps_out=""
    if ! ps_out="$(ps -eo pid=,comm=)"; then
        echo_error "Cannot list processes for running sshd version"
        return 1
    fi

    local pids_raw=""
    if ! pids_raw="$(awk '$2 == "sshd" { print $1 }' <<< "$ps_out")"; then
        echo_error "Cannot parse sshd pids"
        return 1
    fi

    if str_empty "$pids_raw"; then
        echo_error "Running sshd process not found"
        return 1
    fi

    local pid=""
    while IFS= read -r pid; do
        if str_empty "$pid"; then
            continue
        fi

        local exe_path="/proc/${pid}/exe"
        if [ ! -e "$exe_path" ]; then
            continue
        fi

        local version_out=""
        version_out="$("$exe_path" -V 2>&1)" || true

        local sshd_version=""
        sshd_version="$(__sshd_extract_version_from_output "$version_out")"

        if [[ "$sshd_version" != OpenSSH* ]]; then
            continue
        fi

        echo -n "$sshd_version"
        return 0
    done <<< "$pids_raw"

    echo_error "Cannot get running sshd version"
    return 1
}

# End vps-init/src/include/99_phase_base_sshd_01_base.sh

# Start vps-init/src/include/99_phase_base_sshd_02_apply.sh

# shellcheck disable=SC2329
function sshd_revert_after_apply() {
    local move_dict="${1:-}"
    shift

    local has_error="false"

    if ! str_empty "$move_dict"; then
        if ! is_dict_var "$move_dict"; then
            echo_error "Revert files dict '$move_dict' is not dict!"
            return 1
        fi

        local -n __sshd_revert_move="$move_dict"

        for src in "${!__sshd_revert_move[@]}"; do 
            local dest="${__sshd_revert_move[$src]}"
            if str_empty "$src" || str_empty "$dest"; then
                echo_warn "Source '$src' or dest '$dest' file is empty. Skip revert it"
                continue
            fi

            echo_warn "Revert (move) old config from '$src' to '$dest'"
            if ! mv "$src" "$dest"; then
                has_error="true"
                echo_error "Cannot revert '$dest' from '$src'"
            fi
        done
    fi
    
    for rm_c in "$@"; do
        echo_warn "Remove config '$rm_c'"
        if ! rm -f "$rm_c"; then
            echo_error "Cannot remove config '$rm_c'"
            has_error="true"
        fi
    done

    if str_eq "$has_error" "true"; then
        echo_error "^^Some configs cannot reverted. Skip restart sshd"
        return 1
    fi

    if ! sshd_check_config; then
        echo_error "sshd config not valid after revert. Skip restart sshd"
        return 1
    fi

    echo_warn "Restart sshd after revert..."

    if ! sshd_restart; then
        echo_error "Cannot restart sshd"
        return 1
    fi

    echo_green "sshd restarted after revert"
    return 0
}

# shellcheck disable=SC2329
function sshd_restart_with_approve() {
    local action_name="${1:-}"
    local revert_with_move_dict="${2:-}"
    shift
    shift

    local -a __sshd_empty_restart_args=()

    local -a __sshd_restart_revert_args=(
        "$revert_with_move_dict"
    )

    for rm_c_r in "$@"; do
        __sshd_restart_revert_args+=("$rm_c_r")
    done

    local -a __ssh_restart_args=(
        # wait
        "$DEFAULT_LOST_CONNECTION_WAIT_SEC"
        "$action_name"
        # not new address here
        ""
        # restart action
        "sshd_restart"
        # restart args
        "__sshd_empty_restart_args"
        # revert func
        "sshd_revert_after_apply"
        # revert args
        "__sshd_restart_revert_args"
    )

    do_action_with_with_wait_to_continue "${__ssh_restart_args[@]}"
    return $?
}

# shellcheck disable=SC2329
function sshd_apply_setting_with_approve() {
    local action_name="$1"
    local verify_message="$2"
    local setting="$3"
    local conf_file="$4"
    local not_ask="${5:-false}"
    local move_older="${6:-}"

    local -A __sshd_to_move=()

    if ! str_empty "$move_older"; then
        if ! is_dict_var "$move_older"; then
            echo_error "Backup files dict name '$move_older' is not dict for action '$action_name'"
            return 1
        fi

        local -n __ssd_move_older_dict="$move_older"
        for src_m in "${!__ssd_move_older_dict[@]}"; do
            __sshd_to_move["$src_m"]="${__ssd_move_older_dict[$src_m]}"
        done
    fi

    local old_conf_file=""

    local -a __sshd_revert_args=(
        "__sshd_to_move" # dict to reverts
    )

    if [ -f "$conf_file" ]; then
        echo_info "Conf file for setting '$setting' already present. Save to temp file"
        if ! old_conf_file="$(tmp_backup_file "$conf_file" "sshd")"; then
            echo_error "Cannot backup sshd conf file '$conf_file' for action '$action_name'"
            return 1
        fi

        echo_info "Temp file for '$conf_file' is '$old_conf_file' for action '$action_name'"
        __sshd_to_move["$old_conf_file"]="$conf_file"
    else
        __sshd_revert_args+=("$conf_file") # config file not present, will remove in revert
    fi

    local ret_code_sync_file="0"

    if sync_file_content_with_diff_ret_code "$setting" "$conf_file" "Apply sshd setting '$action_name'" "$not_ask"; then
        echo_info "Setting for action '$action_name' in file '$conf_file' in sync"
        for rm_f in "${!__sshd_to_move[@]}"; do
            local kk="${__sshd_to_move[$rm_f]}"
            echo_info "Remove temp backup file '$rm_f' for config '$kk' for action '$action_name'"
            if ! rm -f "$rm_f"; then
                echo_warn "Temp file '$rm_f' for config '$kk' for action '$action_name' not removed!"
            fi 
        done
        return 0
    else
        ret_code_sync_file="$?"
        if num_eq "$ret_code_sync_file" "255"; then
            echo_error "Cannot sync config file '$conf_file' for action '$action_name'"
            if ! sshd_revert_after_apply "${__sshd_revert_args[@]}"; then
                echo_error "Cannot revert configs after fail sync for action '$action_name'!"
                return 1
            fi
        fi

        echo_info "sshd config '$conf_file' for action '$action_name' was changed. Try to apply:"
        echo_info "$setting"
    fi

    if ! set_only_root_perm_for_path "$conf_file"; then
        echo_error "Cannot set permission and change owner to root for config '$conf_file' for action '$action_name'"
        if ! sshd_revert_after_apply "${__sshd_revert_args[@]}"; then
            echo_error "Cannot revert configs after fail change permissions for action '$action_name'!"
            return 1
        fi
    fi

    echo_info "Check sshd config for action '$action_name'"

    if ! sshd_check_config; then
        echo_error "sshd config not valid for action '$action_name'. Settings":
        echo_error "$setting"
        if ! sshd_revert_after_apply "${__sshd_revert_args[@]}"; then
            echo_error "Cannot revert configs after check sshd config for action '$action_name'!"
            return 1
        fi
        return 1
    fi

    echo ""
    echo_warn "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    echo_warn "Try to restart sshd for action '$action_name'"
    if ! str_empty "$verify_message"; then
        echo_warn "Please check:"
        echo_warn "  $verify_message"
        echo_warn "before approve!"
    fi

    echo ""
    echo_warn "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    echo ""

    if ! sshd_restart_with_approve "$action_name" "${__sshd_revert_args[@]}"; then
        echo_error "Cannot apply setting for action '$action_name' with file '$conf_file'"
        return 1
    fi

    echo_info "Apply sshd setting '$action_name' done!"

    return 0
}

# shellcheck disable=SC2329
function sshd_apply_settings_with_check_not_own() {
    local action_name="$1"
    local verify_message="$2"
    local settings_dict_name="$3"
    local conf_file_name="$4"
    local not_ask="${5:-false}"

    if str_empty "$action_name"; then
        echo_error "Action name is empty for sshd_apply_settings_with_check_not_own"
        return 1
    fi

    if str_empty "$conf_file_name"; then
        echo_error "Conf file name is empty for action '$action_name'"
        return 1
    fi

    if ! is_dict_var "$settings_dict_name"; then
        echo_error "Settings dict name '$settings_dict_name' is not dict for '$action_name'"
        return 1
    fi

    if is_dict_has_len "$settings_dict_name" "0"; then
        echo_error "Settings dict '$settings_dict_name' is empty for '$action_name'"
        return 1
    fi

    local -n __sshd_settings_for_apply_dict="$settings_dict_name"
    local setting_to_set_str=""

    for sett_name_a in "${!__sshd_settings_for_apply_dict[@]}"; do
        local cur_sett_str="${sett_name_a} ${__sshd_settings_for_apply_dict[$sett_name_a]}"
        setting_to_set_str="$(append_str_with_new_line "$setting_to_set_str" "$cur_sett_str")"
    done

    if ! setting_to_set_str="$(awk -F\; '{print $1|"sort -u"}' <<<"$setting_to_set_str")"; then
        echo_error "Cannot sort settings for action '$action_name'"
        return 1
    fi

    local -A __sshd_apply_remove_bkp=()

    if ! sshd_remove_settings_from_not_own_config "$settings_dict_name" "__sshd_apply_remove_bkp" "$not_ask"; then
        echo_error "Cannot remove settings from not own configs for action '$action_name'"
        return 1
    fi

    # shellcheck disable=SC2155
    local conf_file="$(sshd_get_conf_path "$conf_file_name")"

    if ! sshd_apply_setting_with_approve "$action_name" "$verify_message" "$setting_to_set_str" "$conf_file" "$not_ask" "__sshd_apply_remove_bkp"; then
        echo_error "Cannot apply settings for action name '$action_name'"
        echo_error "$setting_to_set_str"
        return 1
    fi

    return 0
}

# End vps-init/src/include/99_phase_base_sshd_02_apply.sh

# Start vps-init/src/include/99_phase_base_sshd_03_systemd.sh

# shellcheck disable=SC2329
function sshd_fix_privilege_separation() {
    local not_ask="${1:-false}"

    local run_dir="/run/sshd"

    if ! mkdir -p "$run_dir"; then 
        echo_error "Cannot create $run_dir dir"
        return 1
    fi

    if ! chmod 0755 "$run_dir"; then
        echo_error "Cannot chmod $run_dir dir"
        return 1
    fi

    local tmpfiles_dir="/etc/tmpfiles.d"

    if ! mkdir -p "$tmpfiles_dir"; then 
        echo_error "Cannot create $tmpfiles_dir dir"
        return 1
    fi

    local tempfiles_conf_file="${tmpfiles_dir}/sshd.conf"

    local tempfiles_conf_content="d /run/sshd 0755 root root${CONST_NEW_LINE}"

    local ret_code_sync="0"
    if sync_file_content_with_diff_ret_code "$tempfiles_conf_content" "$tempfiles_conf_file" "sshd template files conf" "$not_ask"; then
        echo_debug "sshd template files conf '$tempfiles_conf_file' in sync"
        return 0
    else
        ret_code_sync="$?"
        if num_eq "$ret_code_sync" "255"; then
            echo_error "Cannot sync shd template files conf '$tempfiles_conf_file'"
            return 1
        fi
    fi

    echo_warn "Restart sshd after fix privilege separation..."

    # first arg nothing to move or remove
    if ! sshd_restart_with_approve "Fix privilege separation"; then
        echo_error "Cannot restart sshd after fix privilege separation"
        return 1
    fi

    echo_info "Verify sshd config after fix privilege separation..."
    
    if ! do_retry_func "5" "3" "Test sshd config after fix privilege separation" "sshd_check_config"; then
        echo_error "Test ssh config failed after fix privilege separation!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function sshd_disable_systemd_socket() {
    local not_ask="${1:-false}"

    if ! systemctl_is_enabled "$CONST_SSHD_PRIVATE_SYSTEMD_SERVICE"; then
        echo_info "Enable sshd service..."
        if ! systemctl_enable_service "$CONST_SSHD_PRIVATE_SYSTEMD_SERVICE"; then
            echo_error "Cannot enable $CONST_SSHD_PRIVATE_SYSTEMD_SERVICE"
            return 1
        fi

        echo_info "SSHD service enabled! Restart..."

        if ! sshd_restart; then
            return 1
        fi
    fi

    if ! disable_and_stop_services "ssh.socket"; then
        echo_error "Cannot stop systemd ssh socket"
        return 1
    fi

    echo_info "Create missing privilege separation directory..."
    if ! sshd_fix_privilege_separation "$not_ask"; then
        return 1 
    fi

    return 0
}

# End vps-init/src/include/99_phase_base_sshd_03_systemd.sh

# Start vps-init/src/include/99_phase_base_sshd_04_settings.sh

# shellcheck disable=SC2329
function sshd_apply_port() {
    local port="$1"
    local not_ask="${2-false}"

    if str_empty "$port"; then
        echo_warn "New port is not passed. Skip apply"
        echo_warn "If you need revert, please remove it manually"
        return 0
    fi

    if ! check_is_number_port "$port" > /dev/null; then
        echo_error "Invalid sshd port number '$port'"
        return 1
    fi

    local -A __sshd_port_dict=()
    __sshd_port_dict["Port"]="$port"

    if ! sshd_apply_settings_with_check_not_own "Apply sshd port" "ssh USER@HOST -p $port" "__sshd_port_dict" "port" "$not_ask"; then
        echo_error "Cannot apply sshd port '$port' setting"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function sshd_add_bind_address() {
    local listen_address="${1:-}"
    local port="${2:-}"
    local not_ask="${3-no}"

    if str_empty "$listen_address"; then
        return 0    
    fi

    # shellcheck disable=SC2155
    local listen_conf_path="$(sshd_get_conf_path "listen")"

    local listen_setting=""

    if [[ "$listen_address" == "0.0.0.0" || "$listen_address" == "::" ]]; then
        listen_setting="ListenAddress 0.0.0.0${CONST_NEW_LINE}ListenAddress ::${CONST_NEW_LINE}"
    elif [[ -f "$listen_conf_path" ]]; then
        if ! listen_setting="$(cat "$listen_conf_path")"; then
            echo_error "Cannot cat '$listen_conf_path'"
            return 1
        fi

        if grep -q "ListenAddress 0.0.0.0" <<<"$listen_setting"; then
            listen_setting=""
        fi 
        
        if grep -q "$listen_address" <<<"$listen_setting"; then
            echo_info "$listen_address' already exists in '$listen_conf_path'. Skip:"
            echo_info "$listen_setting"
            return 0
        else
            listen_setting="${listen_setting}${CONST_NEW_LINE}ListenAddress ${listen_address}${CONST_NEW_LINE}"
        fi
    else
        listen_setting="ListenAddress ${listen_address}${CONST_NEW_LINE}"
    fi

    if [ -z "$listen_setting" ]; then
        echo_error "Listen settings is empty"
        return 1
    fi

    local listen_setting_to_set=""
    if ! listen_setting_to_set="$(awk -F\; '{print $1|"sort -u"}' <<<"$listen_setting")"; then
        echo_error "Cannot sort listen settings"
        return 1
    fi

    if [ -z "$listen_setting_to_set" ]; then
        echo_error "Listen settings is empty after sort"
        return 1
    fi

    if ! sshd_apply_setting_with_approve "Listen address" "SSH available?" "$listen_setting_to_set" "$listen_conf_path" "$not_ask"; then
        echo_error "Cannot apply sshd listing setting:${CONST_NEW_LINE}${listen_setting_to_set}"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function sshd_apply_disable_root_login() {
    local not_ask="${1-false}"
   
    local -A __sshd_disable_root_dict=()
    __sshd_disable_root_dict["PermitRootLogin"]="no"

    if ! sshd_apply_settings_with_check_not_own "Disable login via root user" "ssh not available with root" "__sshd_disable_root_dict" "disable_root" "$not_ask"; then
        echo_error "Cannot disable login via root user"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function sshd_apply_disable_password_login() {
    local not_ask="${1-false}"

    local -A __sshd_disable_password_dict=()
    __sshd_disable_password_dict["PasswordAuthentication"]="no"

    local verify_msg="ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no YOUR_USER@HOST"

    if ! sshd_apply_settings_with_check_not_own "Disable login with password" "$verify_msg" "__sshd_disable_password_dict" "disable_pass_auth" "$not_ask"; then
        echo_error "Cannot disable login with password"
        return 1
    fi

    return 0
}

# End vps-init/src/include/99_phase_base_sshd_04_settings.sh

# Start vps-init/src/include/cmd_01_gitlab_register.sh

COMMANDS_LIST+=("gitlab_register_runner")

CONST_GITLAB_SERVICE_NAME="gitlab-runner.service"

# shellcheck disable=SC2329
function cmd_gitlab_register_runner_run() {
    if ! command -v gitlab-runner &> /dev/null; then
        echo_error "gitlab runner is not installed!"
        echo_error "Please init server or install with --phase gitlab first."
        return 1
    fi

    if ! systemctl is-active "$CONST_GITLAB_SERVICE_NAME"; then
        echo_error "gitlab runner service is not active!"
        echo_error "Please init server or install with --phase gitlab first."
        return 1
    fi

    local runner_config=""

    if ! runner_config="$(extract_value_argument "--gitlab-runner-config" "GITLAB_RUNNER_CONFIG" "validate_arg_not_empty_file_optional" "$@")"; then
        echo_error "Gitlab runner config"
        return 1
    fi

    if ! str_empty "$runner_config"; then
        echo_info "Load runner config $runner_config"
        # shellcheck disable=SC1090
        set -a && source "$runner_config" && set +a
    fi

    local errors=""

    if [ -z "$GITLAB_RUNNER_URL" ]; then 
        errors="${errors} GITLAB_RUNNER_URL not provided in config"
    fi

    if [ -z "$GITLAB_RUNNER_TOKEN" ]; then 
        errors="${errors} GITLAB_RUNNER_TOKEN not provided in config"
    fi

    if [ -z "$GITLAB_RUNNER_DESC" ]; then 
        errors="${errors} GITLAB_RUNNER_DESC not provided in config"
    fi

    if [ -n "$errors" ]; then
        echo_error "$errors"
        return 1
    fi

    local executor="shell"
    if [ -n "${GITLAB_RUNNER_EXECUTOR-}" ]; then 
        executor="${GITLAB_RUNNER_EXECUTOR}"
    fi

    local runners=""
    if ! runners="$(gitlab-runner list -c /etc/gitlab-runner/config.toml)"; then
        echo_error "Cannot list runners!"
        return 1
    fi

    local runner_name="$GITLAB_RUNNER_DESC"

    if grep -q "$runner_name" <<<"$runners"; then
        echo_info "Runner $runner_name already registered!"
        return 0
    fi

    local register_args=(
        "--non-interactive"
        "--url" 
        "$GITLAB_RUNNER_URL"
        "--token" 
        "$GITLAB_RUNNER_TOKEN"
        "--description" 
        "$runner_name"
        "--executor" 
        "$executor"
    )

    if ! gitlab-runner register "${register_args[@]}"; then
        echo_error "Cannot register runner ${runner_name}!"
        return 1
    fi
    
    echo_info "Runner ${runner_name} registered!"
}

# shellcheck disable=SC2329
function cmd_gitlab_register_runner_help() {
    echo -n "
    Register gitlab runner.
    Options:
      --gitlab-runner-config PATH
         Path to configuration to register runner.
         Should be sh script with export next variables:
           GITLAB_RUNNER_URL       - url to register gitlab runner.
           GITLAB_RUNNER_TOKEN     - token to register runner
           GITLAB_RUNNER_DESC      - name or description of new runner
           GITLAB_RUNNER_EXECUTOR  - executor of runner. Default shell
         All parameters is required.
         Can be provided with env GITLAB_RUNNER_CONFIG
    Also you can provide envs without config.
"
}

# End vps-init/src/include/cmd_01_gitlab_register.sh

# Start vps-init/src/include/cmd_02_virtualbox_init_vm.sh

COMMANDS_LIST+=("virtualbox_init_vm")

# shellcheck disable=SC2329
function virtualbox_extract_not_quoted_value() { 
    local input="$1"

    if [ -z "$input" ]; then
        echo -n ""
        return 0
    fi

    local -a val_parts=()

    IFS="=" read -ra val_parts <<<"$input"

    if [[ "${#val_parts[@]}" != "2" ]]; then
        echo_error "incorrect input key/val $raw_key_val Have no 2 parts"
        return 1
    fi

    local res="${val_parts[1]#\"}"
    res="${res%\"}"

    echo -n "$res"
    return 0
}

# shellcheck disable=SC2329
function virtualbox_extract_value_for_key_human() { 
    local raw_out="$1"
    local key="$2"
    local can_not_found="${3-false}"

    local raw_key_val=""
    if ! raw_key_val="$(grep --color=never "$key:" <<<"$raw_out")"; then
        if [[ "$can_not_found" == "true" ]]; then
            echo -n ""
            return 0
        fi
        echo_error "Cannot extract $key"
        return 1
    fi

    local -a val_parts=()

    IFS=":" read -ra val_parts <<<"$raw_key_val"

    if [[ "${#val_parts[@]}" != "2" ]]; then
        echo_error "incorrect input key/val $raw_key_val Have no 2 parts"
        return 1
    fi

    echo -n "$(trim_spaces_left "${val_parts[1]}")"
    return 0
}

# shellcheck disable=SC2329
function virtualbox_extract_value_for_key() { 
    local raw_out="$1"
    local key="$2"
    local can_not_found="${3-false}"

    local raw_key_val=""
    if ! raw_key_val="$(grep --color=never "$key=" <<<"$raw_out")"; then
        if [[ "$can_not_found" == "true" ]]; then
            echo -n ""
            return 0
        fi
        echo_error "Cannot extract $key"
        return 1
    fi

    local res=""

    if ! res="$(virtualbox_extract_not_quoted_value "$raw_key_val")"; then
        echo_error "Cannot extract value for key ${key}: $res"
        return 1
    fi

    echo -n "$res"
    return 0
}

# shellcheck disable=SC2329
function virtualbox_extract_mac_address() { 
    local raw_out="$1"
    local index="$2"

    local key="macaddress${index}"

    local mac=""
    if ! mac="$(virtualbox_extract_value_for_key "$raw_out" "$key")"; then
        echo_error "Cannot extract mac-address for $key: $mac"
        return 1
    fi

    echo -n "$mac"
    return 0
}

# shellcheck disable=SC2329
function validate_arg_octet() {
    local val="$1"
    local passed="$2"

    if [[ "$passed" == "$CONST_ARG_NOT_PASSED" ]]; then
        echo "Arg not passed"
        return 1
    fi

    if [ -z "$val" ]; then
        echo "Empty arg val"
        return 1 
    fi

    if (( "$val" > 1 && "$val" < 254 )); then
        echo -n "$val"
        return 0
    fi

    echo "$val should be octet from 2 to 253"
    return 1
}

# shellcheck disable=SC2329
function virtualbox_extract_host_iface() {
    local user_passed_ip="${1-}"
    local passed_iface="${2-}"
    local raw_out=""

    if ! raw_out="$(vboxmanage list hostonlyifs)"; then
        echo_error "Cannot get list hostonlyifs"
        return 1
    fi

    if [ -z "$raw_out" ]; then 
        echo_error "Hostonly adapters not found!"
        return 1
    fi

    raw_out="${raw_out//$'\n\n'/$'\1'}"

    local -a ifaces_raw_list=()
    IFS=$'\1' read -r -d '' -a ifaces_raw_list <<< "$raw_out"

    local -A ifaces=()
    local single_iface_name=""

    for iface_raw in "${ifaces_raw_list[@]}"; do
        if [ -z "$iface_raw" ]; then
            continue
        fi

        local name=""
        if ! name="$(virtualbox_extract_value_for_key_human "$iface_raw" "Name")"; then
            echo_error "Cannot extract hostonly interface name from $iface_raw :: $name"
            return 1
        fi

        local address=""
        if ! address="$(virtualbox_extract_value_for_key_human "$iface_raw" "IPAddress")"; then
            echo_error "Cannot extract hostonly interface name from $iface_raw :: $address"
            return 1
        fi

        single_iface_name="$name"

        ifaces["$name"]="$address"
    done

    local choiced_iface=""

    if [ -z "$passed_iface" ]; then
        case "${#ifaces[@]}" in
            "0")
                echo_error "Not found any hostonly interfaces"
                return 1
            ;;
            "1")
                choiced_iface="$single_iface_name"
                echo_info "Found single hostonly interface $choiced_iface with address ${ifaces[$choiced_iface]}" >&2
            ;;
            *)
                local -a indexes=()
                local cur_index=0
                local -A index_to_name=()
                for iface_name in "${!ifaces[@]}"; do
                    indexes+=("$cur_index")
                    index_to_name["$cur_index"]="$iface_name"
                    echo_info "[$cur_index] Found interface $iface_name with address ${ifaces[$iface_name]}" >&2
                    ((cur_index++)) || true
                done

                local choiced_index="-1"
                if ! choiced_index="$(ask_user_choice "Enter interface number to attach" "${indexes[@]}")"; then
                    echo_error "Interface not choiced: $choiced_index"
                    return 1
                fi
                choiced_iface="${index_to_name[$choiced_index]}"
            ;;
        esac
    else
        if ! [[ -v ifaces["$passed_iface"] ]]; then
            echo_error "Not found interface $passed_iface"
            return 1
        fi
        choiced_iface="$passed_iface"
    fi

    local iface_address="${ifaces[$choiced_iface]}"

    local choiced_ip="$user_passed_ip"

    local -a gw_ip_parts=()
    IFS="." read -ra gw_ip_parts <<< "$iface_address"

    if [ -z "$choiced_ip" ]; then
        local octet=""
        if ! octet="$(ask_user_raw "Enter last octet number to assign address" "validate_arg_octet")"; then
            echo_error "Invalid input octet: $octet"
            return 1
        fi

        choiced_ip="${gw_ip_parts[0]}.${gw_ip_parts[1]}.${gw_ip_parts[2]}.$octet"
    else
        local -a choiced_ip_parts=()
        IFS="." read -ra choiced_ip_parts <<< "$choiced_ip"
        unset 'choiced_ip_parts[-1]'
        unset 'gw_ip_parts[-1]'
        if [[ "${gw_ip_parts[*]}" != "${choiced_ip_parts[*]}" ]]; then
            echo_error "Input IP $choiced_ip not in hostonly gw net $iface_address"
            return 1
        fi
    fi

    echo ""
    echo "Output;${choiced_iface};$choiced_ip"
    return 0
}

# shellcheck disable=SC2329
function virtualbox_get_vm_info_json() {
    local vm_name="$1"
    local raw_out=""

    if ! raw_out="$(vboxmanage showvminfo "$vm_name" --machinereadable)"; then
        echo_error "Cannot get info for vm $vm_name"
        return 1
    fi

    local nics_index=1

    local res_json='
{
    "ifaces": {},
    "opticals": []
}'

    local nat_consumed=""
    local host_consumed=""

    while true; do
        local cur_nic_index="$nics_index"
        ((nics_index++)) || true

        local nic_type_raw=""
        if ! nic_type_raw="$(grep --color=never "nic${cur_nic_index}=" <<<"$raw_out")"; then
            break
        fi

        local nic_type=""

        if ! nic_type="$(virtualbox_extract_not_quoted_value "$nic_type_raw")"; then
            echo_error "Cannot to extract nic type for index $cur_nic_index: $nic_type"
            return 1
        fi

        case "$nic_type" in
            "nat")
                if [[ "$nat_consumed" == "true" ]]; then
                    echo_error "NAT interface already consumed"
                    echo_error "$res_json"
                    return 1
                fi
                local mac=""
                if ! mac="$(virtualbox_extract_mac_address "$raw_out" "$cur_nic_index")"; then
                    echo_error "$mac"
                    return
                fi
                local nat_json=".ifaces += {\"nat\":{\"mac\":\"$mac\",\"indx\":\"$cur_nic_index\"}}"
                if ! res_json="$(jq "$nat_json" <<<"$res_json")"; then
                    echo_error "Cannot append nat iface"
                    return 1
                fi
                nat_consumed="true"
            ;;

            "hostonly")
                if [[ "$host_consumed" == "true" ]]; then
                    echo_error "Hostonly interface already consumed"
                    echo_error "$res_json"
                    return 1
                fi

                local mac=""
                if ! mac="$(virtualbox_extract_mac_address "$raw_out" "$cur_nic_index")"; then
                    echo_error "$mac"
                    return
                fi

                local adapter=""
                if ! adapter="$(virtualbox_extract_value_for_key "$raw_out" "hostonlyadapter${cur_nic_index}")"; then
                    echo_error "Cannot extract hostonly adapter: $adapter"
                    return 1
                fi
                

                local host_json=".ifaces += {\"host\":{\"mac\":\"$mac\",\"adapter\":\"$adapter\",\"indx\":\"$cur_nic_index\"}}"
                if ! res_json="$(jq "$host_json" <<<"$res_json")"; then
                    echo_error "Cannot append hostonly iface"
                    return 1
                fi
                host_consumed="true"
            ;;
            *)
                continue
            ;;
        esac
    done

    local ides_index=0
    local -a opticals=()
    while true; do
        local cur_ide_index="$ides_index"
        ((ides_index++)) || true

        local minor=0

        local ide_type=""
        if ! ide_type="$(virtualbox_extract_value_for_key "$raw_out" "\"IDE-${cur_ide_index}-${minor}\"" "true")"; then
            echo_error "Cannot extract IDE-${cur_ide_index}-${minor} : $ide_type"
            return 1
        fi

        if [ -z "$ide_type" ]; then
            break
        fi

        if [ "$ide_type" != "none" ]; then
            opticals+=("${cur_ide_index}-${minor}")
        fi

        while true; do
            ((minor++)) || true
            local ide_major=""
            if ! ide_major="$(virtualbox_extract_value_for_key "$raw_out" "\"IDE-${cur_ide_index}-${minor}\"" "true")"; then
                echo_error "Cannot extract IDE-${cur_ide_index}-${minor}: $ide_major"
                return 1
            fi
            
            if [ -z "$ide_major" ]; then
                break
            fi

            if [ "$ide_major" != "none" ]; then
                opticals+=("${cur_ide_index}-${minor}")
            fi
        done
    done

    for opt in "${opticals[@]}"; do
        local opt_json=".opticals += [\"$opt\"]"
        if ! res_json="$(jq "$opt_json" <<<"$res_json")"; then
            echo_error "Cannot append optical $opt"
            return 1
        fi
    done

    echo -n "$res_json"
    return 0
}

# shellcheck disable=SC2329
function virtualbox_vm_is_running() {
    local vm_name="${1}"

    local all_vms=""
    if ! all_vms="$(vboxmanage list runningvms)"; then
        echo_error "Cannot get list running vms!"
        return 1
    fi

    if grep "$vm_name" <<<"$all_vms"; then
        return 0
    fi

    return 1
}

# shellcheck disable=SC2329
function virtualbox_stop_vm() {
    local vm_name="$1"

    if ! virtualbox_vm_is_running "$vm_name"; then
        return 0
    fi

    if ! vboxmanage controlvm "$vm_name" poweroff; then
        echo_error "Cannot stop vm $vm_name"
        return 1 
    fi

    local attempts=5

    for i in $(seq 1 "$attempts"); do
        if virtualbox_vm_is_running "$vm_name"; then
            echo_warn "Waiting 5 seconds to stop vm $vm_name Attempt $i"
            sleep 5 
            continue
        fi
        return 0
    done

    if ! virtualbox_vm_is_running "$vm_name"; then
        return 0
    fi

    echo_error "Vm $vm_name is not stopped after $attempts attempts"
    return 1
}

# shellcheck disable=SC2329
function virtualbox_start_vm() {
    local vm_name="$1"

    if virtualbox_vm_is_running "$vm_name"; then
        return 0
    fi

    local attempts=5

    for i in $(seq 1 "$attempts"); do
        if ! vboxmanage startvm "$vm_name"; then
            echo_warn "Waiting 5 seconds to start vm $vm_name Attempt $1"
            sleep 5
            continue
        fi

        return 0 
    done

    if vboxmanage startvm "$vm_name"; then
        return 0
    fi

    echo_error "Vm $vm_name is not started after $attempts attempts"
    return 1
}

# shellcheck disable=SC2329
function virtualbox_prepare_viso() {
    local vm_name="$1"
    local nat_mac="$2"
    local static_mac="$3"
    local ip_static="$4"
    local ssh_key="${5-}"

    local vm_name_sum=""
    if ! vm_name_sum=$(sha256sum <<<"$vm_name"); then
        echo_error "Cannot calculate sum from vm"
        return 1
    fi

    if ! vm_name_sum=$(cut -c 1-12 <<<"$vm_name_sum"); then
        echo_error "Cannot trim sum for vm"
        return 1
    fi

    local vm_dir="virtualbox/${vm_name_sum}"

    if ! mkdir -p "$vm_dir"; then
        echo_error "Cannot create tmp dir for vm $vm_name $vm_dir"
        return 1
    fi

    local bundle_file="${vm_dir}/init_bundle.sh"

    local -a files_to_viso=()

    # shellcheck disable=SC2154
    if ! cp "$CONST_SCRIPT_NAME" "$bundle_file"; then
        echo_error "Cannot copy init script $CONST_SCRIPT_NAME to $vm_dir"
        return 1
    fi

    files_to_viso+=("$bundle_file")

    local auth_keys_file="${vm_dir}/authorized_keys"

    if [ -n "$ssh_key" ] && [ -s "$ssh_key" ]; then
        if ! cp "$ssh_key" "$auth_keys_file"; then
            echo_error "Cannot copy ssh key $ssh_key to $vm_dir"
            return 1
        fi
    else
        echo -n "" > "$auth_keys_file"
    fi

    files_to_viso+=("$auth_keys_file")

    local vm_name_file="${vm_dir}/vmname.txt"

    echo "$vm_name" > "$vm_name_file"

    files_to_viso+=("$vm_name_file")

    local init_file="${vm_dir}/init.sh"

    write_shebang_header "$init_file"

    cat <<EOF >> "$init_file"
run_dir=\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" &> /dev/null && pwd)
run_dir="\$(realpath "\$run_dir")"

bundle_file="\${run_dir}/init_bundle.sh"

"\$bundle_file" cmd virtualbox_init_vm_itself \\
  --virtualbox-nat-mac "$nat_mac" \\
  --virtualbox-static-mac "$static_mac" \\
  --virtualbox-static-ip "$ip_static" \\
  --virtualbox-ssh-key "\${run_dir}/authorized_keys" \\
  --virtualbox-sudo-no-password

if [[ \$? != "0" ]]; then
    echo "Failed!"
    exit 1
fi

echo "Success"
exit 0

EOF
    files_to_viso+=("$init_file")

    if ! chmod 755 "${vm_dir}/init.sh"; then
        echo_error "Cannot chmod ${vm_dir}/init.sh"
        return 1
    fi

    local viso_file="${vm_dir}/image.viso"

    local -a create_args=(
        "--name-setup" 
        "iso"
        "--iprt-iso-maker-file-marker-bourne-sh=$(uuidgen)"
        "--strict-attribs"
        "--volid=initvm"
        "-o"
        "$viso_file"
    )

    for v_file in "${files_to_viso[@]}"; do
        local base=""
        if ! base="$(basename "$v_file")"; then
            echo_error "Cannot get base for $v_file"
            return 1
        fi
        create_args+=("/${base}=${v_file}")
    done

    if ! vbox-img createiso "${create_args[@]}" >&2; then
        echo_error "Cannot create viso $viso_file"
        return 1 
    fi

    if ! viso_file="$(realpath "$viso_file")"; then
        echo_error "Cannot get real path for $viso_file"
        return 1
    fi

    echo -n "$viso_file"
    return 0
}

# shellcheck disable=SC2329
function virtualbox_unmount_opticals() {
    local vm_name="$1"

    shift

    if [[ "$#" == 0 ]]; then
        echo_info "Nothing to unmount"
        return 0 
    fi

    for opt in "$@"; do
        local -a opt_dev=()
        IFS="-" read -ra opt_dev <<<"$opt"
        if [[ "${#opt_dev[@]}" != "2" ]]; then
            echo_error "Failed to parse optical $opt Should have 0-0 for example"
            return 1
        fi


        local port="${opt_dev[0]}"
        local device="${opt_dev[1]}"

        echo_info "Unmount IDE on $vm_name port $port device $device"

        if ! vboxmanage storageattach "$vm_name" --storagectl "IDE" --port "$port" --device "$device" --type dvddrive --medium none; then
            echo_error "Failed to unmount optical $opt"
            return 1
        fi
    done

    return 0
}


# shellcheck disable=SC2329
function virtualbox_unmount_cleanup_after_init() {
    local vm_name="$1"
    local viso_file="$2"

    local viso_real=""
    if ! viso_real="$(realpath "$viso_file")"; then
        echo_error "Cannot real path for $viso_file"
        return 1
    fi

    local cleanup_dir=""
    if ! cleanup_dir="$(dirname "$viso_real")"; then
        echo_error "Cannot get cleanup dir from $viso_real"
        return 1
    fi

    echo_info "Stop vm to unmount init opticals..."
    if ! virtualbox_stop_vm "$vm_name"; then
        echo_error "Failed to stop vm?"
    fi

    local vm_info_json=""

    if ! vm_info_json="$(virtualbox_get_vm_info_json "$vm_name")"; then
        echo_error "Cannot get vm info: $vm_info_json"
        return 1
    fi

    local opticals_str=""
    if ! opticals_str="$(jq_get_key_or_empty "$vm_info_json" '.opticals | join(";")' "false")"; then
        echo_error "Cannot get opticals from vm info"
        return 1
    fi

    local -a opticals_to_unmount=()
    IFS=";" read -ra opticals_to_unmount <<< "$opticals_str"

    echo_info "Unmount init opticals..."

    if ! virtualbox_unmount_opticals "$vm_name" "${opticals_to_unmount[@]}"; then
        return 1
    fi

    if ask_user "Do you want to remove dir $cleanup_dir"; then
        if ! rm -rfv "$cleanup_dir"; then
            echo_error "Dir $cleanup_dir not removed!"
            return 1
        fi
    else
        echo_warn "Disallow remove dir $cleanup_dir"
    fi

    echo_info "Start vm..."

    if ! virtualbox_start_vm "$vm_name"; then
        echo_error "Vm not started!"
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function virtualbox_mount_opticals() {
    local vm_name="$1"

    shift

    if [[ "$#" == 0 ]]; then
        echo_error "Nothing to mount"
        return 1 
    fi

    if [ "$#" -gt  4 ]; then
        echo_error "To many mounts should be <= 4"
        return 1 
    fi

    local port=0
    local device=0

    for iso in "$@"; do
        echo_info "Mount $iso to $vm_name port $port device $device"
        if ! vboxmanage storageattach "$vm_name" --storagectl "IDE" --port "$port" --device "$device" --type dvddrive --medium "$iso"; then
            echo_error "Failed mount $iso to $vm_name port $port device $device"
            return 1
        fi

        ((port++)) || true
        ((device++)) || true

        if ((device > 1)); then
            device=0
        fi
    done

    return 0
}

# shellcheck disable=SC2329
function cmd_virtualbox_init_vm_run() {
    if ! command -v vboxmanage &> /dev/null; then
        echo_error "vboxmanage executable not found!"
        echo_error "Probably you run virtualbox_init_vm command inside vm"
        echo_error "If you want to init vm from vm, use virtualbox_init_vm_itself"
        return 1
    fi 
    
    if ! command -v jq &> /dev/null; then
        echo_error "virtualbox_init_vm command require jq"
        echo_error "Please install jq"
        return 1
    fi

    local vm_name=""
    if ! vm_name="$(extract_value_argument "--virtualbox-vm-name" "VIRTUALBOX_VM_NAME" "validate_arg_not_empty" "$@")"; then
        echo_error "Vm name not passed: $vm_name"
        return 1
    fi

    local attach_address=""
    if ! attach_address="$(extract_value_argument_no_validate "--virtualbox-attach-address" "VIRTUALBOX_ATTACH_ADDRESS" "$@")"; then
        echo_error "Attach address incorrect: $attach_address"
        return 1
    fi

    local ssh_key_file=""
    if ! ssh_key_file="$(extract_value_argument_no_validate "--virtualbox-ssh-key" "VIRTUALBOX_SSH_KEY" "$@")"; then
        echo_error "SSH key file incorrect: $ssh_key_file"
        return 1
    fi

    local skip_vsio=""
    if arg_flag_is_set "--virtualbox-skip-prepare-init-iso" "VIRTUALBOX_SKIP_PREPARE_INIT_ISO" "$@"; then
        skip_vsio="true"
    fi

    if [ -z "$skip_vsio" ]; then
        if ! command -v vbox-img &> /dev/null; then
            echo_error "vbox-img executable not found!"
            echo_error "Probably you run virtualbox_init_vm command inside vm"
            echo_error "If you want to init vm from vm, use virtualbox_init_vm_itself"
            return 1
        fi
    fi

    if [ -n "$attach_address" ]; then
        if ! attach_address="$(validate_arg_ipv4 "$attach_address" "$CONST_ARG_PASSED")"; then
            echo_error "Attach address incorrect: $attach_address"
            return 1
        fi
    fi

    echo_info "Init virtualbox vm $vm_name ..."

    local all_vms=""
    if ! all_vms="$(vboxmanage list vms)"; then
        echo_error "Cannot get all vms!"
        return 1
    fi

    if ! grep -q "$vm_name" <<<"$all_vms"; then
        echo_error "Vm $vm_name not found!"
        echo_error "Have next vms:"
        echo "$all_vms"
        return 1
    fi

    echo_info "Stop vm $vm_name ..."
    if ! virtualbox_stop_vm "$vm_name"; then
        echo_error "Cannot stop vm $vm_name!"
        return 1
    fi

    local vm_info_json=""

    if ! vm_info_json="$(virtualbox_get_vm_info_json "$vm_name")"; then
        echo_error "Cannot get vm info: $vm_info_json"
        return 1
    fi

    local nat_mac=""
    local nat_index=""
    local host_mac=""
    local host_adapter=""

    if ! nat_mac="$(jq_get_key_or_empty "$vm_info_json" ".ifaces.nat.mac" "false")"; then
        echo_error "Cannot extract NAT mac"
        return 1
    fi

    if [ -z "$nat_mac" ]; then
        echo_warn "NAT interface not found! Create..."

        local host_index=""
        if ! host_index="$(jq_get_key_or_empty "$vm_info_json" ".ifaces.host.indx" "false")"; then
            echo_error "Cannot extract index for host iface"
            return 1
        fi
        
        if [ -n "$host_indx" ]; then
            # shellcheck disable=SC2004
            nat_index="$(($host_index + 1))"
            echo_info "Found host interface with index ${host_index}. NAT interface will create with index $nat_index"
        else
            nat_index="1"
            echo_info "Host interface not found. NAT iface will create with index $nat_index"
        fi

        if ! vboxmanage modifyvm "$vm_name" "--nic$nat_index" nat; then
            echo_error "Cannot add NAT interface"
            return 1
        fi

        nat_index=""
        if ! vm_info_json="$(virtualbox_get_vm_info_json "$vm_name")"; then
            echo_error "Cannot get vm info after add NAT"
            return 1
        fi

        if ! nat_mac="$(jq_get_key_or_empty "$vm_info_json" ".ifaces.nat.mac" "true")"; then
            echo_error "Cannot extract NAT mac"
            return 1
        fi
    fi

    if ! nat_index="$(jq_get_key_or_empty "$vm_info_json" ".ifaces.nat.indx" "true")"; then
        echo_error "Cannot extract NAT index"
        return 1
    fi

    if ! host_mac="$(jq_get_key_or_empty "$vm_info_json" ".ifaces.host.mac" "false")"; then
        echo_error "Cannot extract hostonly mac"
        return 1
    fi

    if [ -n "$host_mac" ]; then
        if ! host_adapter="$(jq_get_key_or_empty "$vm_info_json" ".ifaces.host.adapter" "true")"; then
            echo_error "Cannot extract hostonly adapter"
            return 1
        fi
        
        local host_iface=""
        if ! host_iface="$(virtualbox_extract_host_iface "$attach_address" "$host_adapter")"; then
            echo_error "$host_iface"
            return 1
        fi

        if ! host_iface="$(grep --color=never "Output" <<<"$host_iface")"; then
            echo_error "Cannot extract output for host interface"
            return 1
        fi

        local -a host_iface_part=()
        IFS=";" read -r -a host_iface_part <<< "$host_iface"

        if [[ "${#host_iface_part[@]}" != "3" ]]; then
            echo_error "incorrect host interface result '$host_iface'. Have no 2 parts"
            return 1
        fi

        host_adapter="${host_iface_part[1]}"
        attach_address="${host_iface_part[2]}"
    else
        echo_info "Host interface not found for vm. Try to extract..."
        local host_iface=""
        if ! host_iface="$(virtualbox_extract_host_iface "$attach_address")"; then
            echo_error "$host_iface"
            return 1
        fi

        if ! host_iface="$(grep --color=never "Output" <<<"$host_iface")"; then
            echo_error "Cannot extract output for host interface"
            return 1
        fi

        local -a host_iface_part=()
        IFS=";" read -r -a host_iface_part <<< "$host_iface"

        echo "$host_iface"

        if [[ "${#host_iface_part[@]}" != "3" ]]; then
            echo_error "incorrect host interface result '$host_iface'. Have no 2 parts"
            return 1
        fi

        host_adapter="${host_iface_part[1]}"
        attach_address="${host_iface_part[2]}"

        # shellcheck disable=SC2004
        local iface_indx="$(($nat_index + 1))"

        echo_info "Attach $host_adapter with index $iface_indx ..."

        if ! vboxmanage modifyvm "$vm_name" "--nic$iface_indx" hostonly "--host-only-adapter$iface_indx" "$host_adapter" "--cable-connected${iface_indx}" on; then
            echo_error "Failed attach $host_adapter with index $iface_indx"
            return 1
        fi

        local vm_info_json_after_add=""

        if ! vm_info_json_after_add="$(virtualbox_get_vm_info_json "$vm_name")"; then
            echo_error "Cannot get vm info: $vm_info_json_after_add"
            return 1
        fi

        if ! host_mac="$(jq_get_key_or_empty "$vm_info_json_after_add" ".ifaces.host.mac" "false")"; then
            echo_error "Cannot extract hostonly mac"
            return 1
        fi
    fi

    echo_green "Got next vm info:"
    echo_green "  NAT mac:          $nat_mac"
    echo_green "  Host adapter mac: $host_mac"
    echo_green "  Attach address:   $attach_address"

    export VIRTUALBOX_HOST_NET_ATTACHED_ADDRESS="$attach_address"

    if [ -z "$skip_vsio" ]; then
        local opticals_str=""
        if ! opticals_str="$(jq_get_key_or_empty "$vm_info_json" '.opticals | join(";")' "false")"; then
            echo_error "Cannot get opticals from vm info"
            return 1
        fi

        local -a opticals_to_unmount=()
        IFS=";" read -ra opticals_to_unmount <<< "$opticals_str"
        
        echo_info "Prepare vsio..."

        local viso_file=""
        if ! viso_file="$(virtualbox_prepare_viso "$vm_name" "$nat_mac" "$host_mac" "$attach_address" "$ssh_key_file")"; then
            echo_error "Cannot prepare viso: $viso_file"
            return 1
        fi

        echo_info "Unmount opticals '${opticals_to_unmount[*]}' ..."

        if ! virtualbox_unmount_opticals "$vm_name" "${opticals_to_unmount[@]}"; then
            return 1
        fi

        echo_info "Mount init viso..."

        if ! virtualbox_mount_opticals "$vm_name" "$viso_file"; then
            return 1
        fi

        echo_info "Start vm..."

        if ! virtualbox_start_vm "$vm_name"; then
            return 1
        fi

        echo_green "Vm started and init viso mount"
        echo_green "Please run in vm for initialize:"
        echo_green "sudo -i"
        echo_green "mkdir -p /root/init && mount /dev/sr0 /root/init && /root/init/init.sh | tee /root/init.log"
        echo_green "After init please verify connection"

        if ask_user "Vm init and initialize? Do you want to cleanup?"; then
            if ! virtualbox_unmount_cleanup_after_init "$vm_name" "$viso_file"; then
                echo_yellow "^^^ Cleanup failed"
            fi
            echo_green "Virtualbox vm initialized!"
            return 0
        fi

        echo_yellow "Virtualbox vm initialized but not cleaned!"
    fi

    return 0
}

# shellcheck disable=SC2329
function cmd_virtualbox_init_vm_help() {
    echo -n "
    Init virtualbox vm.
    This command SHOULD run on host!
    Find hostonly adapter in vm and add if not found.
    Find Hostonly adapter for connect, if have multiple,
    ask user for choice adapter. 
    Also get last octet for assign address and get
    interfaces mac's.
    Prepare virtual iso image with init scripts, mount it
    and start vm.
    After start vm you need mount sr0 interface and run
    init.sh script that called cmd virtualbox_init_vm_itself command
    with consumed params.
    Init script install sshd, prepare users (copy public keys for users
    and remove sudo passwords for users) and call netplan
    with init interfaces. After all unmount sr0
    This command waiting for user init vm and run cleanup
    (stop vm, remove init optical from vm and start vm).
    Options:
      --virtualbox-vm-name NAME
         Name for init vm.
         Can be set with env VIRTUALBOX_VM_NAME
      --virtualbox-attach-address IP_ADDRESS
         Full ipv4 address to set to hostonly interface.
         Optional. 
         If not passed get hostonly interface to connect 
         and get last octet for fill full address.
         If passed find hostonly interface to connect
         and check that address in subnet (script means
         that adapter has /24 network).
         Can be set with env VIRTUALBOX_ATTACH_ADDRESS
      --virtualbox-ssh-key PATH
         Path to ssh public key to set for all logable users,
         expected of root.
         Optional. 
         If not pass, prepare empty file for init viso.
         virtualbox_init_vm_itself checks that file exists and not empty.
         Can be set with env VIRTUALBOX_SSH_KEY
      --virtualbox-skip-prepare-init-iso
         If pass optical drive with init not prepared and mount
         Optional. 
         Can be set with env VIRTUALBOX_SKIP_PREPARE_INIT_ISO

"
}

# End vps-init/src/include/cmd_02_virtualbox_init_vm.sh

# Start vps-init/src/include/cmd_03_virtualbox_init_vm_itself.sh

COMMANDS_LIST+=("virtualbox_init_vm_itself")

# shellcheck disable=SC2329
function cmd_virtualbox_init_vm_itself_run() {
    if command -v vboxmanage &> /dev/null; then
        echo_error "vboxmanage executable found!"
        echo_error "Probably you run virtualbox_init_vm_itself command outside vm"
        echo_error "If you want to init vm from host, use virtualbox_init_vm"
        return 1
    fi

    echo_info "Init virtualbox vm..."

    local package="openssh-server"

    if ! check_packages_installed "$package"; then
        echo_info "Install sshd..."
        if ! install_packages "openssh-server"; then
            echo_error "SSHD not installed!"
            return 1
        fi
    fi

    local nat_mac=""

    if ! nat_mac="$(extract_value_argument "--virtualbox-nat-mac" "VIRTUALBOX_NAT_MAC" "validate_arg_mac_address" "$@")"; then
        echo_error "NAT MAC address: $nat_mac"
        return 1
    fi

    local static_mac=""

    if ! static_mac="$(extract_value_argument "--virtualbox-static-mac" "VIRTUALBOX_STATIC_MAC" "validate_arg_mac_address" "$@")"; then
        echo_error "Static MAC address: $static_mac"
        return 1
    fi

    local ip_static=""

    if ! ip_static="$(extract_value_argument "--virtualbox-static-ip" "VIRTUALBOX_STATIC_IP" "validate_arg_ipv4" "$@")"; then
        echo_error "Static IP address: $ip_static"
        return 1
    fi

    if [[ "$nat_mac" == "$static_mac" ]]; then
        echo_error "NAT and STATIC MACs should be different"
        return 1
    fi

    local -a ip_parts=()
    IFS="." read -ra ip_parts <<< "$ip_static"

    local gateway="${ip_parts[0]}.${ip_parts[1]}.${ip_parts[2]}.1"

    if [[ "$ip_static" == "$gateway" ]]; then
        echo_error "IP $ip_static should not gateway $gateway"
        return 1
    fi

    local ssh_key=""
    if ! ssh_key="$(extract_value_argument_no_validate "--virtualbox-ssh-key" "VIRTUALBOX_SSH_KEY" "$@")"; then
        echo_error "SSH key: $$ssh_key"
        return 1
    fi

    if [ -n "$ssh_key" ]; then
        if [ ! -s "$ssh_key" ]; then
            ssh_key=""
        fi
    fi

    local remove_sudo_pass=""
    if ! remove_sudo_pass="$(extract_value_argument_no_validate "--virtualbox-sudo-no-password" "VIRTUALBOX_SUDO_NO_PASSWORD" "$@")"; then
        echo_error "Remove sudo pass: $$remove_sudo_pass"
        return 1
    fi

    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    local -a users_to_initialize=()

    if [[ $remove_sudo_pass == "$CONST_FLAG_SET" || "$ssh_key" != "" ]]; then
        echo_info "Users should initialize. Get loginable users..."

        local users_raw_list=""
        if ! users_raw_list="$(get_loginable_users)"; then
            echo_error "Failed to get loginable users"
            return 1
        fi

        local -a users_list=()
        IFS=":" read -ra users_list <<< "$users_raw_list"
        
        for user_to_append in "${users_list[@]}"; do 
            if [[ "$user_to_append" == "root" ]]; then
                echo_info "Skip root user"
                continue
            fi

            local user_home=""
            if ! user_home="$(get_user_home "$user_to_append")"; then
                echo_warn "Not found user home for $user_to_append Skip"
                continue
            fi

            if [[ $user_home == "/home"* ]]; then
                users_to_initialize+=("$user_to_append")
                continue
            fi

            echo_warn "Found user $user_to_append but home $user_home is not in /home Skip"
        done
    fi

    if [[ "$ssh_key" != "" && "${#users_to_initialize[@]}" != "0" ]]; then
        for init_user in "${users_to_initialize[@]}"; do
            echo_info "Init ssh key $ssh_key for user $init_user"
            if ! add_pubkey_for_user "$init_user" "$ssh_key" "$not_ask"; then
                echo_error "Failed to initialize ssh key for $init_user"
            fi
        done
    fi

    if [[ $remove_sudo_pass == "$CONST_FLAG_SET" && "${#users_to_initialize[@]}" != "0" ]]; then
        for init_user_pass in "${users_to_initialize[@]}"; do
            echo_info "Remove sudo pass for user $init_user_pass"
            if ! add_user_to_sudoers "$init_user" "$CONST_SUDO_NO_PASS" "$not_ask"; then
                echo_error "Failed to remove sudo pass for $init_user"
            fi
        done
    fi

    echo_info "Got NAT mac: $nat_mac Static mac $static_mac IP $ip_static Gateway $gateway"

    # shellcheck disable=SC2155
    local config_tmp=
    if ! config_tmp="$(create_tmp_file "netplan")"; then
        echo_error "Cannot create temp file for netplan config"
        return 1
    fi

    if ! set_only_root_perm_for_path "$config_tmp"; then
        echo_error "Cannot set only root permissions netplan config file '$config_tmp'"
        return 1
    fi

    local backup_netplan="/root/backup_netplans"

    echo_info "Move old netplan configs to $backup_netplan"

    if ! mkdir -p "$backup_netplan"; then
        echo_error "Cannot create old netplans backup dir $backup_netplan"
        return 1
    fi

    local netplan_dir="/etc/netplan"
    local target_file="${netplan_dir}/00-static.yaml"

    local -a backup_files=()
    local cur_backup_file=""
    while IFS= read -r -d '' cur_backup_file; do
        if [ -z "$cur_backup_file" ]; then
            continue
        fi

        if [[ "$cur_backup_file" == "$target_file" ]]; then
            continue
        fi

        backup_files+=("$cur_backup_file") 
    done < <(find "$netplan_dir" -name '*.yaml' -type f -print0)

    if [[ "${#backup_files[@]}" == "0" ]]; then
        echo_info "Nothing to backup"
    else
        for to_bkp in "${backup_files[@]}"; do
            if ! mv "$to_bkp" "$backup_netplan"; then
                echo_error "Cannot backup file $to_bkp"
                return 1
            fi
        done
    fi

        local content=""
    content=$(cat <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    enp0s3:
      dhcp4: true
      dhcp6: true
      match:
        macaddress: $nat_mac
      set-name: enp0s3
      dhcp4-overrides:
        route-metric: 100
      dhcp6-overrides:
        route-metric: 100
    enp0s8:
      dhcp4: no
      dhcp6: no
      match:
        macaddress: $static_mac
      set-name: enp0s8
      addresses: [${ip_static}/24]
      routes:
        - to: default
          via: $gateway
          metric: 200
      nameservers:
        addresses: []

EOF
    )

    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    echo "$content" > "$config_tmp"

    if ! replace_file "$config_tmp" "$target_file" "Change netplan config" "true" "$not_ask"; then
        return 1
    fi

    echo_info "Apply netplan..."

    if ! netplan apply; then
        echo_error "Netplan config does not applied! Backups in $backup_netplan"
        return 1
    fi

    local remote_host="google.com"

    if command -v ping &> /dev/null; then
        echo_info "Netplan applied! Verify internet connection with ping $remote_host"
        echo_info "Sleep 5 seconds before check..."
        sleep 5

        if ! ping -W 4 -c 4 "$remote_host"; then
            echo_error "Host $remote_host not accessible!"
            return 1
        fi
        echo_info "Internet connection success!" 
    else
        echo_warn "Ping is not installed. Skip verify internet connection"
    fi

    if ask_user "Remove backup dir $backup_netplan ?" "$not_ask"; then
        if ! rm -rfv "$backup_netplan"; then
            echo_warn "$backup_netplan not removed!"
        fi
    fi

    echo_info "Virtualbox vm initialized!"

    if [[ "${#users_to_initialize[@]}" != "0" ]]; then
        echo_info "You can try to verify ssh connection with:"
        for ssh_user in "${users_to_initialize[@]}"; do
            echo_info "ssh ${ssh_user}@$ip_static"
        done
    fi

    return 0
}

# shellcheck disable=SC2329
function cmd_virtualbox_init_vm_itself_help() {
    echo -n "
    Init virtualbox vm itself.
    This command SHOULD run in vm!
    Install sshd and init interfaces with static ip for vm.
    Options:
      --virtualbox-nat-mac MAC_ADDRESS
         MAC address for nat interface.
         MAC address can simple 12 len string without : separator
         or 17 len string with separators.
         Can be set with env VIRTUALBOX_NAT_MAC
      --virtualbox-static-mac MAC_ADDRESS
         MAC address for static interface.
         MAC address can simple 12 len string without : separator
         or 17 len string with separators.
         Can be set with env VIRTUALBOX_STATIC_MAC
      --virtualbox-static-ip IP_ADDRESS
         IP address for set to static interface.
         Can be set with env VIRTUALBOX_STATIC_IP
      --virtualbox-ssh-key PATH
         If passed and file not empty copy this file
         to all /home/\$USER/.ssh/authorized_keys
         Can be set with env VIRTUALBOX_SSH_KEY
      --virtualbox-sudo-no-password
         If passed remove sudo password for all users found in /home 
         Can be set with env VIRTUALBOX_SUDO_NO_PASSWORD
"
}

# End vps-init/src/include/cmd_03_virtualbox_init_vm_itself.sh

# Start vps-init/src/include/cmd_04_upgrade_pkgs.sh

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

# End vps-init/src/include/cmd_04_upgrade_pkgs.sh

# Start vps-init/src/include/phase_01_remove_upgrade.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["remove_upgrade"]="01"

# shellcheck disable=SC2329
function phase_remove_upgrade_run() {
    echo_info "Remove unattended upgrades..."

    if ! apt_stop_unattended_upgrades; then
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

# End vps-init/src/include/phase_01_remove_upgrade.sh

# Start vps-init/src/include/phase_02_upgrade_pkgs.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["upgrade_pkgs"]="02"

# shellcheck disable=SC2329
function phase_upgrade_pkgs_run() {
    echo_info "Upgrade packages..."

    if ! upgrade_all_packages; then
        echo_error "Packages not upgraded"
        return 1
    fi

    echo_info "All packages upgraded!"
}

# shellcheck disable=SC2329
function phase_upgrade_pkgs_help() {
    echo -n "
    Upgrade all packages before run.
    No options.
"
}

# shellcheck disable=SC2329
function phase_upgrade_pkgs_disable_env() {
    echo -n "DISABLE_UPGRADE_ALL"
}

# End vps-init/src/include/phase_02_upgrade_pkgs.sh

# Start vps-init/src/include/phase_03_base_pkgs.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["base_pkgs"]="03"

# shellcheck disable=SC2329
function phase_base_pkgs_run() {
    local update_fun=""
    if ! update_fun="$(get_package_cmd update)"; then
        return 1
    fi

    if ! "$update_fun"; then
        echo_error "Cannot run update"
        return 1
    fi

    echo_info "Install base packages..."

    local packages=(
        "bash-completion" 
        "ca-certificates" 
        "nano" 
        "vim" 
        "less" 
        "dnsutils"
        "bind9-dnsutils"
        "iputils-ping" 
        "htop" 
        "mc" 
        "curl" 
        "jq" 
        "yq"
        "libc-bin"
        "diffutils"
        "git"
        "procps"
        "tzdata"
        "gnupg"
        "apt-transport-https"
        "chrony"
    )

    if check_packages_installed "${packages[@]}"; then
        echo_info "Base packages already installed!"
        return 0
    fi
    
    if ! install_packages "${packages[@]}"; then
        echo_error "Base packages not installed!"
        return 1
    fi

    echo_info "Base packages installed!"
}

# shellcheck disable=SC2329
function phase_base_pkgs_help() {
    echo -n "
    Install base packages
    No options.
"
}

# shellcheck disable=SC2329
function phase_base_pkgs_disable_env() {
    echo -n ""
}

# End vps-init/src/include/phase_03_base_pkgs.sh

# Start vps-init/src/include/phase_04_add_users.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["users"]="04"

# shellcheck disable=SC2329
function users_validate_pub_key() {
    local ssh_key="${1-}"

    if [ -z "$ssh_key" ]; then
        return 0
    fi

    if [[ "$ssh_key" == ssh-rsa* ]]; then
        echo_info "found rsa key string"
        return 0
    fi

    if [[ "$ssh_key" == ssh-ed25519* ]]; then
        echo_info "found ed25519 key string"
        return 0
    fi

    if [ ! -s "$ssh_key" ]; then
        echo -n "'$ssh_key' is not file not start string 'ssh-rsa' (rsa pub-key) or 'ssh-ed25519' (ed25519 pub-key)"
        return 1
    fi

    if [[ "$ssh_key" == *.pub ]]; then
        echo_info "found pub key file '$ssh_key'"
        return 0
    fi

    local base=""
    if base="$(basename "$ssh_key")"; then
        if [[ "$base" != "authorized_keys" ]]; then
            echo -n "'$ssh_key' is not authorized_keys"
            return 1
        fi
    fi

    return 0
}

# shellcheck disable=SC2329
function phase_users_run() {
    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    echo_info "Add users..."

    local -A users=()
    local -A users_no_pass=()
    local -A users_passwords=()
    local -A users_sudo=()
    local -A users_sudo_no_pass=()
    local -A users_keys=()

    if ! users_extract_configuration "users" "users_no_pass" "users_passwords" "users_sudo" "users_sudo_no_pass" "users_keys" "$@"; then
        echo_error "Cannot extract users"
        return 1
    fi

    if [[ "${#users[@]}" == "0" ]]; then
        echo_info "Not found users to add. Skip"
        return 0
    fi

    local has_invalid_keys=""
    for key_user in "${!users_keys[@]}"; do
        local key="${users_keys["$key_user"]}"
        echo_info "Verify key '$key' for user $key_user"
        local err_ssh_key=""
        if ! err_ssh_key="$(users_validate_pub_key "$key")"; then
            echo_error "ssh pub key file $key for user $key_user invalid: $err_ssh_key"
            has_invalid_keys="true"
        fi
    done

    if [[ "$has_invalid_keys" == "true" ]]; then
        echo_error "^^^ Has invalid ssh pub keys"
        return 1
    fi

    for add_user in "${!users[@]}"; do
        echo_info "Try to add user $add_user ..."

        local user_no_pass="${users_no_pass["$add_user"]}"
        local user_pass="${users_passwords["$add_user"]}"
        local user_should_sudo="${users_sudo["$add_user"]}"
        local user_sudo_no_pass="${users_sudo_no_pass["$add_user"]}"
        local user_ssh_key="${users_keys["$add_user"]}"

        if ! add_user "$add_user" "$user_no_pass" "$not_ask" "$user_pass"; then
            return 1
        fi

        if [[ "$user_should_sudo" == "$CONST_SHOULD_SUDO" ]]; then
            echo_info "Add user $add_user to sudo group..."
            if ! add_user_to_group "$add_user" "sudo"; then
                return 1
            fi

            echo_info "Add user $add_user to sudoers..."
            if ! add_user_to_sudoers "$add_user" "$user_sudo_no_pass" "$not_ask"; then
                return 1
            fi
        fi

        if [ -n "$user_ssh_key" ]; then
            echo_info "Add public keys for $add_user from $user_ssh_key ..."
            if ! add_pubkey_for_user "$add_user" "$user_ssh_key" "$not_ask"; then
                return 1
            fi
        fi

        echo_info "User $add_user added!"
    done
}

# shellcheck disable=SC2329
function phase_users_help() {
    users_configuration_help
}

# shellcheck disable=SC2329
function phase_users_disable_env() {
    echo -n "DISABLE_USERS"
}

# End vps-init/src/include/phase_04_add_users.sh

# Start vps-init/src/include/phase_05_change_hostname.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["hostname"]="05"

# shellcheck disable=SC2329
function phase_hostname_run() {
    local new_hostname=""

    if ! new_hostname="$(extract_argument "--new-hostname" "NEW_HOSTNAME" "$CONST_NOT_FLAG" "validate_arg_not_empty" "$@")"; then
        echo_error "New hostname: $new_hostname"
        return 1
    fi

    echo_info "Prepare hostname..."

    local cur_hostanme=""
    if ! cur_hostanme="$(hostnamectl hostname)"; then
        echo_error "Cannot get current host name!"
        return 1
    fi

    if [[ "$new_hostname" == "$cur_hostanme" ]]; then
        echo_info "Hostname already set to $new_hostname!"
    else
        if ! hostnamectl set-hostname "$new_hostname"; then
            echo_error "Cannot set hostname to $new_hostname!"
            return 1
        fi
    fi

    local hosts_file="/etc/hosts"
    local tab=$'\t'
    local hostname_hosts="127.0.1.1${tab}${new_hostname}"

    if grep -q "$hostname_hosts" "$hosts_file"; then
        echo_info "$new_hostname added to $hosts_file for alias to 127.0.1.1"
    else
        echo_info "Prepare hostname. Add new hostname for alias 127.0.1.1 to ${hosts_file} ..."

        {
            echo ""
            echo "# local for ${new_hostname}"
            echo "$hostname_hosts"
            echo ""
        } >> "$hosts_file"

        echo_info "--- New $hosts_file ---"
        cat "$hosts_file"
        echo_info "--- End file ---"
    fi

    echo_info "Hostname changed!"

    return 0
}

# shellcheck disable=SC2329
function phase_hostname_help() {
    echo "
    Change hostname
    Options:
      --new-hostname hostanme
        Set new hostname.
        Can be provided with env NEW_HOSTNAME"
}

# shellcheck disable=SC2329
function phase_hostname_disable_env() {
    echo -n "DISABLE_HOSTNAME"
}

# End vps-init/src/include/phase_05_change_hostname.sh

# Start vps-init/src/include/phase_06_sshd.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["sshd"]="06"

CONST_SSHD_PORT_ARG="--sshd-port"
CONST_SSHD_PORT_ENV="SSHD_PORT"

CONST_SSHD_LISTEN_ADDR_ARG="--sshd-listen-address"
CONST_SSHD_LISTEN_ADDR_ENV="SSHD_LISTEN_ADDRESS"

# shellcheck disable=SC2329
function phase_sshd_run() {
    local port=""
    local bind_address=""

    if ! port="$(extract_value_argument "$CONST_SSHD_PORT_ARG" "$CONST_SSHD_PORT_ENV" "validate_arg_port_optional" "$@")"; then
        echo_error "Incorrect sshd port"
        return 1
    fi

    if ! bind_address="$(extract_value_argument "$CONST_SSHD_LISTEN_ADDR_ARG" "$CONST_SSHD_LISTEN_ADDR_ENV" "validate_arg_ipv4_optional" "$@")"; then
        echo_error "Incorrect bind listen sshd address"
        return 1
    fi

    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    if ! screen_ask_user_no_screen_run "Prepare sshd"; then
        return 1
    fi

    local service_engine=""
    if ! service_engine="$(get_sys_service_engine)"; then
        echo_error "Cannot resolve system service engine"
        return 1
    fi

    if [[ "$service_engine" == "$CONST_SYS_SERVICE_ENGINE_SYSTEMD" ]]; then
        if ! sshd_disable_systemd_socket; then
            return 1
        fi
    fi

    echo_debug "Prepare sshd. Apply new port..."

    if ! sshd_apply_port "$port" "$not_ask"; then
        return 1
    fi

    echo_debug "Prepare sshd. Apply bind address..."

    if ! sshd_add_bind_address "$bind_address" "$port" "$not_ask"; then
        return 1
    fi

    echo_info "Prepare sshd. Check that one of non-root user has authorized keys..."
    
    if ! sshd_has_authorized_keys_for_non_rot_users; then
        echo_error "Cannot continue"
        return 1
    fi

    echo_debug "Prepare sshd. Disable root login..."

    if ! sshd_apply_disable_root_login "$not_ask"; then
        return 1
    fi

    echo_debug "Prepare sshd. Disable password auth..."

    if ! sshd_apply_disable_password_login "$not_ask"; then
        return 1
    fi

    return 0
}

# shellcheck disable=SC2329
function phase_sshd_help() {
    echo -n "
    Change sshd port remove pass auth and root login.

    Options:
      $CONST_SSHD_PORT_ARG PORT_NUM
         Replace to new port.
         Can be provided with env $CONST_SSHD_PORT_ENV
         Optional.

      $CONST_SSHD_LISTEN_ADDR_ARG ADDRESS
         Bind sshd to passed address if passed.
         Can be provided with env $CONST_SSHD_LISTEN_ADDR_ENV
         Optional.
"
}

# shellcheck disable=SC2329
function phase_sshd_disable_env() {
    echo -n "DISABLE_PREPARE_SSHD"
}

# End vps-init/src/include/phase_06_sshd.sh

# Start vps-init/src/include/phase_07_docker.sh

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

# End vps-init/src/include/phase_07_docker.sh

# Start vps-init/src/include/phase_08_install_additional_pkgs.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["install_additional_pkgs"]="08"

# shellcheck disable=SC2034
CONST_ADDITIONAL_PACKAGES_ARG="--install-additional-packages"
# shellcheck disable=SC2034
CONST_ADDITIONAL_PACKAGES_ENV="INSTALL_ADDITIONAL_PACKAGES"

# shellcheck disable=SC2329
function phase_install_additional_pkgs_run() {
    echo_info "Install additional packages..."

    local additional_packages_str=""
    if ! additional_packages_str="$(extract_value_argument_no_validate "$CONST_ADDITIONAL_PACKAGES_ARG" "$CONST_ADDITIONAL_PACKAGES_ENV" "$@")"; then
        echo_error "Cannot parse additional packages"
        return 1
    fi

    local -a __install_additional_pkgs=()

    if ! str_empty "$additional_packages_str"; then
        if ! split_by_comma "__install_additional_pkgs" "$additional_packages_str" "trim_spaces"; then
            echo_error "Cannot split additional packages str '$additional_packages_str' by comma"
            return 1
        fi
    fi

    if is_array_empty "__install_additional_pkgs"; then
        echo_info "Passed empty additional packages. Skip."
        return 0
    fi

    if ! install_packages "${__install_additional_pkgs[@]}"; then
        echo_error "Cannot install additional packages"
        return 1
    fi

    echo_info "Additional packages installed!"
}

# shellcheck disable=SC2329
function phase_install_additional_pkgs_help() {
    echo -n "
    Install additional packages
    Options:
    ${CONST_ADDITIONAL_PACKAGES_ARG} PACKAGES_LIST_STR
      Comma-separated list of packages to install.
      If not any passed packages will skip.
      Can be provided with env $CONST_ADDITIONAL_PACKAGES_ENV
"
}

# shellcheck disable=SC2329
function phase_install_additional_pkgs_disable_env() {
    echo -n "DISABLE_INSTALL_ADDITIONAL_PACKAGES"
}

# End vps-init/src/include/phase_08_install_additional_pkgs.sh

# Start vps-init/src/include/phase_09_nvidia.sh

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

# End vps-init/src/include/phase_09_nvidia.sh

# Start vps-init/src/include/phase_10_atop.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["atop"]="10"

# shellcheck disable=SC2329
function phase_atop_run() {
    echo_info "Disable atop..."

    if ! disable_and_stop_services "atop.service" "atop-rotate.timer" "atopacct.service"; then
        return 1
    fi

    echo_info "Atop disabled!"

    return 0 
}

# shellcheck disable=SC2329
function phase_atop_help() {
    echo -n "
    Disable atop services.
    No options. 
"
 }

# shellcheck disable=SC2329
function phase_atop_disable_env() {
    echo -n "DISABLE_ATOP"
}

# End vps-init/src/include/phase_10_atop.sh

# Start vps-init/src/include/phase_20_prepare_dirs.sh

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

# End vps-init/src/include/phase_20_prepare_dirs.sh

# Start vps-init/src/include/phase_80_gitlab.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["gitlab"]="80"

# shellcheck disable=SC2329
function gitlab_prepare_runner_service() {
    local service_name="$1"
    local username="$2"
    local not_ask="${3-no}"

    local exec_str=""

    if systemctl_is_active "$service_name"; then
        if ! exec_str="$(systemctl show "$service_name" --no-pager -p ExecStart)"; then
            echo_error "Cannot get exec string for gitlab service"
            return 1
        fi
    else 
        echo_info "gitlab service not active!"
    fi

    if str_empty "$exec_str"; then
        echo_error "exec string for gitlab service is empty"
        return 1
    fi

    if grep -q "user $username" <<<"$exec_str"; then
        echo_info "Runner $service_name already will run with user!"
        if ! systemctl daemon-reload; then
            echo_error "Cannot run daemon reload!"
            return 1
        fi
        return 0
    fi

    echo_info "Gitlab service probably has not user: ${exec_str}"

    if ! ask_user "Do you want to reinstall service?" "$not_ask"; then
        echo_error "Disallow reinstall runner service!"
        return 1
    fi

    echo_info "Start reinstall gitlab service..."

    if ! systemctl stop "$service_name"; then
        echo_error "Cannot stop gitlab runner service!"
        return 1
    fi

    echo_info "Start uninstall gitlab service..."

    if ! gitlab-runner uninstall; then
        echo_error "Cannot uninstall gitlab runner service!"
        return 1
    fi

    local install_args=(
        "--service" 
        "$service_name"
        "--user"
        "$username"
        "--working-directory" 
        "/home/$username"
    )

    echo_info "Start install gitlab service..."

    if ! gitlab-runner install "${install_args[@]}"; then
        echo_error "Cannot install gitlab runner service!"
        return 1
    fi

    echo_info "Reload systemd..."

    if ! systemctl daemon-reload; then
        echo_error "Cannot run daemon reload!"
        return 1
    fi

    echo_info "Start gitlab service..."

    if ! systemctl start "$service_name"; then
        echo_error "Cannot run gitlab service!"
        return 1
    fi

    echo_info "Enable gitlab service..."

    if ! systemctl enable "$service_name"; then
        echo_error "Cannot enable gitlab service!"
        return 1
    fi
    
    echo_info "Gitlab service reinstalled with new user!"
}

# shellcheck disable=SC2329
function phase_gitlab_run() {
    echo_info "Install gitlab runner..."

    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    echo_info "Create user for runner..."

    local username="gitlab-runner"
    
    if ! add_user "$username" "$CONST_REMOVE_PASSWORD" "$not_ask" ""; then
        return 1
    fi

    local user_home=""
    if ! user_home="$(get_user_home "$username")"; then 
        return 1
    fi

    local bash_logout_file="${user_home}/.bash_logout"

    if [ -f "$bash_logout_file" ]; then
        echo_info "Remove $bash_logout_file ..."
        if ! delete_file "$bash_logout_file"; then
            return 1
        fi
    fi

    local package="gitlab-runner"

    if ! check_packages_installed "$package"; then
        echo_info "Prepare gitlab apt repository..."

        local url="https://packages.gitlab.com/install/repositories/runner/gitlab-runner/script.deb.sh"

        if ! download_script_and_run "$url" "$not_ask"; then
            return 1
        fi

        echo_info "Install gitlab runner package ${package}..."

        if ! install_packages "$package"; then
            echo_error "gitlab runner not installed!"
            return 1
        fi
    else
        echo_info "gitlab runner already installed!"
    fi

    echo_info "Allow gitlab user for run docker..."

    if ! add_user_to_group "$username" "docker"; then
        return 1
    fi

    echo_info "Restart gitlab runner service..."

    if ! gitlab_prepare_runner_service "$CONST_GITLAB_SERVICE_NAME" "$username" "$not_ask"; then
        return 1
    fi

    if systemctl is-active "$CONST_GITLAB_SERVICE_NAME"; then
        echo_info "Restart gitlab runner service..."
        if ! systemctl restart gitlab-runner.service; then
            echo_error "Cannot restart gitlab runner service!"
            return 1
        fi
    fi

    echo_info "gitlab runner installed!"
}

# shellcheck disable=SC2329
function phase_gitlab_help() {
    echo -n "
    Install and prepare gitlab runner.
    No Options.
"
}

# shellcheck disable=SC2329
function phase_gitlab_disable_env() {
    echo -n "DISABLE_GITLAB"
}

# End vps-init/src/include/phase_80_gitlab.sh

# Start vps-init/src/include/phase_81_gitlab_register.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["gitlab_register"]="81"

# shellcheck disable=SC2329
function phase_gitlab_register_run() {
    echo_info "Gitlab register runner..."
    if ! cmd_gitlab_register_runner_run "$@"; then
        return 1
    fi
    echo_info "Gitlab runner registered!"
    return 0
}

# shellcheck disable=SC2329
function phase_gitlab_register_help() {
    cmd_gitlab_register_runner_help
}

# shellcheck disable=SC2329
function phase_gitlab_register_disable_env() {
    echo -n "DISABLE_GITLAB_REGISTER_RUNNER"
}

# End vps-init/src/include/phase_81_gitlab_register.sh

# Start vps-init/src/include/phase_82_werf.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["werf"]="82"

# shellcheck disable=SC2329
function phase_werf_run() {
    echo_info "Install werf..."

    if command -v werf &> /dev/null; then
        echo_info "Werf already installed!"
        return 0
    fi

    local not_ask=""
    not_ask="$(parse_not_ask "$@")"

    local url="https://werf.io/install.sh"

    if ! download_script_and_run "$url" "$not_ask" "--ci"; then
        return 1
    fi

    echo_info "Werf installed!"
}

# shellcheck disable=SC2329
function phase_werf_help() {
    echo -n "
    Install Werf
      No options.
"
}

# shellcheck disable=SC2329
function phase_werf_disable_env() {
    echo -n "DISABLE_WERF"
}

# End vps-init/src/include/phase_82_werf.sh

# Start vps-init/src/include/phase_98_aliases.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["aliases"]="98"

# shellcheck disable=SC2329
function phase_aliases_run() {
    echo_info "Add aliases..."

    local content=""
    content=$(cat <<EOF
alias h='history | grep -i'
alias psf='ps aux | grep -i'
EOF
    )

    echo "$content" > /etc/profile.d/099-additional-aliases.sh

    echo_info "Aliases added!"
}

# shellcheck disable=SC2329
function phase_aliases_help() {
    echo -n "
    Add additional aliases
    No Options.
"
}

# shellcheck disable=SC2329
function phase_aliases_disable_env() {
    echo -n "DISABLE_ALIASES"
}

# End vps-init/src/include/phase_98_aliases.sh

# Start vps-init/src/include/phase_99_remove_passed_config.sh

# shellcheck disable=SC2034
PHASES_WITH_INDEX["remove_passed_config"]="99"

# shellcheck disable=SC2329
function phase_remove_passed_config_run() {
    local conf_file=""
    if ! conf_file="$(check_config_file_set_and_get)"; then
        echo_info "Config not passed. Skip remove."
        return 0
    fi

    if [ ! -f "$conf_file" ]; then
        echo_warn "Passed config '$conf_file' not file. Skip"
        return 0
    fi

    if ! rm -fv "$conf_file"; then
        echo_error "Passed config '$conf_file' not removed!"
        return 1
    fi

    if [ ! -f "$conf_file" ]; then
        echo_info "$conf_file was removed!"
    fi

    return 0
}

# shellcheck disable=SC2329
function phase_remove_passed_config_help() {
    echo -n "
    Remove passed config file via --config arg for security reason.
    No Options.
"
}

# shellcheck disable=SC2329
function phase_remove_passed_config_disable_env() {
    echo -n "DISABLE_CLEANUP_PASSED_CONFIG"
}

# End vps-init/src/include/phase_99_remove_passed_config.sh

# Start vps-init/src/main.sh

# start idempotent run
{



export INIT_MSG_HELP="Init ubuntu server."

main_exit_code="0"

if main "$@"; then
    true
else
    main_exit_code="$?"
    screen_print_exit_code_for_extract "$main_exit_code"
fi

exit "$main_exit_code"

# end idempotent run
}

# End vps-init/src/main.sh

