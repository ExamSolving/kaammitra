#!/usr/bin/env bash
# Runs inside the local backend (see test_backend.sh --serve). It keeps the
# backend open and saves the data every two minutes, so a closed window or a
# computer without power costs little.
#   bash scripts/keep_data.sh <folder>
set -uo pipefail

FOLDER="$PWD/$1"
HUB="http://${FIREBASE_EMULATOR_HUB:?This runs only inside the local backend}"
EVERY="${SAVE_EVERY_SECONDS:-120}"

# Ctrl+C is for the backend, which saves once more and then closes. If this
# script ended first, the backend would stop half a second later, saved or not.
trap '' INT TERM HUP

last=$SECONDS
while curl -fs --max-time 10 "$HUB/emulators" >/dev/null 2>&1; do
  if (( SECONDS - last >= EVERY )); then
    curl -fs -X POST -H 'Content-Type: application/json' \
      -d "{\"path\":\"$FOLDER\",\"initiatedBy\":\"autosave\"}" "$HUB/_admin/export" >/dev/null ||
      echo "The local data could not be saved." >&2
    last=$SECONDS
  fi
  sleep 2
done
