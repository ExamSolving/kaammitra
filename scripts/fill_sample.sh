#!/usr/bin/env bash
# Adds invented workers with reviews to the local database, to see lists,
# search and speed as in a busy town. Start scripts/dev.sh first.
#   bash scripts/fill_sample.sh            300 workers
#   bash scripts/fill_sample.sh 1500       another number, up to 3000
#   bash scripts/fill_sample.sh --remove   take all of them away again
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
(exec 3<>/dev/tcp/127.0.0.1/8080) 2>/dev/null || {
  echo "The local backend is not running. Start it in another window: bash scripts/dev.sh" >&2
  exit 1
}
npm --prefix functions run build --silent
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 GCLOUD_PROJECT=kaammitra-c4b5f node functions/lib/dev/fill.js "$@"
