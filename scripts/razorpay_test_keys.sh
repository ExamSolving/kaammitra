#!/usr/bin/env bash
# Saves your Razorpay TEST keys on this computer, for payments with play money.
# Nothing is shown while you paste the secret. The file never goes into Git.
#   bash scripts/razorpay_test_keys.sh            enter or replace the keys
#   bash scripts/razorpay_test_keys.sh --remove   delete them from this computer
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
FILE="functions/.secret.local"
fail() { printf '\nError: %s\n' "$1" >&2; exit 1; }

write() {
  local old
  old="$(umask)"
  umask 077
  printf 'RAZORPAY_KEY_ID=%s\nRAZORPAY_KEY_SECRET=%s\nRAZORPAY_WEBHOOK_SECRET=%s\n' "$1" "$2" "$3" > "$FILE"
  umask "$old"
  chmod 600 "$FILE"
}

case "${1:-}" in
  --remove)
    write not_set not_set not_set
    echo "The keys are deleted from this computer. Restart scripts/dev.sh."
    exit 0
    ;;
  --prepare)
    # Called by scripts/test_backend.sh. Without this file the local backend
    # would look for the keys on the internet.
    [[ -f "$FILE" ]] || write not_set not_set not_set
    exit 0
    ;;
esac

git check-ignore -q "$FILE" || fail "$FILE is not ignored by Git, so nothing was saved."

cat <<'TEXT'

Razorpay dashboard: switch to "Test Mode", then
Account & Settings > API Keys. You need the Key ID and the Key Secret.
Do not send the secret to anybody, also not in a chat.

TEXT
read -r -p "Key ID (starts with rzp_test_): " KEY_ID
KEY_ID="${KEY_ID//[[:space:]]/}"
[[ "$KEY_ID" != rzp_live_* ]] || fail "This is a LIVE key: it would take real money. Switch the dashboard to Test Mode."
[[ "$KEY_ID" =~ ^rzp_test_[A-Za-z0-9]{6,}$ ]] || fail "This is not a Razorpay test key ID."
read -r -s -p "Key Secret (stays invisible): " KEY_SECRET
echo
KEY_SECRET="${KEY_SECRET//[[:space:]]/}"
[[ "$KEY_SECRET" =~ ^[A-Za-z0-9]{10,}$ ]] || fail "This does not look like a key secret. Copy it again."

echo "Asking Razorpay whether the keys work ..."
# The keys go through a pipe, so no list of running programs shows them.
STATUS="$(printf 'user = "%s:%s"\n' "$KEY_ID" "$KEY_SECRET" |
  curl --silent --show-error --max-time 20 --config - --output /dev/null --write-out '%{http_code}' \
    'https://api.razorpay.com/v1/orders?count=1')" || STATUS="000"
case "$STATUS" in
  200) echo "The keys work." ;;
  401) fail "Razorpay refused the keys, so nothing was saved. Copy both again, or create new test keys." ;;
  000) echo "Razorpay could not be reached. The keys are saved, but not checked. An office network may block it." ;;
  *) echo "Razorpay answered $STATUS. The keys are saved, but not checked." ;;
esac

write "$KEY_ID" "$KEY_SECRET" "$(openssl rand -hex 24)"
unset KEY_SECRET
cat <<'TEXT'

Saved in functions/.secret.local, only for this computer.
Next: restart the local backend.
  bash scripts/dev.sh --stop
  bash scripts/dev.sh
TEXT
