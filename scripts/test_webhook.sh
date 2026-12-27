#!/usr/bin/env bash
# Tries the way "paid, but the browser was closed" on this computer.
#   1. Start scripts/dev.sh and pay on http://localhost:3001
#   2. Close the page as soon as Razorpay says "successful"
#   3. bash scripts/test_webhook.sh
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
for port in 5001 8080; do
  (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null || {
    echo "The local backend is not running. Start it in another window: bash scripts/dev.sh" >&2
    exit 1
  }
done
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 GCLOUD_PROJECT=kaammitra-c4b5f node functions/lib/dev/send_webhook.js
