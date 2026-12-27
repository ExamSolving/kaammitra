#!/usr/bin/env bash
# Checks the worker website on this computer.
#   bash scripts/test_website.sh          type check, tests and a trial build
#   bash scripts/test_website.sh --serve  open the website with the local backend
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../apps/website"
step() { printf '\n==> %s\n' "$1"; }

step "Installing website packages"
npm ci --no-fund --no-audit

if [[ "${1:-}" == "--serve" ]]; then
  step "Open http://localhost:3001. Run 'bash scripts/test_backend.sh --serve' in another window"
  npm run dev
else
  step "Type check"
  npm run typecheck
  step "Tests"
  npm test
  step "Build"
  NEXT_PUBLIC_EMULATOR='' npm run build
  step "Website is ready"
fi
