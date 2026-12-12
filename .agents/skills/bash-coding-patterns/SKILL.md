---
name: bash-coding-patterns
description: Strict Bash 4.2+ syntax, quoting rules, variable/array declarations, control flow formatting, function argument contracts, and nameref validation. Use whenever writing, refactoring, or reviewing any Bash code.
---

# Bash Coding Patterns & Style Rules

Follow these conventions when writing or auditing any Bash (`>= 4.2`) script or function.

## 1. Variables & Quoting

* **Always quote variable expansions**: Wrap every variable reference in double quotes (`"$user_input"`, `"${optional_var:-}"`, `"${arr[@]}"`) to prevent word splitting and globbing.
* **Single quotes for literal strings**: Use single quotes (`'literal text'`) for strings that do not require variable or escape expansion.
* **Quote numeric values**: Always quote numeric literals in assignments, comparisons, and arguments (`local count="0"`, `num_eq "$ret_code" "0"`).
* **No `$$var` double-dollar expansions**: Using `$$var` expands the current process PID (`$$`) followed by `var` and is almost always a bug in pure Bash scripts (outside Makefiles). Use `"$var"` or indirect expansion `"${!var}"`.
* **Brace-delimit interpolated variables**: Avoid awkward string concatenation; wrap variables inside strings with `{}`:

```bash
echo "Start iteration ${var}..."
echo "${first}sep{second}"
```

* **Local declarations with command substitution**: Always declare variables with `local` inside functions. Never combine `local` and a failing command substitution on the same line because `local` masks the command's exit code under `set -e`:

```bash
# Bad: local masks exit code
local out="$(failing_cmd)"

# Good: preserves exit code
local out=""
if ! out="$(failing_cmd)"; then
    echo_error "Command failed"
    return 1
fi
```

## 2. Arrays & Associative Arrays

* **Explicit type flags**: Always declare indexed arrays with `-a` and associative arrays with `-A`:

```bash
local -a local_arr=()
declare -a global_arr=()

local -A local_dict=()
declare -A global_dict=()
```

* **Multiline formatting for > 2 elements**: When initializing an array with more than 2 items, place each element on its own line:

```bash
local -a arr=(
    "first"
    "second"
    "third"
)
```

* **No commas between elements**: Bash array elements are whitespace-separated; commas become part of the element string:

```bash
# Bad
local -a arr=(
    "first",
    "second",
)

# Good
local -a arr=(
    "first"
    "second"
)
```

* **Always quote array elements**: Every literal element in an array declaration must be quoted (`"first"`, `'second'`), never bare words (`first`).

## 3. Control Flow (`if` / `for` / `while`)

* **Single-line `then` and `do`**: Always place `; then` and `; do` on the same line as the `if`, `for`, or `while` header:

```bash
# Good
if [ -z "$var" ]; then
    if_body
fi

for i in $(seq 1 10); do
    for_body
done

# Bad
if [ -z "$var" ]
then
    if_body
fi
```

* **Iterating indexed arrays**: Always quote `"${arr[@]}"` with `@` inside `${}`:

```bash
for v in "${arr[@]}"; do
    echo "$v"
done
```

* **Iterating associative arrays**: Always quote `"${!dict[@]}"` with `!` and `@` inside `${}`. If the value is used in the loop body, extract it into a `local` variable on the very first line of the loop:

```bash
for k in "${!dict[@]}"; do
    local v="${dict[$k]}"
    echo "k: {v}"
done
```

* **Subshells in `for` loops**: Do **not** quote command substitutions used to generate word lists in `for` loops:

```bash
for i in $(seq 1 10); do
    echo "$i"
done
```

* **Regex matching in `[[ ... ]]`**: Do **not** quote the right-hand regular expression pattern or regex variable in `=~`, or Bash will match it as a literal string:

```bash
if [[ "$var" =~ ^prefix_.* ]]; then
    echo "Matched"
fi
```

* **Bounded `while` loops**: Every `while` loop must contain at least one `if` statement with a `break` or `return` exit condition to prevent infinite loops.

## 4. Function Arguments & Validation

* **Quote all arguments at call sites**: Wrap every argument passed to a function or external command in quotes:

```bash
do_func 'arg' "var" "@"
```

* **Bind positional arguments at the top**: Assign every positional parameter (`$1`, `$2`, ...) to a named `local` variable at the very start of the function in the exact order passed (followed by `shift` if forwarding remaining `"$@"`):

```bash
function my_awesome() {
    local first_argument="$1"
    local second_argument="${2:-}"

    body_of_function
}
```

* **Naming convention for `nameref` and callback parameters**: Arguments expecting a variable name (for `local -n`) or a callback function name must use the suffix `_dest_(arr|dict|str|func)_name` or `_func_name`:

```bash
local labels_dest_dict_name="$1"
local split_vals_dest_arr_name="$2"
local id_dest_str_name="$3"
local my_callback_func_name="$4"
```

* **Validate `nameref` targets and callbacks immediately**:
  * For associative arrays, verify with `is_dict_var` (implement using `declare -p -- "$var_name"` checking `declare -A *` if missing in the project).
  * For indexed arrays, verify with `is_array_var` (implement using `declare -p -- "$var_name"` checking `declare -a *` if missing).
  * For callback functions or dynamic function invocations via variable, verify with `is_function_declared` (implement using `declare -F "$fn" > /dev/null` if missing) right after binding the argument.
  * On validation failure, log the offending variable name and expected type to `stderr` and return `255`:

```bash
function my_awesome() {
    local labels_dest_dict_name="$1"
    local my_callback_func_name="$2"

    if ! is_dict_var "$labels_dest_dict_name"; then
        echo_error "labels destination variable '$labels_dest_dict_name' is not dict"
        return 255
    fi

    if ! is_function_declared "$my_callback_func_name"; then
        echo_error "callback function '$my_callback_func_name' is not declared"
        return 255
    fi

    if "$my_callback_func_name" 'arg'; then
        return 0
    fi
    return 1
}
```

* **Return `255` on invalid arguments**: Use exit code `255` to distinguish invalid arguments / internal type errors from operational failure (`1`):

```bash
function do_work() {
    local arg="${1:-}"
    if [ -z "$arg" ]; then
        echo_error "arg is empty"
        return 255
    fi
}
```

## 5. Function Body & Error Handling

* **Never call `nameref` or callback functions inside subshells (`$()`)**: Subshells discard variable mutations made through `local -n` and break callbacks that rely on `nameref` side effects.
* **Route diagnostics to `stderr`**: Use `echo_debug`, `echo_info`, `echo_warn`, `echo_error` (or `>&2`) for all status and error logs. Reserve `stdout` strictly for return values (`echo -n "$res"`).
* **Guard command calls under `set -Eeuo pipefail`**: Check every fallible command/function with `if`, `if !`, or `|| true`:

```bash
if do_func; then
    true
fi

if ! do_func; then
    return 1
fi

do_func || true
```

* **Capturing exit codes safely (`else` branch only)**: Never read `$?` inside an `if ! cmd; then` block (`$?` is already inverted to `0`), and never declare `local ret_code="$?"` on the same line (`local` resets `$?` to `0`). Pre-declare `local ret_code="0"` before `if` and capture `$?` in the `else` branch:

```bash
# Good
local ret_code="0"
if do_func; then
    true
else
    ret_code="$?"
    echo_error "do_func failed with code ${ret_code}"
    return "$ret_code"
fi

# Bad: ret_code is always 0 inside negated if or when combined with local
if ! do_func; then
    local ret_code="$?"
fi
```
