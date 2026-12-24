#!/usr/bin/env bash
# Checks, builds and publishes the admin portal. Follow
# docs/ADMIN_PORTAL_SETUP.md once before the first time.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if grep -Eq '(apiKey: |appId: |recaptchaSiteKey: string = )""' apps/admin/src/config/firebase.ts; then
  echo "Fill in apiKey, appId and recaptchaSiteKey in apps/admin/src/config/firebase.ts first." >&2
  exit 1
fi

bash scripts/test_admin.sh
npx --yes firebase-tools@15.40.0 deploy --only hosting:admin
