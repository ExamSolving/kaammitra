#!/usr/bin/env bash
# Checks the backend on this computer. It never touches the live project.
#   bash scripts/test_backend.sh          type check, unit and emulator tests
#   bash scripts/test_backend.sh --serve  start the emulators; data is kept
#   bash scripts/test_backend.sh --serve --fresh  start again with sample data
set -euo pipefail

FIREBASE_TOOLS="firebase-tools@15.40.0"
# Projects that start with "demo-" can never reach a real Firebase project.
PROJECT="demo-kaammitra"
# The app looks for data under its own project name, so the local copy uses the
# same name. Login, database, files and functions all stay on this computer.
SERVE_PROJECT="kaammitra-c4b5f"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
step() { printf '\n==> %s\n' "$1"; }
fail() { printf '\nError: %s\n' "$1" >&2; exit 1; }

command -v node >/dev/null || fail "Node.js 22 or newer is needed: https://nodejs.org"
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
(( NODE_MAJOR >= 22 )) || fail "Node.js $NODE_MAJOR is too old. Install version 24."

java_major() { "$1" -version 2>&1 | sed -n 's/.*version "\([0-9]*\).*/\1/p' | head -n 1; }
find_java() {
  local candidate major
  for candidate in \
    "$(command -v java || true)" \
    "${JAVA_HOME:-/none}/bin/java" \
    "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java" \
    "$HOME/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java"; do
    if [[ -x "$candidate" ]]; then
      major="$(java_major "$candidate")"
      if [[ -n "$major" ]] && (( major >= 21 )); then
        echo "$candidate"
        return
      fi
    fi
  done
}

step "Installing backend packages"
npm --prefix functions ci --no-fund --no-audit

step "Type check"
npm --prefix functions run typecheck
npm --prefix functions run build

# Empty Razorpay keys, unless scripts/razorpay_test_keys.sh saved real ones.
bash scripts/razorpay_test_keys.sh --prepare

step "Unit tests"
npm --prefix functions test

JAVA="$(find_java)"
[[ -n "$JAVA" ]] || fail "The unit tests passed, but the database emulator needs Java 21 or newer. Update Android Studio, or install a JDK from https://adoptium.net"
JAVA_HOME="$(cd "$(dirname "$JAVA")/.." && pwd)"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

if [[ "${1:-}" == "--serve" ]]; then
  # The local login has no authenticator app, so the local copy of the database
  # rules skips that one check. Both files are written again at every start.
  sed "s/return 'sign_in_second_factor' in .*/return true;/" firebase/firestore.rules > firebase/firestore.local.rules
  sed 's#firebase/firestore.rules#firebase/firestore.local.rules#' firebase.json > firebase.local.json
  # What you enter is saved here every two minutes and at Ctrl+C.
  DATA=".emulator_data"
  # Left behind when Ctrl+C is pressed twice while saving.
  rm -rf firebase-export-*
  if [[ "${2:-}" == "--fresh" ]]; then
    rm -rf "$DATA"
  fi
  IMPORT=()
  if [[ -f "$DATA/firebase-export-metadata.json" ]]; then
    IMPORT=(--import "$DATA")
  fi
  step "Starting the emulators. Open http://127.0.0.1:4000. Stop with Ctrl+C"
  npx --yes "$FIREBASE_TOOLS" emulators:exec --config firebase.local.json --ui --project "$SERVE_PROJECT" \
    --only auth,firestore,functions,storage \
    ${IMPORT[@]+"${IMPORT[@]}"} --export-on-exit "$DATA" \
    'trap "" INT TERM HUP; npm --prefix functions run seed && echo "Ready. Login codes appear here and at http://127.0.0.1:4000/auth" && bash scripts/keep_data.sh .emulator_data'
else
  step "Emulator tests"
  # Own ports, so the tests also run while scripts/dev.sh is open.
  node -e '
    const fs = require("node:fs");
    const config = JSON.parse(fs.readFileSync("firebase.json", "utf8"));
    config.emulators = {
      firestore: { port: 8180 },
      storage: { port: 9298 },
      ui: { enabled: false },
      singleProjectMode: true,
    };
    fs.writeFileSync("firebase.test.local.json", JSON.stringify(config, null, 2));
  '
  npx --yes "$FIREBASE_TOOLS" emulators:exec --config firebase.test.local.json --project "$PROJECT" \
    --only firestore,storage \
    'npm --prefix functions run test:emulator'
  step "Backend is ready"
fi
