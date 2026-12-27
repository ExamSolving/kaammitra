#!/usr/bin/env bash
# Looks for keys and passwords in the files that Git knows. Prints only where
# something is, never what.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

FILES="$(git ls-files | grep -E '(^|/)(key\.properties|\.env(\..*)?|\.secret\.local|service-account.*\.json)$|\.(jks|keystore|p12|pem)$' || true)"
# A private key, a Razorpay key, a Google client secret, a GitHub or Google token.
TEXTS="$(git grep -lIE -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' -e 'rzp_(live|test)_[A-Za-z0-9]{10,}' \
  -e 'GOCSPX-[A-Za-z0-9_-]{20,}' -e 'gh[pousr]_[A-Za-z0-9]{30,}' -e 'ya29\.[A-Za-z0-9_-]{20,}' \
  -- ':!scripts/check_secrets.sh' || true)"

if [[ -n "$FILES$TEXTS" ]]; then
  printf 'Secrets must not be in Git. Look at:\n%s\n%s\n' "$FILES" "$TEXTS" >&2
  echo "Remove them, and replace the key itself: it stays readable in the history." >&2
  exit 1
fi
echo "No secrets found in Git."
