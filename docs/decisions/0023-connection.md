# 0023: Noticing a lost connection

- **Date:** 28 December 2026
- **Status:** accepted

## Decision

- Android tells the app about every change of the network (`ConnectionStream.kt`). Only a network that Android itself has checked counts as internet, so Wi-Fi without internet is "offline". No extra package is needed.
- "Offline" is shown after two seconds, because changing from Wi-Fi to mobile data takes a moment. "Back online" is shown at once and disappears after three seconds.
- A bar at the top of every page shows it. It does not block the app: saved pages stay usable, and Android's check can be wrong in a few private networks.
- Pages that could not load (`LoadErrorView`) try again by themselves when the connection is back.
