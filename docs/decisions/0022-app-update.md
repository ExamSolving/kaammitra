# 0022: Update dialog

- **Date:** 28 December 2026
- **Status:** accepted

## Decision

- `app_config/public` holds the newest version, the oldest allowed one and what changed. Staff edit them in the portal under Settings.
- Older than the newest: a dialog offers the update. "Later" is respected for one day. It appears only on the first page of a mode, so it never interrupts a form.
- Older than the oldest allowed: the same card fills the screen and cannot be closed. The router keeps every other page away.
- Portal and backend refuse an oldest version above the newest one, because then nobody could use the app.
- The button opens Google Play. Google's own update function inside the app is not used: it needs another package and cannot show our text about the changes.
