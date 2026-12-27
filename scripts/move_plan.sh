#!/usr/bin/env bash
# Local emulator only: makes the plan of a worker look older and runs the hourly
# job, so you can see reminders, grace and the end at once.
#   bash scripts/move_plan.sh 9000020001 23    23 days later
#   bash scripts/move_plan.sh 9000020001 0     only run the job
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
for port in 8080 9099; do
  (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null || {
    echo "The local backend is not running. Start it in another window: bash scripts/dev.sh" >&2
    exit 1
  }
done
npm --prefix functions run build --silent
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
GCLOUD_PROJECT=kaammitra-c4b5f \
  node functions/lib/dev/move_plan.js "$@"
