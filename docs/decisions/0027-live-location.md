# 0027: The customer's live location for the worker

- **Date:** 30 December 2026
- **Status:** accepted

| Choice | Reason |
|---|---|
| The customer switches it on for one job, after the worker accepted | It is private. Nobody is followed without wanting it |
| Only the worker of this job sees it, for at most two hours, and not after the work is done | The app hides it at once, the database rules after two hours, and Firestore deletes it soon after |
| Only while the app is open | Following in the background needs another permission, a permanent notification and an approval by Google Play |
| The phone writes `bookings/{id}/live/customer` directly; the rules check it | No Cloud Function runs. A write at most every 15 seconds and only after 25 metres. A customer at home writes once |
| Without a live location the worker sees the position saved with the address | Many customers save it once |
| Google Maps shows the map; "Start navigation" opens the map app of the phone | The SDK for Android has no charge per map. Routes inside our app would cost money |
| Without a key in `apps/mobile/android/maps.properties` the app has no map, and everything else works | The key belongs to the owner's Google Cloud project |

The key must be limited to the Android app `com.appvora.kaammitra`, its SHA-1 fingerprints and the "Maps SDK for Android". It is part of every app file, so the limit protects it, not secrecy.
