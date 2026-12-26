#!/usr/bin/env bash
# Prepares and checks the Android app. Safe to run again.
#   ./scripts/setup_mobile.sh           install packages, analyse, test
#   ./scripts/setup_mobile.sh --build   also build a debug APK
set -euo pipefail

MIN_MINOR=44

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/apps/mobile"
step() { printf '\n==> %s\n' "$1"; }
fail() { printf '\nError: %s\n' "$1" >&2; exit 1; }

cd "$APP"

if command -v flutter >/dev/null; then
  FLUTTER=(flutter)
  DART=(dart)
elif command -v fvm >/dev/null; then
  step "Using the Flutter version in .fvmrc (through fvm)"
  fvm install
  FLUTTER=(fvm flutter)
  DART=(fvm dart)
else
  fail "Flutter was not found. Install Flutter 3.$MIN_MINOR or newer, or fvm."
fi

VERSION="$("${FLUTTER[@]}" --version 2>/dev/null | sed -n 's/^Flutter \([0-9][0-9.]*\).*/\1/p' | head -n 1)"
[[ -n "$VERSION" ]] || fail "The Flutter version could not be read."
MAJOR="${VERSION%%.*}"
REST="${VERSION#*.}"
MINOR="${REST%%.*}"
if (( MAJOR < 3 || (MAJOR == 3 && MINOR < MIN_MINOR) )); then
  fail "Flutter $VERSION is too old. Run 'flutter upgrade' to get 3.$MIN_MINOR or newer, or install fvm."
fi
echo "Flutter $VERSION"

step "Installing packages and creating translations"
"${FLUTTER[@]}" pub get
"${FLUTTER[@]}" gen-l10n

step "Formatting and analysing"
"${DART[@]}" format lib test integration_test
"${FLUTTER[@]}" analyze

step "Testing"
"${FLUTTER[@]}" test

if [[ "${1:-}" == "--build" ]]; then
  step "Building the APK"
  "${FLUTTER[@]}" build apk --debug
fi

step "Ready"
echo "Connect a phone or start an emulator, then run from apps/mobile:"
echo "  ${FLUTTER[*]} run"
