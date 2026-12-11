---
name: vps-init-maintainer
description: Architecture, build pipeline, module ordering, phase/command plugin contracts, argument validation, testing, and deployment workflows for the vps-init (lib-bash) repository. Use when adding or modifying phases, commands, base library modules, tests, or Makefile targets in vps-init.
---

# vps-init (lib-bash) Repository Guide

`vps-init` is both a standalone pre-Ansible VPS initialization CLI (`sync.sh`) and an inheritable Bash framework (`lib.sh`, `lib-bash.sh`, `lib-shebang.sh`) designed to be embedded as a Git submodule in child initialization projects.

## 1. Repository Layout & Build Artifacts

Do **not** edit generated root artifacts (`sync.sh`, `lib.sh`, `lib-bash.sh`, `lib-shebang.sh`) directly. Edit sources under `src/` and rebuild.

* **`src/include/*.sh`**: Modular source files concatenated in `sort -V` (version sort) order by `hack/build.sh`.
* **`src/include/*.test.sh`**: Unit tests colocated with modules; automatically excluded from compiled bundles.
* **`src/main_header.sh`**: Shebang + `set -Eeuo pipefail` header prepended to `sync.sh`.
* **`src/main.sh`**: CLI entrypoint wrapped in `{ ... }` (`# start idempotent run`) for safe in-place script updates.
* **`hack/build.sh`**: Compiler script. Strips per-file `#!/usr/bin/env bash` and `set -Eeuo pipefail` headers, wraps each module in `# Start <path>` / `# End <path>` markers, and outputs:
  * `sync.sh` (`make build`): Full executable (`main_header.sh` + all `src/include/*.sh` + `main.sh`).
  * `lib.sh` (`make build/lib`): Full library (base + phases + commands) without `main.sh`.
  * `lib-bash.sh` (`make build/lib`): Core framework only (files matching `.*[0-9]+_base_.+\.sh`).
  * `lib-shebang.sh` (`make build/lib`): Standalone POSIX `sh` copy of `src/include/03_base_system_01_bash_02_shebang.sh` for re-executing scripts invoked under `/bin/sh`.
* **`makefile-common/`**: Git submodule (`makefile-inc/common`) providing shared Makefile helpers (`INCLUDE_ECHO`, `INCLUDE_GIT_OPS`, `common/git/check/has-diff`, `common/git/check/gitignore`, etc.).

### Child Project Inheritance
Child repos include `vps-init` as a submodule and invoke `hack/build.sh` with `PARENT_BUILD_ROOT_DIR=<path-to-vps-init>` (and optional `SKIP_FILES="file1.sh,file2.sh"`). Parent `src/include/` files are merged first, followed by child `src/include/` files.

## 2. Module Naming & Load Order (`sort -V`)

File names in `src/include/` strictly control dependency resolution order during `sort -V`:

1. **`00_base_const_fn.sh`**: Global script constants (`CONST_SCRIPT_NAME`, `WORKING_DIR`, `CONST_NEW_LINE`) and low-level helpers.
2. **`01_base_echo.sh`**: Colored `stderr` loggers (`echo_info`, `echo_warn`, `echo_error`, `echo_debug`), file logging (`PRIVATE_SCRIPT_LOG_FILE`), and `tee_log_command_out*`.
3. **`02_base_type_*.sh`**: Type checks (`is_function_declared`, `is_array_var`, `is_dict_var`), string ops (`trim`, `split`, `join`, `escape`, colored `diff`), integers, password policy (`check_valid_password`), arrays, associative arrays (`dict_*`), and timestamps.
4. **`03_base_system_*.sh`**:
   * `01_bash_*`: `trap_all`, `get_env_value_or_default`, `get_envs_dict`, `load_envs_file`, `do_retry_func`, POSIX shebang re-runner.
   * `02_input.sh`: `ask_user`, `ask_user_choice*`, `ask_user_raw` (respecting `CONST_NOT_ASK_VAL`).
   * `03_fs_*`: Validation, path checks, `stat`/`chmod`/`chown` wrappers, temp files/backups (`CONST_FS_SYNC_TMP_DIR_DEFAULT="/root/tmp-sync"`), and diff-checked file replacement (`replace_file`, `sync_file_content*`).
   * `04_pkg.sh`: Package manager abstraction (`SYS_PACKAGES_ENGINE=apt|apk`) via `upgrade_all_packages`, `install_packages`, `check_packages_installed`, `remove_packages`.
   * `05_service.sh`: Init system abstraction (`SYS_SERVICE_ENGINE=systemctl|service`) via `disable_and_stop_services`, `restart_service_with_revert`.
   * `06_net.sh`: Hostname, port, IPv4, MAC address, and `/proc/net/dev` helpers.
5. **`04_base_phases.sh`**: Phase (`PHASES_WITH_INDEX`) and command (`COMMANDS_LIST`) registry/runner.
6. **`05_base_args.sh` & `06_base_validate_*.sh`**: CLI flag + ENV extraction and validation framework.
7. **`07_base_global_args_*.sh`**: Global CLI flags (`-h|--help`, `--config`, `--skip-remove-config-on-phase`, `--not-ask`, `--log-*`, `--screen-*`, `--tmp-dir`).
8. **`08_base_expect.sh` & `08_base_screen.sh`**: `coproc`-based expect automation and `GNU screen` self-wrapping (`CONST_FAIL_MAIN_EXIT_CODE_PREFIX="Main returns exit code:"`).
9. **`09_base_run_ask_or_revert.sh`**: `do_action_with_with_wait_to_continue` — executes connection-risking changes, waits `DEFAULT_LOST_CONNECTION_WAIT_SEC` (200s) for user confirmation, and runs a revert callback on timeout.
10. **`11_base_*.sh` & `20_base_users_*.sh`**: `curl` downloaders, `jq_get_key_or_empty`, user/group/`sudoers`/`authorized_keys` management.
11. **`99_phase_base_*.sh`**: Shared domain helpers for phases (e.g. `99_phase_base_sshd_*.sh`).
12. **`cmd_XX_<name>.sh`**: Standalone subcommands (`sync.sh cmd <name>`).
13. **`phase_XX_<name>.sh`**: Ordered initialization pipeline steps (`01` through `99`).

## 3. Adding a New Phase (`phase_XX_<name>.sh`)

Create `src/include/phase_XX_<name>.sh` (choosing `XX` to place it in the desired execution sequence) and implement the exact 4-part contract:

```bash
#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
PHASES_WITH_INDEX["<name>"]="<XX>"

# shellcheck disable=SC2329
function phase_<name>_run() {
    # Phase implementation; return 0 on success, 1 on failure
    return 0
}

# shellcheck disable=SC2329
function phase_<name>_help() {
    echo -n "
    Short description of the phase.
    Options:
      --some-flag VALUE
        Description. Can be provided with env SOME_ENV.
"
}

# shellcheck disable=SC2329
function phase_<name>_disable_env() {
    # Echo ENV name that disables this phase when set to "true",
    # or echo -n "" if the phase is mandatory and cannot be disabled.
    echo -n "DISABLE_<NAME>"
}
```

* Child projects can dynamically override phase execution order by defining `global_reorder_phase(phase_name, current_index)`.
* Update `examples/example.env` with commented-out `DISABLE_<NAME>="true"` and phase-specific ENV variables.

## 4. Adding a New Command (`cmd_XX_<name>.sh`)

Create `src/include/cmd_XX_<name>.sh` and register it in `COMMANDS_LIST`:

```bash
#!/usr/bin/env bash

set -Eeuo pipefail

COMMANDS_LIST+=("<name>")

# shellcheck disable=SC2329
function cmd_<name>_run() {
    # Command logic
    return 0
}

# shellcheck disable=SC2329
function cmd_<name>_help() {
    echo -n "
    Short description of command.
    Options:
      ...
"
}
```

## 5. Argument Parsing, Config Precedence & Safety Rules

* **Unified CLI + ENV extraction**:
  * Value args: `extract_value_argument "--flag-name" "ENV_NAME" "validator_fn" "$@"` (or `extract_value_argument_no_validate`).
  * Boolean flags: `arg_flag_is_set "--flag-name" "ENV_NAME" "$@"`.
* **Validator signature**: Every validator takes `("$val" "$arg_passed")`, echoes normalized output to `stdout`, and delegates to `call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED|$CONST_VALIDATE_SHOULD_OPTIONAL" "<check_fn>" "$val" "$passed"`.
* **Environment precedence over `--config`**: `parse_and_apply_config_file` snapshots `env` before sourcing the `.env` config file and restores any pre-existing process environment variables that the `.env` file modified. Always pass options via CLI flags or ENV variables so explicit overrides win over config files.
* **Interactive confirmation (`--not-ask` / `NOT_ASK`)**: Always parse `not_ask="$(parse_not_ask "$@")"` and forward `"$not_ask"` to `ask_user`, `replace_file`, and `sync_file_content*`.
* **Connection-critical changes**: Any operation that can sever SSH access (changing `sshd` port, `ListenAddress`, `PermitRootLogin`, `PasswordAuthentication`, or network interfaces) MUST:
  1. Warn if running outside `GNU screen` (`screen_ask_user_no_screen_run`).
  2. Backup existing files (`tmp_backup_file`) and validate syntax (`sshd -t`) before restarting.
  3. Restart via `do_action_with_with_wait_to_continue` with a revert function.

## 6. Testing, CI & Build Verification

* **Unit tests**: Place `<module>.test.sh` in `src/include/`. Test scripts assume `lib.sh` is already prepended (do not `source` modules inside `*.test.sh`). Exit `0` on pass, `1` on failure.
* **Key Makefile targets**:
  * `make build/all`: Rebuild `sync.sh`, `lib.sh`, `lib-bash.sh`, and `lib-shebang.sh`.
  * `make tests/run`: Build libraries and run all `src/include/*.test.sh` tests via `run-tests.mk`.
  * `make tests/run RUN_ONLY=<file>.test.sh`: Run a single test file.
  * `make deploy/no-sudo-password HOST=user@ip [PORT=22] [CONF=path.env]`: Deploy `sync.sh` (and optional config) to `/root/sync/` on a target host.
* **CI Requirements (`.github/workflows/check_pull_request.yml`)**:
  1. `.gitignore` must include all rules from `makefile-common/.gitignore` (`make common/git/check/gitignore`).
  2. Built artifacts (`lib.sh`, `lib-bash.sh`, `lib-shebang.sh`, `sync.sh`) **must be rebuilt and committed** whenever `src/` changes (`make build/all` verified by `common/git/check/has-diff`).
  3. All `make tests/run` suites must pass (PR label `tests/skip/expect` sets `BASH_TESTS_SKIP_EXPECT_TESTS=true` to skip `coproc` expect tests in constrained environments).
  