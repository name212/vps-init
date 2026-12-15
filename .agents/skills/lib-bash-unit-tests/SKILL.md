---
name: lib-bash-unit-tests
description: Conventions, test runner integration, assertion patterns, temporary file cleanup, and ShellCheck rules for colocated Bash unit tests (*.test.sh) in lib-bash and consumer repositories. Use whenever writing, updating, or reviewing *.test.sh unit tests.
---

# Bash Unit Testing Standard (`*.test.sh`)

Follow these rules when writing or auditing unit tests in `src/include/*.test.sh` for `lib-bash` and consumer repositories.

## 1. File Placement & Execution Model

* **Colocation**: Place test suites alongside the module under test in `src/include/<module>.test.sh` (e.g., `11_base_yaml.sh` -> `11_base_yaml.test.sh`).
* **Never `source` library modules**: The test runner (`run-tests.mk` / `make tests/run`) automatically prepends the compiled bundle (`lib.sh` or `sync.sh`) before executing `*.test.sh`, and `hack/build.sh` automatically excludes `*.test.sh` from compiled builds.
* **Run commands**:
  * All suites: `make tests/run`
  * Single suite: `make tests/run RUN_ONLY=<module>.test.sh`
  * Keep generated scripts for debugging: `make tests/keep-files/run RUN_ONLY=<module>.test.sh`

## 2. Suite Structure & State Tracking

Every `*.test.sh` file MUST follow this structure:

1. Start with `#!/usr/bin/env bash` and `set -Eeuo pipefail`.
2. Track overall suite pass/fail state in a module-scoped flag (`__PRIVATE_TEST_<MODULE>_RES="true"`).
3. Never abort immediately on the first failed assertion inside helper functions — log `FAIL: ...` via `echo_error`, flip `__PRIVATE_TEST_<MODULE>_RES="false"`, and continue running remaining assertions so all failures surface in one run.
4. At the bottom of the file, invoke `_run_<module>_*_tests` functions, check `__PRIVATE_TEST_<MODULE>_RES == "true"`, log `PASSED` / `FAIL`, and explicitly `exit 0` or `exit 1`.

```bash
#!/usr/bin/env bash

set -Eeuo pipefail

__PRIVATE_TEST_MYMOD_RES="true"

function _mymod_test_ok() {
    local msg="\$1"
    echo_info "OK: \${msg}"
    return 0
}

function _mymod_test_fail() {
    local msg="\$1"
    echo_error "FAIL: \${msg}"
    __PRIVATE_TEST_MYMOD_RES="false"
    return 0
}

function _run_mymod_tests() {
    echo_green "Run 'mymod' tests"
    # assertions...
    return 0
}

_run_mymod_tests

if [[ "\$__PRIVATE_TEST_MYMOD_RES" == "true" ]]; then
    echo_info "PASSED: mymod tests"
    exit 0
fi

echo_error "FAIL: mymod tests"
exit 1
```

## 3. Temporary Files, External Tools & Signal Traps

* **Temporary workspace**: Create a single workspace via `mktemp -d` stored in `__PRIVATE_TEST_<MODULE>_TMP_DIR` and register an idempotent cleanup trap on `EXIT`, `SIGINT`, and `SIGTERM`:

```bash
__PRIVATE_TEST_MYMOD_TMP_DIR=""

# shellcheck disable=SC2329,SC2317
function __cleanup_mymod_test_tmp() {
    local target="\${__PRIVATE_TEST_MYMOD_TMP_DIR:-}"
    if [ -n "\(target" ] && [ -d "\)target" ]; then
        rm -rf "\$target" || true
    fi
}
trap __cleanup_mymod_test_tmp EXIT SIGINT SIGTERM
```

* **Optional external dependencies**: If a test suite requires an external binary that may be absent in minimal environments (e.g., `yq`, `jq`, `screen`), check `command -v` before creating temp dirs or running tests; log `SKIP: ...` via `echo_warn` and `exit 0`.

## 4. Assertions & Edge-Case Coverage

* **Silence expected stderr**: Redirect `2> /dev/null` when testing negative cases that intentionally trigger `echo_error` in the function under test so test logs stay clean.
* **Verify exit codes explicitly**: Capture `$?` in the `else` branch of `if func ...; then` when verifying `255` (invalid arguments / type mismatch) vs `1` (operational failure).
* **Suppress unused `local` warnings on `nameref` targets**: Variables passed by name (`"my_arr"`, `"my_dict"`) appear unused to ShellCheck — annotate them with `# shellcheck disable=SC2034`.
* **Required test matrix per function**:
  * Happy path (strings, files, nested paths, values with spaces).
  * Optional/default environment flags (e.g., `OPTIONAL=true`, `CAN_EMPTY_YAML_FILE=true`, `AS_JSON=true`).
  * Missing/empty/invalid inputs returning `1` or `255`.
  * `nameref` variable state preservation when optional lookup finds nothing.

## 5. ShellCheck Rules for Indirectly Invoked Functions

Functions invoked only via `trap` handlers or passed by name as callbacks (`_transform_fn`) trigger **both** `SC2329` (function never invoked directly) and `SC2317` (commands inside appear unreachable) on older/strict ShellCheck versions.

* Always annotate `trap` cleanup handlers and test callback functions with **both** codes above the function signature:

```bash
# shellcheck disable=SC2329,SC2317
function _my_test_callback() {
    local val="\${1:-}"
    echo -n "\${val^^}"
    return 0
}
```
