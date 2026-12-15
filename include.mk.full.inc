_INC_MK_VPS_INIT_ROOT_DIR_SLASH := $(dir $(realpath $(lastword $(MAKEFILE_LIST))))
_INC_MK_VPS_INIT_ROOT_DIR := $(_INC_MK_VPS_INIT_ROOT_DIR_SLASH:/=)

include $(_INC_MK_VPS_INIT_ROOT_DIR)/lib-bash/include.mk.full.inc
