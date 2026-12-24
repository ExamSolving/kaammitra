# 0009: Search, ranking and contact

**Date:** 24 December 2026

| Choice | Reason |
|---|---|
| The trigger `syncWorkerListing` writes `searchKeys` a moment after each change; only listed workers have any | One simple search in the app, and nobody waits for the calculation |
| An extra key `any|area` for each place | The home page shows the best workers for a place with one search |
| A change of a place updates all listed workers (`syncAfterAreaChange`) | A new locality finds its workers at once |
| The ranking counts what is not known yet as average | New workers can be found. Response and completion get real numbers from M11 and M12 |
| "Active" means that the worker changed something in the last 7 days; it fades until day 60 | The only sign of activity until push messages (M10) |
| Pages of 20, sorted by ranking. Other orders load the rest first (at most 100) and sort on the phone | Correct order, one database index instead of four, and few reads in the normal case |
| No filter "verified": every listed worker is. "Best rated" and "4 stars" appear only when somebody has a review | A choice without effect confuses |
| `getWorkerContact` is the only way to a number. 15 different workers a day, 8 on the first day of an account; the same worker again is free | Nobody can collect numbers, and nobody is stopped from calling back |
| Each contact is recorded for one year in `worker_contacts`, without any number. Nobody can read it from an app | Measures use and abuse |
| The app opens the phone app or WhatsApp; the person still presses "call" or "send" | No permission for calls is needed |
| The public record says only *whether* a worker uses WhatsApp | The button appears only when it helps |
| Guests sign in at the first contact and return to the same worker | Browsing stays free of any hurdle |
| Saved workers are in `users/{uid}/favourites`, written by the app and limited by rules | No function call; also works offline |

**Left for later:** reviews on the worker's page (M13), reporting a worker (M14), sponsored places (M20), sharing a worker (M21).
