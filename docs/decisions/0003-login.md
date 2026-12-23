# 0003: Login and consent

**Date:** 23 December 2026

| Choice | Reason |
|---|---|
| Guests can browse; login is asked for only when needed | Each SMS costs money and login stops new people |
| Name, age and consent are saved together by `bootstrapUser` | No account can exist without consent |
| Names may contain letters only | Nobody can publish a phone number or link as a name |
| A missing profile counts only when the server confirms it | Offline, an existing person must not be asked to register again |
| `acceptedVersions` is copied to the user document | The app checks consent without extra reads |
| Legal texts ship inside the app | Readable without internet. **They are drafts and need a lawyer** |
| People can change only language and mode directly | Everything else goes through Cloud Functions |

**Left for later:** saving devices for push messages (M10), changing the name (M06), and a support number on the "account on hold" screen (M14).
