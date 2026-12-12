---
name: bash-function-docs
description: Standard header docblock conventions for Bash functions, including descriptions, positional/variadic arguments, callback contracts, environment variables, and return exit codes. Use when writing, documenting, or reviewing Bash functions.
---

# Bash Function Documentation Standard

Every Bash function (public and private) MUST be preceded by a structured `#` comment block directly above the function signature (and above any `# shellcheck disable=...` directive).

## 1. Docblock Template

```bash
# <Short summary of what the function does>
# <Additional multiline details, side effects, stdout/stderr behavior, or caveats>
#
#   Arguments:
#     $1 - <Description of the first argument>
#          Required. (or Optional. Default: <value>)
#     $2 - <Description of the second argument>
#          Required. (or Optional. Default: <value>)
#     $... - <Description of variadic trailing arguments, lists, or passthrough args>
#            Optional.
#
#   Envs:
#     ENV_VAR_NAME=value - <Description of how this environment variable affects behavior>
#
#   Return errors:
#     0 - <Success condition (optional to list if standard)>
#     1 - <Operational failure description>
#     255 - <Invalid arguments, type mismatch, or internal error>
```

## 2. Section Rules

### Description (Top Lines)
* Start immediately with `# <Description>` (do not repeat the function name unless needed for clarity).
* Use multiple `#` lines if the function mutates global state, writes to `stdout`, modifies files, or has non-obvious preconditions.
* Separate the description from `Arguments:` with a single empty `#` line.

### `Arguments:` Section (Mandatory)
* Every function docblock MUST include `Arguments:`.
* If the function takes **no parameters**, explicitly write:
  ```bash
  #   Arguments:
  #     No arguments
  ```
* For positional arguments (`$1`, `$2`, ...):
  * Align descriptions cleanly with ` - `.
  * On the indented line below each argument, explicitly state whether it is **`Required.`** or **`Optional.`** (with its default value if applicable).
  * For `nameref` destination arguments (`*_dest_arr_name`, `*_dest_dict_name`, `*_dest_str_name`), specify the expected variable type (e.g., `Name of destination indexed array variable. Required.`).
* For variadic arguments or arguments forwarded directly to an inner command/callback, document them using **`$...`**:
  ```bash
  #     $... - Additional arguments passed directly to the callback function
  #            starting from its second positional parameter.
  #            Optional.
  ```

### `Envs:` Section (Optional)
* Include `Envs:` **only** if the function reads or exports environment variables. Omit the section completely if no environment variables are used.
* Format each entry as `VAR_NAME=<expected_format_or_value> - <description>`.

### `Return errors:` Section (Mandatory)
* Document every non-zero exit code the function can return (`1`, `2`, `254`, `255`, etc.) and what triggers it.
* Always include `255` when the function validates arguments, variable types (`is_dict_var`, `is_array_var`), or callback declarations (`is_function_declared`).

## 3. Documenting Callback Arguments

When an argument accepts a function name (`*_func_name`), document its full invocation contract nested under that argument:
1. **`Arguments:`** — what positional arguments the host function passes into the callback (`$1`, `$2`, `$...`).
2. **`Envs:`** (if applicable) — any environment variables exported or set before invoking the callback.
3. **`Function can return next codes:`** (or `Return codes:`) — how the host function handles specific exit codes returned by the callback.

```bash
# Iterate over files matching a glob pattern and invoke a handler function for each match.
# Outputs concatenated stdout from the callback function.
#
#   Arguments:
#     $1 - Directory path to cd into before running, or empty string to run in current dir.
#          Optional. Default: ""
#     $2 - Glob pattern used to match files (e.g. "./**/*.sh").
#          Required.
#     $3 - Callback function name to invoke for each matched file.
#          Required.
#          Arguments:
#            $1 - Matched file path
#            $... - Extra arguments forwarded from the outer call
#          Envs:
#            CURRENT_GLOB_INDEX=num - Zero-based index of the current iteration
#          Function can return next codes:
#            0 - Continue iteration normally.
#            254 - Skip file and continue iteration; outer function still returns 0.
#            255 - Record failure and continue iteration; outer function returns 1 at the end.
#            [1-253] - Abort immediately and return this exit code from outer function.
#     $... - Additional arguments passed to the callback starting from $2.
#            Optional.
#
#   Return errors:
#     1 - One or more callback invocations returned 255.
#     [2-253] - Propagated exit code when callback fails fast.
#     255 - Invalid arguments, undeclared callback function, or directory change error.
# shellcheck disable=SC2329
function foreach_dir_by_glob() {
    local dir_to_do="${1:-}"
    local glob_str="${2:-}"
    local to_do_func_name="${3:-}"
    ...
}
```

## 4. Complete Example (Standard Function)

```bash
# Check if an associative array contains a given key.
#
#   Arguments:
#     $1 - Name of the associative array variable to inspect.
#          Required.
#     $2 - Key string to look up in the associative array.
#          Required.
#
#   Return errors:
#     1 - Key is not present in the associative array.
#     255 - Passed variable name is empty or is not an associative array.
# shellcheck disable=SC2329
function is_dict_has_key() {
    local target_dict_name="${1:-}"
    local key="${2:-}"
    ...
}
```