# 0005: Admin portal and staff access

**Date:** 23 December 2026

| Choice | Reason |
|---|---|
| Static Next.js site on its own Firebase Hosting address | No server to run or pay for; separate from the public website |
| The browser only reads; every change is a Cloud Function | One place decides, and every change is in the audit log |
| `admin_users` alone holds roles, no login claims | A changed role or disabled account counts at once. Cost: one or two extra reads for each staff request |
| Authenticator app as second factor, required by rules and functions | Costs nothing per login and does not depend on SMS |
| An invitation becomes active only at the first login with a second factor | A stolen password alone opens nothing |
| Nobody can change their own access | Also guarantees that one active Super Admin always remains |
| Login ends with the tab, after 30 minutes without activity, and after 12 hours | Shared computers. A new tab asks for a login again |
| Turning items off instead of deleting | Old jobs keep pointing to them |
| Few packages: Next.js, React, Firebase, TanStack Query, Tailwind CSS, qrcode | A harmful package would run with a staff member's access |
| Legal versions cannot be changed in the portal | The texts are inside the app, so a new version needs an app update |

**Local test mode:** the emulator has no authenticator app. `scripts/test_backend.sh --serve` uses a temporary copy of the rules without that one check. The real rules stay strict.

**Known limits**
- Anyone can create a login with an email address, because Firebase cannot switch this off for email alone. Such a login has no staff record and can read or change nothing.
- `hosting` publishes only the admin portal. The public website gets its own target in M18.
