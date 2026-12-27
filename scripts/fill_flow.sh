#!/usr/bin/env bash
# Adds people to sign in with and jobs in every state to the local database,
# to try the complete way through app and portal. Start scripts/dev.sh first.
# Your own accounts stay. Running it again starts the sample people afresh.
#   bash scripts/fill_flow.sh            3 customers, 9 workers and their jobs
#   bash scripts/fill_flow.sh --remove   take all of them away again
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
for port in 8080 9099 9199; do
  (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null || {
    echo "The local backend is not running. Start it in another window: bash scripts/dev.sh" >&2
    exit 1
  }
done
npm --prefix functions run build --silent
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
FIREBASE_STORAGE_EMULATOR_HOST=127.0.0.1:9199 \
GCLOUD_PROJECT=kaammitra-c4b5f \
  node functions/lib/dev/flow.js "$@"
