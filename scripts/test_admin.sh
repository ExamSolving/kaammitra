#!/usr/bin/env bash
# Checks the admin portal on this computer.
#   bash scripts/test_admin.sh          type check, tests and a trial build
#   bash scripts/test_admin.sh --serve  open the portal with the local backend
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../apps/admin"
step() { printf '\n==> %s\n' "$1"; }

step "Installing portal packages"
npm ci --no-fund --no-audit

if [[ "${1:-}" == "--serve" ]]; then
  step "Open http://localhost:3000. Run 'bash scripts/test_backend.sh --serve' in another window"
  npm run dev
else
  step "Type check"
  npm run typecheck
  step "Tests"
  npm test
  step "Build"
  NEXT_PUBLIC_EMULATOR='' npm run build
  step "Admin portal is ready"
fi
