#!/usr/bin/env bash
# Starts everything for local work: backend, sample data and admin portal.
# It is free and never touches the live project. Stop with Ctrl+C.
#   bash scripts/dev.sh           keep the data of the last time
#   bash scripts/dev.sh --fresh   start again with sample data
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

for port in 3000 4000 5001 8080 9099 9199; do
  if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then
    echo "Something already uses port $port. Stop the other Terminal windows with Ctrl+C first." >&2
    exit 1
  fi
done

npm --prefix apps/admin ci --no-fund --no-audit
(cd apps/admin && NEXT_PUBLIC_EMULATOR=1 exec node_modules/.bin/next dev --port 3000) &
PORTAL=$!
trap 'kill "$PORTAL" 2>/dev/null || true' EXIT

cat <<'TEXT'

The portal opens at http://localhost:3000 once "Ready" appears below.
  Email     super_admin@example.com
  Password  kaammitra-local

TEXT
bash scripts/test_backend.sh --serve "$@"
