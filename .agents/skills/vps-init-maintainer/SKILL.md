---
name: vps-init-maintainer
description: Architecture, lib-bash submodule integration, module load order, phase/command plugin contracts, library reuse rules, argument validation, testing, and CI workflows for the vps-init repository. Use when adding or modifying phases, commands, entrypoints, tests, or Makefile targets in vps-init.
---

# vps-init Repository Guide (`lib-bash` Consumer)

`vps-init` is a pre-Ansible VPS initialization CLI compiled into `sync.sh` on top of the reusable `lib-bash` framework (embedded as a Git submodule under `lib-bash/`).

## 1. Two-Repository Layout & Build Artifacts

Never edit `sync.sh` (the compiled bundle) or files inside `lib-bash/` directly. Edit local sources under `src/` and rebuild.

### Core Framework (`lib-bash/` submodule)
* `lib-bash/src/main_header.sh`: Default shebang + `set -Eeuo pipefail` header.
* `lib-bash/src/include/00_base_*` – `20_base_*`: Core library modules (logging, types, strings, arrays/dicts, filesystem/atomic config sync, package/service abstractions, CLI/ENV argument parser & validators, `GNU screen` wrapping, `expect`, timeout-revert runner, downloads, `jq`, and user management).
* `lib-bash/src/include/99_base_main.sh`: Main CLI orchestrator (`enter_in_screen`, `usage`, `check_binaries_for_main`, `main`) without invoking `main`.
* `lib-bash/hack/build.sh`: Compiler that merges `lib-bash/src/include/*.sh` and local `src/include/*.sh` in `sort -V` order with local `src/main.sh` into `sync.sh`.
* `lib-bash/include.mk.inc`, `lib-bash/lib-bash.mk`, `lib-bash/run-tests.mk`: Reusable Makefile targets (`lib-bash/build/*`, `lib-bash/tests/*`, `lib-bash/deploy/*`, `lib-bash/upgrade/module`).

### Local Repository (`vps-init/`)
* `src/main.sh`: Minimal idempotent `{ ... }` wrapper that invokes `main "$@"` and forwards exit codes via `screen_print_exit_code_for_extract`.
* `src/include/99_phase_base_sshd_*.sh`: Shared domain helpers for SSH daemon configuration phases.
* `src/include/cmd_XX_<name>.sh`: Standalone subcommands (`./sync.sh cmd <name> [args...]`).
* `src/include/phase_XX_<name>.sh`: Ordered initialization pipeline phases (`01` through `99`).
* `src/include/*.test.sh`: Unit tests colocated with local modules (automatically excluded from `sync.sh`).
* `examples/`: Reference `.env` configuration files documenting available variables.
* `makefile-common/`: Git submodule (`makefile-inc/common`) for shared Makefile helpers and CI checks.

## 2. Reuse `lib-bash` Functions (Mandatory)

Before writing any helper function in `vps-init`, check `lib-bash/src/include/` (or `lib-bash/lib-bash.sh`) and **use existing `lib-bash` functions** instead of reimplementing them:

* **Logging (`01_base_echo.sh`)**: `echo_info`, `echo_warn`, `echo_error`, `echo_debug`, `tee_log_command_out*`.
* **Types, Strings & Collections (`02_base_type_*.sh`)**: `is_function_declared`, `is_array_var`, `is_dict_var`, `str_eq`, `str_empty`, `str_upper`, `str_lower`, `trim_spaces*`, `split_by*`, `append_str_with_*`, `join_args_with_separator`, `out_diff`, `files_has_not_diff`, `check_valid_password`, `is_array_empty`, `is_array_has_val`, `is_dict_empty`, `is_dict_has_key`, `dict_get_val`, `dict_get_diff`, `dict_print_diff`.
* **System, Input & FS (`03_base_system_*.sh`)**: `trap_all`, `get_env_value_or_default`, `load_envs_file`, `do_retry_func`, `ask_user`, `ask_user_choice*`, `ask_user_raw`, `check_file_is_not_empty`, `delete_file`, `is_file_path_exists`, `is_dir_path_exists`, `get_path_permission_mode`, `get_path_owner`, `set_path_perm_with_owner`, `set_only_root_perm_for_path`, `create_tmp_file`, `temp_file_with_content`, `tmp_backup_file`, `replace_file`, `sync_file_content*`.
* **Packages, Services & Network (`03_base_system_04..06*.sh`)**: `upgrade_all_packages`, `install_packages`, `check_packages_installed`, `remove_packages`, `systemctl_is_active`, `systemctl_enable_service`, `disable_and_stop_services`, `restart_service_with_revert`, `get_hostname`, `check_is_number_port`, `check_is_ipv4`, `check_is_mac_address`, `get_net_interfaces_from_kernel`.
* **CLI/ENV Parsing & Validators (`05_base_args.sh`, `06_base_validate_*.sh`, `07_base_global_args_*.sh`)**: `extract_value_argument`, `extract_value_argument_no_validate`, `arg_flag_is_set`, `filter_arguments`, `call_validate_fun`, `validate_arg_*`, `parse_not_ask`, `check_config_file_set_and_get`.
* **Safety, Downloads, JSON & Users (`08_base_*` – `20_base_*`)**: `screen_ask_user_no_screen_run`, `do_action_with_with_wait_to_continue`, `download_url`, `download_script_and_run`, `jq_get_key_or_empty`, `add_user`, `add_user_to_group`, `add_user_to_sudoers`, `add_pubkey_for_user`, `users_extract_configuration`.

## 3. Adding a New Phase (`src/include/phase_XX_<name>.sh`)

Create `src/include/phase_XX_<name>.sh` (choosing `XX` to place it in the desired `sort -V` execution sequence) and implement the exact 4-part contract:

```bash
#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck disable=SC2034
PHASES_WITH_INDEX["<name>"]="<XX>"

# Phase execution entrypoint.
#
#   Arguments:
#     $@ - Forwarded CLI arguments after global flags.
#
#   Return errors:
#     1 - Phase execution failed.
# shellcheck disable=SC2329
function phase_<name>_run() {
    local not_ask=""
    not_ask="\((parse_not_ask "\)@")"

    echo_info "Run <name>..."
    return 0
}

# Print CLI and ENV usage help for this phase.
#
#   Arguments:
#     No arguments
# shellcheck disable=SC2329
function phase_<name>_help() {
    echo -n "
    Short description of the phase.
    Options:
      --some-flag VALUE
        Description. Can be provided with env SOME_ENV.
"
}

# Echo the environment variable name that disables this phase when set to "true".
# Echo empty string "" if this phase is mandatory and cannot be disabled.
#
#   Arguments:
#     No arguments
# shellcheck disable=SC2329
function phase_<name>_disable_env() {
    echo -n "DISABLE_<NAME>"
}
```

* Override execution order dynamically if needed by defining `global_reorder_phase(phase_name, current_index)`.
* Update `examples/example.env` with commented-out `DISABLE_<NAME>="true"` and phase-specific ENV variables.
* Phase should be idempotent. Multiple runs phase with same configuration should generate same result.

## 4. Adding a New Command (`src/include/cmd_XX_<name>.sh`)

Create `src/include/cmd_XX_<name>.sh` and register it in `COMMANDS_LIST` (invoked via `./sync.sh cmd <name>`):

```bash
#!/usr/bin/env bash

set -Eeuo pipefail

COMMANDS_LIST+=("<name>")

# Command execution entrypoint.
#
#   Arguments:
#     $@ - Command-specific CLI arguments.
#
#   Return errors:
#     1 - Command failed.
# shellcheck disable=SC2329
function cmd_<name>_run() {
    echo_info "Run command <name>..."
    return 0
}

# Print CLI and ENV usage help for this command.
#
#   Arguments:
#     No arguments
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
* **Environment precedence over `--config`**: `parse_and_apply_config_file` snapshots `env` before sourcing the `.env` config file and restores any pre-existing process environment variables that the `.env` file modified.
* **Interactive confirmation (`--not-ask` / `NOT_ASK`)**: Always parse `not_ask="$(parse_not_ask "$@")"` and forward `"$not_ask"` to `ask_user`, `replace_file`, and `sync_file_content*`.
* **Connection-critical changes**: Any operation that can sever SSH access (changing `sshd` port, `ListenAddress`, `PermitRootLogin`, `PasswordAuthentication`, or network interfaces) MUST:
  1. Warn if running outside `GNU screen` (`screen_ask_user_no_screen_run`).
  2. Backup existing files (`tmp_backup_file`) and validate syntax (`sshd -t`) before restarting.
  3. Restart via `do_action_with_with_wait_to_continue` with a revert callback.

## 6. Testing, CI & Build Verification

* **Unit tests**: Place `<module>.test.sh` in `src/include/`. Test scripts assume `sync.sh` is already prepended (do not `source` modules inside `*.test.sh`). Exit `0` on pass, `1` on failure.
* **Key Makefile targets** (configured with `SET_LIB_BASH_MAIN_FILE = $(CURDIR)/sync.sh` before `include $(CURDIR)/lib-bash/include.mk.inc`):
  * `make build` (`lib-bash/build/main`): Rebuild `sync.sh`.
  * `make tests/run`: Build `sync.sh` and run all `src/include/*.test.sh` tests via `lib-bash/tests/run`.
  * `make tests/run RUN_ONLY=<file>.test.sh`: Run a single test file.
  * `make repo/upgrade/lib-bash` (`lib-bash/upgrade/module`): Upgrade `lib-bash` submodule to the latest tag.
  * `make lib-bash/deploy/no-sudo-password HOST=user@ip [PORT=22] [CONF=path.env]`: Deploy `sync.sh` (and optional config) to `/root/sync/` on a target host.
* **CI Requirements (`.github/workflows/check_pull_request.yml`)**:
  1. `.gitignore` must include all rules from `makefile-common/.gitignore` and `lib-bash/.gitignore` (`make common/git/check/gitignore`).
  2. `sync.sh` **must be rebuilt and committed** whenever `src/` or `lib-bash` changes (`make common/git/check/has-diff` running `make build`).
  3. All `make tests/run` suites must pass.