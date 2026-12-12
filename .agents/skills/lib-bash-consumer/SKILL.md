---
name: lib-bash-consumer
description: Architecture, build pipeline, submodule integration, phase/command plugin contracts, argument validation, testing, and CI workflows for repositories built on top of the lib-bash framework. Use when adding or modifying phases, commands, entrypoints, tests, or Makefile targets in a lib-bash consumer repository.
---

# `lib-bash` Consumer Repository Guide

This repository builds a standalone initialization CLI (`sync.sh`) by extending the reusable `lib-bash` framework (embedded as a Git submodule under `lib-bash/`).

## 1. Two-Repository Architecture & File Layout

Never edit `sync.sh` (the compiled bundle) or files inside `lib-bash/` directly. Edit local sources under `src/` and rebuild.

### Core Framework (`lib-bash/` submodule)
* `lib-bash/src/main_header.sh`: Default shebang + `set -Eeuo pipefail` header.
* `lib-bash/src/include/00_base_*` – `20_base_*`: Core utilities (logging, types, strings, `nameref` arrays/dicts, filesystem/atomic config replacement, package/service abstractions, CLI/ENV argument parser & validators, `GNU screen` self-wrapping, `expect`, and timeout-revert runner).
* `lib-bash/src/include/99_base_main.sh`: Framework entrypoint functions (`enter_in_screen`, `usage`, `check_binaries_for_main`, `main`) without invoking `main`.
* `lib-bash/hack/build.sh`: Compiler that merges parent (`lib-bash`) and child (`src/`) modules into `sync.sh`.
* `lib-bash/run-tests.mk`: Reusable Makefile test runner (`lib/tests/run`).

### Consumer Repository (`./`)
* `src/main.sh`: Minimal executable wrapper that invokes `main "$@"` inside an idempotent `{ ... }` block.
* `src/include/99_phase_base_*.sh`: Domain-specific shared helpers used across multiple local phases.
* `src/include/cmd_XX_<name>.sh`: Standalone subcommands (`./sync.sh cmd <name>`).
* `src/include/phase_XX_<name>.sh`: Ordered initialization phases executed by `./sync.sh`.
* `src/include/*.test.sh`: Unit tests colocated with local modules (automatically excluded from `sync.sh`).
* `examples/`: Example `.env` configuration files documenting available variables.
* `makefile-common/`: Git submodule (`makefile-inc/common`) for shared Makefile targets and CI checks.

## 2. Build Pipeline & Load Order (`sort -V`)

`lib-bash/hack/build.sh` builds `sync.sh` when invoked with `PARENT_BUILD_ROOT_DIR=$(CURDIR)/lib-bash`:

1. Prepends `src/main_header.sh` (resolved from local `src/` if overridden, otherwise from `lib-bash/src/`).
2. Concatenates all `lib-bash/src/include/*.sh` (excluding `*.test.sh`) sorted via `sort -V`.
3. Concatenates all local `src/include/*.sh` (excluding `*.test.sh`) sorted via `sort -V`.
4. Appends local `src/main.sh` at the end, after all `PHASES_WITH_INDEX` and `COMMANDS_LIST` registrations have executed.
5. Strips per-file `#!/usr/bin/env bash` and `set -Eeuo pipefail` headers and wraps each module in `# Start <path>` / `# End <path>` markers.

Optional build environment variables:
* `SKIP_FILES="file1.sh,file2.sh"`: Comma-separated basenames to exclude from the build.
* `DEST_FILE=<path>`: Override target output filename (default `sync.sh`).

## 3. Minimal `src/main.sh` Contract

Because `99_base_main.sh` in `lib-bash` only defines `main` and its helpers, the consumer repository's `src/main.sh` MUST trigger execution and forward exit codes for `GNU screen`:

```bash
#!/usr/bin/env bash

# start idempotent run
{

set -Eeuo pipefail

# Optional: override default help banner
# export INIT_MSG_HELP="Init target system."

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
```

## 4. Adding a New Phase (`src/include/phase_XX_<name>.sh`)

Choose a two-digit index `XX` (`01`–`99`) to set the execution order, register the phase in `PHASES_WITH_INDEX`, and implement the three required functions:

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
    Short description of what this phase does.
    Options:
      --example-flag VALUE
        Description. Can be provided with env EXAMPLE_ENV.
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

* To dynamically reorder phases without renaming files, define `global_reorder_phase(phase_name, current_index)` and echo the new index string.
* Document every new `DISABLE_<NAME>` and phase-specific variable in `examples/example.env`.

## 5. Adding a New Command (`src/include/cmd_XX_<name>.sh`)

Commands are standalone subcommands invoked via `./sync.sh cmd <name> [args...]`:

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
      --some-arg VALUE
        Description. Can be provided with env SOME_ENV.
"
}
```

## 6. Argument Parsing, Config Precedence & Safety Rules

* **Unified CLI + ENV extraction**:
  * Value arguments: `extract_value_argument "--flag-name" "ENV_NAME" "validator_fn" "$@"` (or `extract_value_argument_no_validate`).
  * Boolean flags: `arg_flag_is_set "--flag-name" "ENV_NAME" "$@"`.
* **Validator contract**: Validators accept `("$val" "$arg_passed")`, write normalized output to `stdout`, and delegate to `call_validate_fun "$CONST_VALIDATE_SHOULD_PASSED|$CONST_VALIDATE_SHOULD_OPTIONAL" "<check_fn>" "$val" "$passed"`.
* **ENV precedence over `--config`**: `parse_and_apply_config_file` snapshots process environment variables before sourcing the `.env` file and restores any pre-existing variables modified by the file.
* **Respect `--not-ask` / `NOT_ASK`**: Parse `not_ask="$(parse_not_ask "$@")"` and pass `"$not_ask"` to `ask_user`, `replace_file`, and `sync_file_content*`.
* **Connection-risking mutations**: Any action that may drop SSH/network connectivity (e.g., `sshd` port/auth changes, network reconfiguration) MUST:
  1. Warn when executed outside `GNU screen` (`screen_ask_user_no_screen_run`).
  2. Backup existing configs (`tmp_backup_file`) and validate syntax before restarting services.
  3. Use `do_action_with_with_wait_to_continue` with a revert callback so failed/unconfirmed changes automatically roll back after `DEFAULT_LOST_CONNECTION_WAIT_SEC`.

## 7. Makefile Targets, Testing & CI

### Standard Makefile Integration
```makefile
include $(CURDIR)/makefile-common/include.mk.inc
include $(CURDIR)/lib-bash/run-tests.mk

LIB_BASH_DIR = $(CURDIR)/lib-bash
SYNC_FILE = $(CURDIR)/sync.sh

build: export PARENT_BUILD_ROOT_DIR = $(LIB_BASH_DIR)
build: export DEST_FILE = $(SYNC_FILE)
build: ## Build sync.sh
	@$(LIB_BASH_DIR)/hack/build.sh

tests/run: export LIB_FILE = $(SYNC_FILE)
tests/run: export INCLUDE_DIR = src/include
tests/run: build lib/tests/run ## Run repository tests
```

### Verification & CI Rules
* **Unit tests**: Place `<module>.test.sh` in `src/include/`. Tests run with `sync.sh` (or `lib.sh`) already prepended — do not `source` individual modules inside `*.test.sh`. Run all tests via `make tests/run` or a single suite via `make tests/run RUN_ONLY=<file>.test.sh`.
* **Upgrading `lib-bash`**: Run `make common/git/submodule/upgrade/latest SUBMODULE_DIR="lib-bash"` and rebuild `sync.sh`.
* **CI gates**:
  1. Root `.gitignore` must include all entries from `makefile-common/.gitignore` (`make common/git/check/gitignore`).
  2. `sync.sh` must be rebuilt and committed whenever `src/` or `lib-bash` changes (`make common/git/check/has-diff TARGET_NAME=build FILES_TO_CHECK="sync.sh"`).
  3. All `make tests/run` test suites must pass.
  