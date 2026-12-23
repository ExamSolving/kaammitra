# Contracts

What the apps and Cloud Functions agree on. Dart and TypeScript cannot share classes, so both sides test against the files here.

- `error_codes.json`: every error code, with the Firebase status it is sent as.
- `samples/`: example requests and responses.

Every call sends `{"requestId": "...", "payload": {...}}`. A retry must reuse the same `requestId`, so that an action never happens twice.

When something changes here, update `functions/src/core/errors.ts` and `apps/mobile/lib/core/firebase/`. Tests fail on whichever side was forgotten.
