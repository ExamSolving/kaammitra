#!/usr/bin/env bash
# Checks everything and builds the file for Google Play.
#   bash scripts/build_release.sh          build the version in pubspec.yaml
#   bash scripts/build_release.sh 0.2.0    first raise the version to 0.2.0
#   Add --draft to build although the legal texts are not final. Only for the
#   internal test track.
#   Add --test-login for closed testing with two shared accounts: the login page
#   then offers only the numbers in apps/mobile/test_login.json. Never use such
#   a version for everybody.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
APP="apps/mobile"
step() { printf '\n==> %s\n' "$1"; }
fail() { printf '\nError: %s\n' "$1" >&2; exit 1; }

NEW=""
IS_DRAFT=""
TEST_LOGIN=""
for argument in "$@"; do
  case "$argument" in
    --draft) IS_DRAFT=1 ;;
    --test-login) TEST_LOGIN="test_login.json" ;;
    [0-9]*.[0-9]*.[0-9]*) NEW="$argument" ;;
    *) fail "Unknown: $argument" ;;
  esac
done

step "Checking the settings"
SETTINGS="$APP/android/key.properties"
[[ -f "$SETTINGS" ]] || fail "The upload key is missing. Run once: bash scripts/create_upload_key.sh"
KEY="$(sed -n 's/^storeFile=//p' "$SETTINGS")"
[[ -f "$KEY" ]] || fail "The upload key was not found at $KEY."
if grep -q '"en": "Draft"' "$APP/assets/legal/notices_v1.json"; then
  [[ -n "$IS_DRAFT" ]] || fail "The privacy notice and terms still say \"Draft\". Put in the texts of your lawyer first, or add --draft for the internal test."
  echo "Warning: the legal texts are a draft. Do not give this version to the public."
fi
bash scripts/check_secrets.sh
if [[ -n "$TEST_LOGIN" ]]; then
  [[ -f "$APP/$TEST_LOGIN" ]] || fail "$APP/$TEST_LOGIN is missing. It needs TEST_CUSTOMER, TEST_WORKER and TEST_CODE."
  node -e '
    const login = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
    const isPhone = (text) => /^[6-9][0-9]{9}$/.test(text);
    const { TEST_CUSTOMER: customer, TEST_WORKER: worker, TEST_CODE: code } = login;
    if (!isPhone(customer) || !isPhone(worker) || customer === worker || !/^[0-9]{6}$/.test(code)) process.exit(1);
  ' "$APP/$TEST_LOGIN" || fail "$APP/$TEST_LOGIN needs two different 10-digit numbers and a 6-digit code."
  echo "Warning: only the two shared test accounts can sign in. For closed testing only."
fi

VERSION="$(sed -n 's/^version: //p' "$APP/pubspec.yaml")"
NAME="${VERSION%%+*}"
CODE="${VERSION##*+}"
if [[ -n "$NEW" ]]; then
  [[ "$NEW" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]] || fail "Write the version like 0.2.0."
  [[ "$NEW" != "$NAME" ]] || fail "The version is $NAME already."
  HIGHER="$(printf '%s\n%s\n' "$NAME" "$NEW" | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)"
  [[ "$HIGHER" == "$NEW" ]] || fail "$NEW is lower than $NAME."
  NAME="$NEW"
  CODE=$((CODE + 1))
  # The app shows its version itself; a test checks that both are equal.
  perl -pi -e "s/^version: .*/version: $NAME+$CODE/" "$APP/pubspec.yaml"
  perl -pi -e "s/^const String appVersion = .*/const String appVersion = '$NAME';/" "$APP/lib/core/config/app_config.dart"
  echo "The version is now $NAME, number $CODE."
fi
if git rev-parse -q --verify "refs/tags/app-$CODE" >/dev/null; then
  fail "Number $CODE was released before. Google Play needs a higher one: bash scripts/build_release.sh <new version>"
fi

step "Checking the backend and the app"
bash scripts/test_backend.sh
bash scripts/setup_mobile.sh

step "Building $NAME ($CODE)"
if command -v flutter >/dev/null; then FLUTTER=(flutter); else FLUTTER=(fvm flutter); fi
(cd "$APP" && "${FLUTTER[@]}" build appbundle --release ${TEST_LOGIN:+"--dart-define-from-file=$TEST_LOGIN"})
BUNDLE="$APP/build/app/outputs/bundle/release/app-release.aab"
[[ -f "$BUNDLE" ]] || fail "The build left no file at $BUNDLE."

# Without this look, a wrong key would only be noticed in the Play Console.
KEYTOOL="$(command -v keytool || true)"
STUDIO="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
if [[ -x "$STUDIO" ]]; then KEYTOOL="$STUDIO"; fi
SIGNER="$("$KEYTOOL" -printcert -jarfile "$BUNDLE" | sed -n 's/^Owner: //p' | head -n 1)"
[[ "$SIGNER" == *KaamMitra* ]] || fail "The file is not signed with the KaamMitra key, but by: $SIGNER"

step "Ready"
if [[ -n "$TEST_LOGIN" ]]; then
  echo "CLOSED TESTING ONLY. In the Play Console, never promote this version to production."
fi
cat <<TEXT
File:   $BUNDLE ($(du -h "$BUNDLE" | cut -f1))
Next:   Upload it in the Play Console. The checklist is docs/GO_LIVE_CHECKLIST.md
Later:  When Google Play offers it, announce it: portal > Settings > App update.
Then:   git commit -am "Release $NAME"; git tag app-$CODE; git push --tags
TEXT
