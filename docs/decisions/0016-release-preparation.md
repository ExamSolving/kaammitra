# 0016: Hardening and release

**Date:** 26 December 2026

| Choice | Reason |
|---|---|
| One test looks at every function by itself and compares it with a table of who may call it | A new function without protection cannot be forgotten |
| The complete ways are tested in memory, from the first login to the deletion of the account | They run in seconds at every change and use the real functions |
| One test runs the real app on a phone: area, SMS code, profile | It shows that the app, the login and the database fit together. More such tests would be slow and break often |
| Ratings are counted again every night for workers whose reviews changed in the last 3 days. A difference is repaired and reported as an error | Promised in decision 0013. Reading every review each night would cost more every month |
| App Check is enforced for functions and Firestore, not for Storage | Photos are shown by their address, without the proof of our app. They would all disappear |
| Crash reports come only from release builds | Mistakes during development are not news |
| Profile builds also use the local backend | The speed of lists can be checked for free on a real phone |
| The app is built without hiding its names | Crash reports are readable without uploading extra files. The app holds no secrets |
| The build script refuses a file with the test key, a used version number, or legal texts that still say "Draft" | Each of these mistakes costs days in the Play Console |
| The upload key lies outside the project | It can never get into Git by accident |

**Changed from the plan:** no Firebase Analytics and no Performance Monitoring in the first release. The portal's statistics answer the questions of the pilot, and without them there is less to declare to Google and to explain to people. The load test at five times the pilot traffic is left out: a town sends a few requests per minute at most, and `maxInstances` limits the bill.

**What only the live project can show** is in `docs/GO_LIVE_CHECKLIST.md`. The module is finished when that list is signed.
