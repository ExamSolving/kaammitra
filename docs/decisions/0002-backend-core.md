# 0002: Backend core

**Date:** 23 December 2026

| Choice | Reason |
|---|---|
| Every callable goes through `secureCallable` | Nobody can forget a safety check |
| Order: login, app check, input, account or role, repeated request, limit, work | Strangers are refused before any database read |
| Checks, change, audit entry and request key are saved in one transaction | Either everything is saved or nothing |
| Staff calls without an audit entry fail | A missing record is found during development |
| Strict defaults when settings are missing | A deleted settings document cannot open the backend |
| Contracts are JSON files tested by Dart and TypeScript | Simple, and works for both languages |
| Java 21 and `firebase-tools` 15 pinned | Works with the Java inside Android Studio. Newer emulator versions need Java 25 |

**Known limits**
- Refused attempts do not count towards a limit. Coupon guessing (M21) needs its own counter.
- Calls to other services, such as Razorpay, must not happen inside a handler because Firestore may run it again. M18 adds a separate pattern.
