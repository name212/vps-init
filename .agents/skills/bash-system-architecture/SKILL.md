---
name: bash-system-architecture
description: Defensive Bash 4.2+ system engineering patterns including strict error flags, stdout/stderr stream separation, nameref collision safety, set -e arithmetic/grep pitfalls, NUL-delimited string splitting, atomic config mutations, signal traps, and ShellCheck discipline. Use when designing reusable Bash libraries, CLI tools, or system administration scripts.
---

# Bash System Architecture & Defensive Engineering

Use this skill alongside `bash-coding-patterns` when building reusable Bash (`>= 4.2`) libraries, CLI entrypoints, or scripts that mutate system state.

## 1. Script Header, Visibility & Safe Execution

Always start standalone scripts and library modules with:

```bash
#!/usr/bin/env bash

set -Eeuo pipefail
```

* **`-E` (`errtrace`)**: Ensures `ERR` traps are inherited by shell functions, command substitutions, and subshells.
* **`-e` (`errexit`)**: Exits immediately on uncaught non-zero exit codes.
* **`-u` (`nounset`)**: Fails on unset variables. Expand optional variables with explicit defaults (`"${var:-}"`, `"${1:-}"`).
* **`-o pipefail`**: Propagates the exit code of the first failed command in a pipeline.

### Safe Re-entry & Visibility Naming
* **Idempotent execution block**: Wrap standalone CLI entrypoints in `{ ... }` so modifying or replacing the script on disk during execution does not corrupt Bash's file-descriptor read offset.
* **Constants & Functions**:
  * Public constants: `CONST_<DOMAIN>_<NAME>="..."`
  * Private/internal constants: `CONST_PRIVATE_<NAME>="..."` or `__CONST_<NAME>="..."`
  * Public functions: `snake_case` with domain prefix (`str_eq`, `dict_get_val`).
  * Internal helpers: Single `_` or double `__` prefix (`__rand_str_n`, `_get_sys_service_engine`).

## 2. Stream Separation (`stdout` vs `stderr`)

Strictly isolate return data from human logs and interactive prompts:

* **`stdout`**: Reserved **exclusively** for function return values captured via command substitution (`res="$(my_func)"`). Emit return values with `echo -n "$val"` or `printf '%s' "$val"` to avoid trailing newline ambiguity.
* **`stderr` (`>&2`)**: All informational logs, warnings, errors, debug output, and interactive `read -p` prompts MUST write to `stderr`.

```bash
function get_processed_value() {
    local input="${1:-}"
    if [ -z "$input" ]; then
        echo_error "Input is empty" # writes to >&2
        return 255
    fi

    echo -n "processed_${input}" # writes to stdout
    return 0
}
```

## 3. `nameref` Collision Prevention & Type Helpers

When binding a caller's variable via `local -n`, Bash resolves names dynamically up the call stack. If the `local -n` reference variable has the same name as the caller's target variable (e.g., `arr`, `dict`, `dest`, `res`), Bash throws a circular name reference error or silently fails.

* **Always prefix `local -n` reference names** with the enclosing function name:

```bash
function dict_get_val() {
    local target_dict_name="$1"
    local key="$2"

    if ! is_dict_var "$target_dict_name"; then
        echo_error "Variable '$target_dict_name' is not dict"
        return 255
    fi

    local -n __dict_get_val_ref="$target_dict_name"
    if [[ -v __dict_get_val_ref["$key"] ]]; then
        echo -n "${__dict_get_val_ref[$key]}"
        return 0
    fi
    return 1
}
```

* Standard type-check helpers for projects using `nameref`:
  * `is_array_var`: Checks `declare -p -- "$var_name"` matches `"declare -a "*`.
  * `is_dict_var`: Checks `declare -p -- "$var_name"` matches `"declare -A "*`.
  * `is_function_declared`: Checks `declare -F "$func_name" > /dev/null`.

## 4. `set -e` Pitfalls (Arithmetic, `grep`, Traps)

* **Arithmetic increments**: In Bash, `(( var++ ))` returns exit status `1` when `var` evaluates to `0`, immediately aborting a `set -e` script. Always guard post-increments:

```bash
((indx++)) || true
```

* **Zero-match `grep`**: `grep` exits with `1` when no lines match. Inside `set -e`, always wrap `grep` inside `if` or append `|| true` whenever zero matches is a valid non-error state.
* **Idempotent signal traps**: Register cleanup handlers on `EXIT`, `SIGINT`, and `SIGTERM`. Because `EXIT` also triggers after `SIGINT`/`SIGTERM`, guard cleanup logic so it runs safely multiple times:

```bash
function __cleanup_tmp() {
    local target="${TMP_TARGET_FILE:-}"
    if [ -n "$target" ] && [ -f "$target" ]; then
        rm -f "$target" || true
    fi
}
trap __cleanup_tmp EXIT SIGINT SIGTERM
```

## 5. Safe Multi-Character & Multiline String Splitting

Standard `IFS= read -ra` breaks when input contains newlines or multi-character delimiters. Split strings using NUL-delimited streams (`readarray -t -d ''`) paired with `sed -z`:

```bash
function split_by() {
    local sep="${1:-}"
    local dest_arr_name="${2:-}"
    local input_str="${3:-}"

    if [ -z "$sep" ]; then
        echo_error "Separator not passed"
        return 255
    fi

    if ! is_array_var "$dest_arr_name"; then
        echo_error "Destination '$dest_arr_name' is not array"
        return 255
    fi

    local escaped_sep=""
    escaped_sep="$(printf '\%s\n' "$sep" | sed 's/[]\/$*.^[]/\\&/g' | sed ':a;N;$!ba;s/\n/\\n/g')"
    readarray -t -d '' "$dest_arr_name" < <(sed -z "s/${escaped_sep}/\x00/g" < <(printf '\%s' "$input_str"))
    return 0
}
```

* When parsing `KEY=VALUE` lines (such as `env` output), split by `=` and rejoin elements `1..N` with `=` so values containing `=` (tokens, base64 strings, connection URLs) remain intact.

## 6. Atomic Filesystem & System Config Mutations

Never overwrite critical system files (`/etc/sudoers`, `/etc/ssh/sshd_config.d/*`, `/etc/netplan/*`) directly in place:

1. **Stage in temp file**: Write candidate content to a file created via `mktemp`.
2. **Backup original**: Copy the existing destination file to a backup temp path, preserving permissions (`stat --format %a`) and ownership (`stat --format %U:%G`).
3. **Validate before apply**: Run domain validation against the staged file (`visudo -q -c -f "$tmp"`, `sshd -t`) before copying over the destination.
4. **Restore metadata**: Re-apply original `chmod` and `chown` on the destination file after copying, and clean up temporary files.
5. **Directory traversal**: When changing directories inside a function (`pushd` / `cd`), always execute `popd > /dev/null` on both success and failure return paths.

## 7. ShellCheck Discipline

* All `.sh` files must pass `shellcheck` with zero warnings.
* Annotate reusable library functions (which are invoked by downstream scripts rather than in the defining file) with `# shellcheck disable=SC2329` directly above the function signature.
* Never disable ShellCheck warnings globally; place directives inline above the specific line with a clear reason.
