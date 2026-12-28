#!/usr/bin/env bash
# Runs the app with the local backend, on the Android emulator or on a real
# phone connected by USB. Start scripts/dev.sh first, in another window.
#   bash scripts/run_app.sh --live      with the LIVE Firebase project instead;
#                                       scripts/dev.sh is not needed then
#   bash scripts/run_app.sh             the only connected device
#   bash scripts/run_app.sh <device>    one of several, as shown in the list
#   bash scripts/run_app.sh --speed     without the development helpers, so it is
#                                       as fast as in the store; for speed tests
#   bash scripts/run_app.sh --connect   only connect every device; the Run button
#                                       in VS Code does this before it starts
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../apps/mobile"
fail() { printf '\nError: %s\n' "$1" >&2; exit 1; }

LIVE=""
if [[ "${1:-}" == "--live" ]]; then
  LIVE=1
  shift
fi

# Login, database, functions and files.
PORTS=(9099 8080 5001 9199)
for port in "${PORTS[@]}"; do
  [[ -z "$LIVE" ]] || break
  (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null ||
    fail "The local backend is not running (port $port). Start it in another Terminal window: bash scripts/dev.sh
Wait there for the line that begins with \"Ready\"."
done

ADB="$(command -v adb || true)"
for sdk in "${ANDROID_HOME:-/none}" "${ANDROID_SDK_ROOT:-/none}" "$HOME/Library/Android/sdk" "$HOME/Android/Sdk"; do
  [[ -z "$ADB" && -x "$sdk/platform-tools/adb" ]] && ADB="$sdk/platform-tools/adb"
done
[[ -n "$ADB" ]] || fail "adb was not found. Install Android SDK Platform-Tools in Android Studio, under SDK Manager > SDK Tools."

# The device reaches these ports of the computer as its own. Nothing is opened
# to the Wi-Fi network.
connect() {
  for port in "${PORTS[@]}"; do
    "$ADB" -s "$1" reverse "tcp:$port" "tcp:$port" >/dev/null
  done
  echo "Connected $1 to the local backend."
}

if [[ "${1:-}" == "--connect" ]]; then
  for id in $("$ADB" devices | awk '$2 == "device" { print $1 }'); do connect "$id"; done
  exit 0
fi

MODE=""
if [[ "${1:-}" == "--speed" || "${1:-}" == "--test" ]]; then
  MODE="$1"
  shift
fi

DEVICE="${1:-}"
if [[ -z "$DEVICE" ]]; then
  LIST="$("$ADB" devices | awk '$2 == "device" { print $1 }')"
  COUNT="$(printf '%s' "$LIST" | grep -c . || true)"
  if (( COUNT == 0 )); then
    "$ADB" devices
    fail "No device is ready. Start the Android emulator, or connect a phone by USB with USB debugging on and tap Allow on the phone."
  fi
  if (( COUNT > 1 )); then
    printf '\nSeveral devices are connected. Choose one:\n' >&2
    for id in $LIST; do echo "  bash scripts/run_app.sh $id" >&2; done
    exit 1
  fi
  DEVICE="$LIST"
fi

[[ -n "$LIVE" ]] || connect "$DEVICE"

if command -v flutter >/dev/null; then FLUTTER=(flutter); else FLUTTER=(fvm flutter); fi
if [[ -n "$LIVE" ]]; then
  echo "LIVE: this uses the real Firebase project. What you change there is real."
  ARGS=(-d "$DEVICE")
  if [[ -f test_login.json ]]; then
    echo "Login: only the two test accounts of apps/mobile/test_login.json."
    ARGS+=(--dart-define-from-file=test_login.json)
  fi
  exec "${FLUTTER[@]}" run "${ARGS[@]}"
fi
LOCAL=(-d "$DEVICE" --dart-define=EMULATOR_HOST=127.0.0.1)
case "$MODE" in
  --test)
    # Settings and logins of an earlier start would change the way.
    "$ADB" -s "$DEVICE" shell pm clear com.appvora.kaammitra >/dev/null 2>&1 || true
    "${FLUTTER[@]}" pub get
    "${FLUTTER[@]}" gen-l10n
    exec "${FLUTTER[@]}" test integration_test "${LOCAL[@]}"
    ;;
  --speed)
    echo "Real phones only; the Android emulator cannot show the real speed."
    exec "${FLUTTER[@]}" run --profile "${LOCAL[@]}"
    ;;
  *) exec "${FLUTTER[@]}" run "${LOCAL[@]}" ;;
esac
