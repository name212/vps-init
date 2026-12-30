# vps-init

Pre-Ansible virtual private server (and VM) initialization CLI built on top of [lib-bash](https://github.com/name212/lib-bash).

Compiles into a single self-contained executable (`sync.sh`) that prepares a fresh Ubuntu/Debian/Alpine host before running Ansible: upgrades packages, creates admin users with `sudo` and SSH keys, hardens `sshd` with automatic timeout-based rollback, configures hostname, Docker, NVIDIA GPU drivers/Container Toolkit, disable `atop`, GitLab Runner, `werf`, and shell aliases.

## Download

### Direct script link

```bash
curl -fsSL https://raw.githubusercontent.com/name212/vps-init/refs/tags/v0.13.0/sync.sh > ./sync.sh && chmod 755 ./sync.sh
```

### Add as submodule to your project

Also, you can add `vps-init` to your project and [extend](#development) base initialization:

- add submodule 
```bash
git submodule add git@github.com:name212/vps-init.git vps-init
```
- prepare makefile
  ```Makefile
  include $(CURDIR)/vps-init/include.mk.full.inc

  VPS_INIT_DIR = $(CURDIR)/vps-init

  export HELP_LIBRARIES_FIRST = true
  export HELP_LIBRARIES_OUT = $(VPS_INIT_DIR),$(VPS_INIT_DIR)/lib-bash

  LIB_BASH_MAIN_FILE = sync.sh

  ##@ Build & Tests

  build: lib-bash/build/main ## Build sync.sh

  tests/run: export LIB_FILE = $(VPS_INIT_DIR)/lib-bash/lib.sh
  tests/run: export INCLUDE_DIR = src/include
  tests/run: lib-bash/build/main lib-bash/tests/run ## Run vps-init tests
    @##~ RUN_ONLY=FILENAME - Run only one test file. Optional.

  tests/keep-files/run: export KEEP_TEST_SCRIPTS = true
  tests/keep-files/run: tests/run ## Run vps-init tests with keeping temp test files

  ##@ Upgrade submodules

  repo/upgrade/vps-init: ## Upgrade vps-init submodule
  	@##~ CHECKOUT_TO=GIT_REF_OR_TAG - if passed checkout to passed ref, otherwise to latest tag
  	@${INCLUDE_MAKEFILE_GIT_MODULE} \
  	update_submodule_to_latest "$(VPS_INIT_DIR)" "vps-init" "$${CHECKOUT_TO:-}"; \
  	exit $$?

  .PHONY: build tests/run tests/keep-files/run repo/upgrade/vps-init
  ```

- upgrade to latest tag
  ```bash
  make repo/upgrade/vps-init
  ```

- add include file to your `Makefile`:
  - with all submodules:
    ```Makefile
    include $(CURDIR)/vps-init/include.mk.full.inc

    ...
    ```
  - only `vps-init` module:
    ```Makefile
    include $(CURDIR)/makefile-git-crypt/include.mk.full.inc
    include $(CURDIR)/vps-init/include.mk.inc

    ...
    ```

## Upgrade

If you prepare `Makefile` in [download step](#add-as-submodule-to-your-project), just run:
```bash
make repo/upgrade/vps-init
```

## Quick Start

### 1. Deploy and Run via Makefile (`lib-bash` targets)

Build `sync.sh` (or use the pre-built `sync.sh` from the repository root) and deploy it to a target server into `/root/sync/sync.sh` (with optional `CONF` copied to `/root/sync/conf.env`):

- **Passwordless `sudo` on remote host:**

```bash
make lib-bash/deploy/no-sudo-password HOST="ubuntu@203.0.113.10" PORT="22" CONF="./my-host.env"
```

- **Prompt for `sudo` password (hidden input via `stty -echo`):**

```bash
make lib-bash/deploy/with-sudo-password HOST="ubuntu@203.0.113.10" PORT="22" CONF="./my-host.env"
```

- **Rebuild `sync.sh` and deploy in one step (debug):**

```bash
make lib-bash/deploy/debug/no-sudo-password HOST="ubuntu@203.0.113.10" CONF="./my-host.env"
# or with sudo password prompt:
make lib-bash/deploy/debug/with-sudo-password HOST="ubuntu@203.0.113.10" CONF="./my-host.env"
```

- **Run on the target host inside `GNU screen` with logging:**

```bash
ssh -o ServerAliveInterval=5 -o ServerAliveCountMax=5 ubuntu@203.0.113.10 -p 22

sudo /root/sync/sync.sh \
  --screen-enable-run-via-screen \
  --screen-records-dir /root/screen-sync \
  --log-file /root/host-sync.log \
  --log-add-unix-seconds-to-file-path \
  --config '/root/sync/conf.env'
```

- **Cleanup deployed files from remote host:**

```bash
make lib-bash/deploy/cleanup/no-sudo-password HOST="ubuntu@203.0.113.10" PORT="22"
# or with sudo password prompt:
make lib-bash/deploy/cleanup/with-sudo-password HOST="ubuntu@203.0.113.10" PORT="22"
```

### 2. CLI Execution Modes

- **Run all enabled phases in order:**
  ```bash
  sudo ./sync.sh --config ./my-host.env
  ```
- **Run a single phase** (global options must be passed **before** `phase` or via environment variables):
  ```bash
  sudo ./sync.sh --not-ask phase sshd --sshd-port 2222
  ```
- **Run a standalone command** (global options must be passed **before** `cmd` or via environment variables):
  ```bash
  sudo ./sync.sh cmd gitlab_register_runner --gitlab-runner-config gitlab.env
  ```
- **Show help (global, single phase, or single command):**
  ```bash
  ./sync.sh --help
  ./sync.sh phase sshd --help
  ./sync.sh cmd virtualbox_init_vm --help
  ```

## Global Options

All global CLI flags and environment variables (`--help`, `--config`, `--skip-remove-config-on-phase`, `--not-ask`, `--log-*`, `--screen-*`, `--tmp-dir`) are provided by `lib-bash`. See [lib-bash Global CLI Arguments](https://github.com/name212/lib-bash#global-cli-arguments--environment-variables) for full details.

## Configuration Examples (`config.env`)

Reference template with all supported variables is located at [`examples/example.env`](./examples/example.env). Pre-existing process environment variables always take precedence over values in `--config`.

### Example 1: Minimal Pre-Ansible VPS Bootstrap

Upgrades OS packages, installs Python/tools, creates an `ansible` user with passwordless `sudo` and SSH key, sets hostname, hardens SSH on a custom port, and disables optional components (Docker, GitLab, werf):

```env
# Users (indexed starting from 0)
ADD_USER_0_NAME="ansible"
ADD_USER_0_SUDO="true"
ADD_USER_0_SUDO_NO_PASS="true"
ADD_USER_0_NO_PASSWORD="true"
ADD_USER_0_SSH_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExampleKeyHere ansible@control"

# Hostname & SSH hardening
NEW_HOSTNAME="prod-app-01"
SSHD_PORT="2222"

# Extra packages & aliases
INSTALL_ADDITIONAL_PACKAGES="htop,ncdu,jq"

# Disable optional phases
DISABLE_DOCKER="true"
DISABLE_GITLAB="true"
DISABLE_GITLAB_REGISTER="true"
DISABLE_WERF="true"
```

### Example 2: Docker + GitLab CI Runner Host (with `werf`)

```env
NOT_ASK="true"

ADD_USER_0_NAME="deploy"
ADD_USER_0_SUDO="true"
ADD_USER_0_SUDO_NO_PASS="true"
ADD_USER_0_NO_PASSWORD="true"
ADD_USER_0_SSH_KEY="/root/deploy.pub"

NEW_HOSTNAME="ci-runner-01"
SSHD_PORT="22"

# GitLab Runner installation & registration
GITLAB_RUNNER_URL="https://example.com"
GITLAB_RUNNER_TOKEN="aaaaaaaaa"
GITLAB_RUNNER_DESC="name or description of new runner"
GITLAB_RUNNER_EXECUTOR=docker

```

### Example 3: Preparing a Local VirtualBox VM

Run from the host machine to configure a VirtualBox VM (`ubuntu-node`) with bridged networking, MAC address, static IP via Netplan, and base user setup:

```env
export VIRTUALBOX_VM_NAME="ubuntu"
export VIRTUALBOX_SSH_KEY="${HOME}/.ssh/id_rsa.pub"
export VIRTUALBOX_ATTACH_ADDRESS="192.168.56.21"
```

Invoke with:
```bash
./sync.sh --config ./vbox-vm.env cmd virtualbox_init_vm
```

## Phases Reference

Phases execute sequentially in ascending index order (`01` -> `99`). Any phase with a `DISABLE_<NAME>` variable can be skipped by setting `DISABLE_<NAME>=true`.

### `01` — `upgrade_pkgs`
Updates package manager indexes and upgrades all installed OS packages.
* **Options**: No phase-specific options.
* **Disable**: `DISABLE_UPGRADE_PACKAGES=true`

### `02` — `base_pkgs`
Installs baseline utilities required by `vps-init` and Ansible: `python3`, `apt-transport-https`, `ca-certificates`, `curl`, `software-properties-common`, `lsb-release`, `gnupg2`, `mc`, `net-tools`, `screen`.
* **Options**: No phase-specific options.
* **Disable**: This is required phase.

### `03` — `remove_upgrade`
Disables and stops `unattended-upgrades.service` and `apt-daily-upgrade.timer`, and purges `unattended-upgrades` (prevents background `apt` lock contention during Ansible runs).
* **Options**: No phase-specific options.
* **Disable**: `DISABLE_REMOVE_UPGRADE=true`

### `04` — `add_users`
Creates or updates system users, sets/removes passwords, configures `sudo` / `NOPASSWD` rules in `/etc/sudoers`, and installs SSH public keys into `~/.ssh/authorized_keys`.
* **CLI Options** (repeatable per user; sub-options are delimited by `--`):
  `--add-user -- --name <user> [-- --sudo] [-- --sudo-no-pass] [-- --password '<pass>'] [-- --remove-password] [-- --ssh-pub-key <path_or_key>]`
  
  Sub args:
  * `--name`            - name of user. Required
  * `--sudo`            - if passed add user to sudo group and sudoers.
  * `--sudo-no-pass`    - if passed remove ask sudo password for user.
  * `--password`        - if passed use PASSWORD as password. If not passed 
    and not use `--remove-password` ask run passwd as not interactive
  * `--remove-password` - if passed remove password for user.
  * `--ssh-pub-key`     - path to ssh public key to add for user (should suffix `.pub`) for authorized keys file or key string
* **ENV Options** (indexed `0`, `1`, `2`, ... until `ADD_USER_${INDEX}_NAME` is unset):
  * `ADD_USER_${INDEX}_NAME` — username (required to register index).
  * `ADD_USER_${INDEX}_SUDO=true` — grant `sudo` privileges.
  * `ADD_USER_${INDEX}_SUDO_NO_PASS=true` — configure passwordless `sudo`.
  * `ADD_USER_${INDEX}_PASSWORD` — user password (if omitted and `NO_PASSWORD` is not `true`, prompts interactively via `passwd`).
  * `ADD_USER_${INDEX}_NO_PASSWORD=true` — delete password (`passwd -d`).
  * `ADD_USER_${INDEX}_SSH_KEY` — path to `.pub` file or raw SSH public key string.
* **Disable**: `DISABLE_ADD_USERS=true`

### `05` — `change_hostname`
Updates the system hostname via `hostnamectl set-hostname` and updates `/etc/hosts` (`127.0.1.1`).
* **Options**:
  * `--new-hostname NAME` (env `NEW_HOSTNAME`) — new hostname.
* **Disable**: `DISABLE_HOSTNAME=true`

### `06` — `sshd`
Hardens OpenSSH server configuration by writing drop-in configs into `/etc/ssh/sshd_config.d/`, validating with `sshd -t`, restarting `ssh`/`sshd`, and waiting `200s` for confirmation with automatic rollback if connection is lost.
* **Options**:
  * `--sshd-port PORT` (env `SSHD_PORT`) — SSH listening port (`1`–`65535`).
  * `--sshd-listen-address IPV4` (env `SSHD_LISTEN_ADDRESS`) — IPv4 bind address (`0.0.0.0` or specific interface IP).
* **Disable**: `DISABLE_SSHD=true`

### `07` — `docker`
Installs Docker Engine (`docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin`, `docker-compose-plugin`) from the official Docker apt repository.
* **Options**:
  * `--docker-install-additional-packages PKGS` (env `DOCKER_ADDITIONAL_PACKAGES`) — Comma-separated list packages string to
      install additional packages for docker (for example `luci-app-dockerman` for OpenWRT).
  * `--docker-registry-proxy TAG` (env `DOCKER_REGISTRY_PROXY`) — Pull `registry:TAG`, run the `registry-proxy` container from `local/registry-proxy:pinned` on `127.0.0.1:5000`, and keep `/srv/docker-proxy/image.tar` updated.
  * `--docker-registry-proxy-configure true` (env `DOCKER_REGISTRY_CONFIGURE`) — Add `http://127.0.0.1:5000` to `registry-mirrors` in `/etc/docker/daemon.json` and restart Docker. When unset or not `true`, remove the proxy mirror entry.
  * `--docker-registry-proxy-username USERNAME` (env `DOCKER_REGISTRY_USERNAME`) — Username for docker registry proxy authentication. Requires `--docker-registry-proxy-token` / `DOCKER_REGISTRY_TOKEN`.
  * `--docker-registry-proxy-token TOKEN` (env `DOCKER_REGISTRY_TOKEN`) — Token (password) for docker registry proxy authentication.
  * `--docker-api-proxy-version VERSION` (env `DOCKER_API_PROXY_VERSION`) — Install or upgrade docker-api-proxy from a GitHub release matching `VERSION` (for example `v0.4.0`). Skips download when the installed version matches.
  * `--docker-api-proxy-bundle-path PATH` (env `DOCKER_API_PROXY_BUNDLE_PATH`) — Install docker-api-proxy from a local `.tar.gz` bundle file.
* **Disable**: `DISABLE_DOCKER=true`

### `08` — `install_additional_pkgs`
Installs extra OS packages via the system package manager.
* **Options**:
  * `--install-additional-packages PKGS` (env `INSTALL_ADDITIONAL_PACKAGES`) — comma- or space-separated list of package names.
* **Disable**: `DISABLE_INSTALL_ADDITIONAL_PACKAGES=true`

### `09` — `nvidia`
Installs NVIDIA server GPU drivers (`nvidia-driver-570-server` by default) together with `build-essential`, `dkms`, and `linux-headers-$(uname -r)`. Optionally installs `nvidia-container-toolkit`, configures the Docker NVIDIA runtime with `no-cgroups=true` and CDI specs, and configures a persistent GPU power limit via a systemd service.
* **Options**:
  * `--nvidia-driver-package PACKAGE` (env `NVIDIA_DRIVER_PACKAGE`) — NVIDIA driver apt package to install (default: `nvidia-driver-570-server`).
  * `--nvidia-install-container-toolkit` (env `NVIDIA_INSTALL_CONTAINER_TOOLKIT=true`) — Install `nvidia-container-toolkit` and its apt repository.
  * `--nvidia-configure-container-runtime` (env `NVIDIA_CONFIGURE_CONTAINER_RUNTIME=true`) — Configure Docker runtime for NVIDIA, enable `no-cgroups=true`, and generate CDI specs at `/etc/cdi/nvidia.yaml`. When omitted, existing runtime config is untouched.
  * `--nvidia-power-limit WATTS` (env `NVIDIA_POWER_LIMIT`) — Configure a systemd service to enable persistence mode and cap GPU TDP (for example `280`).
* **Disable**: `DISABLE_NVIDIA=true`

### `10` — `atop`
Disable atop services.
* **Options**: No phase-specific options.
* **Disable**: `DISABLE_ATOP=true`

### `20` — `prepare_dirs`
Creates directories with `mkdir -p`, changes their owner to the specified user (`chown`) and sets `700` permissions on each destination directory.
* **CLI Options** (repeatable per user; sub-options are delimited by `--`):
  `--prepare-dirs -- --dirs <comma_separated_dirs> -- --user <user>`
  * `--dirs` — comma-separated list of absolute directory paths. Required.
  * `--user` — user to own the directories. Required.
* **ENV Options** (indexed `0`, `1`, `2`, ...):
  * `PREPARE_DIRS_${INDEX}_DIRS` — comma-separated list of absolute directory paths.
  * `PREPARE_DIRS_${INDEX}_USER` — user to own the directories.
* **Disable**: `DISABLE_PREPARE_DIRS=true`

### `80` — `gitlab`
Installs `gitlab-runner` via the official GitLab apt repository script and adds `gitlab-runner` to the `docker` group if Docker is installed.
* **Options**: No phase-specific options.
* **Disable**: `DISABLE_GITLAB=true`

### `81` — `gitlab_register`
Registers a GitLab Runner instance (`gitlab-runner register --non-interactive`). Skips automatically if `DISABLE_GITLAB=true`

* **Options**:
  * `--gitlab-runner-config PATH` (env `GITLAB_RUNNER_CONFIG`) - Path to configuration to register runner.

    Should be sh script with export next variables:
    * `GITLAB_RUNNER_URL`       - url to register gitlab runner.
    * `GITLAB_RUNNER_TOKEN`     - token to register runner
    * `GITLAB_RUNNER_DESC`      - name or description of new runner
    * `GITLAB_RUNNER_EXECUTOR`  - executor of runner. Default shell
    
    All parameters is required.
* **Disable**: `DISABLE_GITLAB_REGISTER_RUNNER=true`

### `82` — `werf`
Installs `trdl` and configures `werf` (`2` stable channel by default) for specified users (appending `trdl use werf` initialization to `~/.bashrc` and warming up the binary).
* **Options**: No phase-specific options.
* **Disable**: `DISABLE_WERF=true`

### `98` — `aliases`
Appends convenient shell aliases to `/etc/profile.d/099-additional-aliases.sh`.
* **Options**: No phase-specific options.
* **Disable**: `DISABLE_ALIASES=true`

### `99` — `remove_passed_config`
Deletes the configuration file passed via `--config` / `CONFIG_PATH` after initialization succeeds (to avoid leaving sensitive passwords/tokens on disk). Automatically appended when running a single phase unless `--skip-remove-config-on-phase` is passed.
* **Options**: No phase-specific options.
* **Disable**: `DISABLE_CLEANUP_PASSED_CONFIG=true`

---

## Commands Reference

Standalone subcommands invoked via `./sync.sh cmd <command_name> [options...]`.

### `gitlab_register_runner`
Standalone wrapper around the `gitlab_register` phase to register a GitLab Runner on an already initialized host.
* **Options**: Accepts the same flags and environment variables as phase `81` (`gitlab_register`).

### `virtualbox_init_vm`
Init virtualbox vm. This command SHOULD run on host!
Find hostonly adapter in vm and add if not found. Find Hostonly adapter for connect, if have multiple,
ask user for choice adapter. Also get last octet for assign address and get
interfaces mac's. Prepare virtual iso image with init scripts, mount it
and start vm. After start vm you need mount `sr0` interface and run
init.sh script that called cmd `virtualbox_init_vm_itself` command
with consumed params. Init script install `sshd`, prepare users (copy public keys for users
and remove sudo passwords for users) and call `netplan` with init interfaces. 
After all unmount `sr0`.
This command waiting for user init vm and run cleanup (stop vm, remove init optical from vm and start vm).
* **Options**:
  * `--virtualbox-vm-name NAME` (env `VIRTUALBOX_VM_NAME`) - name for init vm.
  * `--virtualbox-attach-address IP_ADDRESS` (env `VIRTUALBOX_ATTACH_ADDRESS`) - full ipv4 address to set to hostonly interface.
    Optional.

    If not passed get hostonly interface to connect and get last octet for fill full address.
    If passed find hostonly interface to connect and check that address in subnet (script means
    that adapter has `/24` network).
  * `--virtualbox-ssh-key PATH` (env `VIRTUALBOX_SSH_KEY`) - path to ssh public key to set for all logable users,
         expected of root. Optional. 

         If not pass, prepare empty file for init viso.
         virtualbox_init_vm_itself checks that file exists and not empty.
  * `--virtualbox-skip-prepare-init-iso` (env `VIRTUALBOX_SKIP_PREPARE_INIT_ISO`) - if passed optical drive with init not prepared and mount
         Optional. 
  * Also forwards all standard phase options (`--config`, `--not-ask`, user/hostname/sshd/docker options, etc.) into the VM.

### `upgrade_pkgs`
Upgrade all installed OS packages. After a successful upgrade, prints disk usage for `/`, cleans the package manager cache and autoremove, prints disk usage for `/` again, and autoremoves no longer required packages. Cache cleanup and autoremove failures are reported as warnings and do not fail the command. Then checks the running kernel version against the latest installed kernel version and asks to reboot when they differ. Also checks running and installed `sshd` versions and asks to restart `sshd` when they differ. Declining reboot or `sshd` restart does not fail the command; it fails only when the package upgrade fails.
* **Options**: No command-specific options. Global options such as `--not-ask` are supported.

### `virtualbox_init_vm_itself`
Init virtualbox vm itself.
This command SHOULD run in vm!
Internal guest-side command executed inside the VirtualBox VM by `virtualbox_init_vm`: 
matches the network interface by MAC address, writes `/etc/netplan/99-vps-init.yaml` with `netplan apply`, 
and runs the selected initialization phases inside the VM and instal sshd.
* **Options**:
  * `--virtualbox-nat-mac MAC_ADDRESS` (env `VIRTUALBOX_NAT_MAC`) - MAC address for nat interface.
         MAC address can simple 12 len string without `:` separator or 17 len string with separators.
  * `--virtualbox-static-mac MAC_ADDRESS` (env `VIRTUALBOX_STATIC_MAC`) - MAC address for static interface.
         MAC address can simple 12 len string without `:` separator or 17 len string with separators.
  * `--virtualbox-static-ip IP_ADDRESS` (env `VIRTUALBOX_STATIC_IP`) - IP address for set to static interface.
         Can be set with env 
  * `--virtualbox-ssh-key PATH` (env `VIRTUALBOX_SSH_KEY`) - if passed and file not empty copy this file
         to all `/home/$USER/.ssh/authorized_keys`
  * `--virtualbox-sudo-no-password` (env `VIRTUALBOX_SUDO_NO_PASSWORD`) - if passed remove sudo password for all users found in `/home` 
## Development

### Repository Structure

```text
vps-init/
├── .github/workflows/
│   └── check_pull_request.yml       # CI: .gitignore sync, sync.sh rebuild check, and tests
├── examples/
│   └── example.env                  # Full reference configuration template
├── lib-bash/                        # Git submodule (core framework, build.sh, Makefile targets)
├── makefile-common/                 # Git submodule (makefile-inc/common)
├── src/
│   ├── main.sh                      # Minimal idempotent entrypoint calling main "\$@"
│   └── include/
│       ├── 99_phase_base_sshd_*.sh  # Shared sshd config/systemd/rollback helpers
│       ├── cmd_01..04_*.sh          # Standalone subcommands
│       └── phase_01..99_*.sh        # Ordered initialization phases
├── Makefile                         # Project build, test, and submodule upgrade targets
└── sync.sh                          # Compiled standalone executable bundle
```

### Build, Test & Submodule Upgrades

- **Rebuild `sync.sh`** (must be committed whenever `src/` or `lib-bash` changes):
  ```bash
  make build
  ```

- **Run tests**:
  ```bash
  make tests/run
  # or a single test suite:
  make tests/run RUN_ONLY=<file>.test.sh
  ```

- **Upgrade submodules**:
  ```bash
  make repo/upgrade/lib-bash
  make build
  ```