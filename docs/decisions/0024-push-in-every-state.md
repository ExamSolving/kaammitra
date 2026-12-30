# 0024: Push messages in every state, and deleting them

- **Date:** 30 December 2026
- **Status:** accepted. It extends 0010. The open app and the texts changed in 0025.

| Choice | Reason |
|---|---|
| Background and closed app: Android shows the message, because each one contains its text | This is the most reliable way. Messages that the app must first turn into text are held back by many phones |
| Open app: a banner from the top with the usual sound, fed by Google's servers and by the list. The faster one wins, each message appears once | It also works without Google Play services or with a wrong clock |
| Three channels: jobs, updates, news | People can silence offers without missing a job request |
| The server tries three times, after 1 and 4 seconds, and only for phones that got nothing | Google is sometimes busy for a moment |
| The app registers its address again after a failure: when the internet is back and when the app is opened again | Without an address nothing arrives |
| Read and deleted messages also leave the phone's notification bar | Both lists say the same |
| The owner may delete messages. One: a swipe with "Undo". Several: select, then confirm | Rules allow nobody else. Jobs do not depend on these records |

**What no app can change:** after "Force stop" in the phone's settings Android delivers nothing until the app is opened again. Some phones (Xiaomi, Oppo, Vivo, Realme) also stop apps to save battery; there the person must allow autostart for KaamMitra.
