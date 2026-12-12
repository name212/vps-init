#!/usr/bin/env bash

# start idempotent run
{

set -Eeuo pipefail

export INIT_MSG_HELP="Init ubuntu server."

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
