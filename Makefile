AI_AGENTS_IN_SUBMODULE = $(CURDIR)/lib-bash/makefile-agents

include $(CURDIR)/lib-bash/include.mk.full.inc

export HELP_LIBRARIES_FIRST = true
export HELP_LIBRARIES_OUT = $(CURDIR)/lib-bash

LIB_BASH_MAIN_FILE = sync.sh

##@ vps-init. Build & Tests

build: lib-bash/build/main ## Build sync.sh

tests/run: export LIB_FILE = $(LIB_BASH_MAIN_FILE)
tests/run: export INCLUDE_DIR = src/include
tests/run: lib-bash/build/main lib-bash/tests/run ## Run vps-init tests
	@##~ RUN_ONLY=FILENAME - Run only one test file. Optional.

tests/keep-files/run: export KEEP_TEST_SCRIPTS = true
tests/keep-files/run: tests/run ## Run vps-init tests with keeping temp test files

##@ vps-init. Upgrade submodules

repo/upgrade/lib-bash: lib-bash/upgrade/module ## Upgrade lib-bash submodule

repo/upgrade/skills: ai/sync ## Upgrade ai skills and dev container

.PHONY: build tests/run tests/keep-files/run repo/upgrade/common repo/upgrade/lib-bash
