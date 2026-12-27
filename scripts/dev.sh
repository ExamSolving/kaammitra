#!/usr/bin/env bash
# Starts everything for local work: backend, sample data, portal and website.
# It is free and never touches the live project. Stop with Ctrl+C.
#   bash scripts/dev.sh           keep the data of the last time
#   bash scripts/dev.sh --fresh   start again with sample data
#   bash scripts/dev.sh --stop    stop one that is still running somewhere
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

PORTS=(3000 3001 4000 5001 8080 9099 9199)
ROOT="$(pwd -P)"

# Programs that use our ports. With "ours": only those started from this folder.
listeners() {
  local port pid folder
  for port in "${PORTS[@]}"; do
    for pid in $(lsof -nP -t -iTCP:"$port" -sTCP:LISTEN 2>/dev/null || true); do
      folder="$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -n 1)"
      case "$folder/" in
        "$ROOT"/*) echo "$pid" ;;
        *) [[ "$1" == "ours" ]] || echo "$pid" ;;
      esac
    done
  done | sort -u
}

if [[ "${1:-}" == "--stop" ]]; then
  # INT is the same as Ctrl+C, so the data is saved. The rest is forced.
  for signal in INT TERM KILL; do
    PIDS="$(listeners ours)"
    [[ -n "$PIDS" ]] || break
    echo "Stopping the local backend and portal ..."
    # shellcheck disable=SC2086
    kill -s "$signal" $PIDS 2>/dev/null || true
    for _ in $(seq 20); do
      [[ -n "$(listeners ours)" ]] || break
      sleep 1
    done
  done
  OTHERS="$(listeners all)"
  if [[ -n "$OTHERS" ]]; then
    echo "These programs do not belong to KaamMitra, so they were not stopped:" >&2
    for pid in $OTHERS; do ps -o pid=,command= -p "$pid" | cut -c 1-150 >&2; done
    exit 1
  fi
  echo "Stopped. All ports are free."
  exit 0
fi

for port in "${PORTS[@]}"; do
  if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then
    echo "Something already uses port $port, probably an earlier start. Run this first:" >&2
    echo "  bash scripts/dev.sh --stop" >&2
    exit 1
  fi
done

npm --prefix apps/admin ci --no-fund --no-audit
(cd apps/admin && NEXT_PUBLIC_EMULATOR=1 exec node_modules/.bin/next dev --port 3000) &
PORTAL=$!
trap 'kill "$PORTAL" 2>/dev/null || true' EXIT
npm --prefix apps/website ci --no-fund --no-audit
(cd apps/website && NEXT_PUBLIC_EMULATOR=1 exec node_modules/.bin/next dev --port 3001) &
WEBSITE=$!
trap 'kill "$PORTAL" "$WEBSITE" 2>/dev/null || true' EXIT

cat <<'TEXT'

The portal opens at http://localhost:3000 once "Ready" appears below.
  Email     super_admin@example.com
  Password  kaammitra-local

The website where workers pay opens at http://localhost:3001
  Test payments need your Razorpay test keys: bash scripts/razorpay_test_keys.sh

TEXT
bash scripts/test_backend.sh --serve "$@"
