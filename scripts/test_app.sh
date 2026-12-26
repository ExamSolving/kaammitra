#!/usr/bin/env bash
# Tests the real app on the Android emulator or a phone, with the local
# backend. Start scripts/dev.sh first, in another window.
#   bash scripts/test_app.sh             the only connected device
#   bash scripts/test_app.sh <device>    one of several
# The app starts like new, so you are signed out on this device afterwards.
set -euo pipefail

exec bash "$(dirname "${BASH_SOURCE[0]}")/run_app.sh" --test "$@"
