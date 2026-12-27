# Contracts

What the apps and Cloud Functions agree on. Dart and TypeScript cannot share classes, so both sides test against the files here.

- `error_codes.json`: every error code, with the Firebase status it is sent as.
- `staff_permissions.json`: the lowest staff role for each permission. The admin portal uses it to show or hide pages; the backend decides.
- `default_limits.json`: limits for each account until staff change them.
- `plan_rules.json`: kinds of plans, their highest limits, the limits of the pilot and of the free plan.
- `plan_rights.json`: examples of what a worker may use at a given moment. Backend and app work it out themselves and must agree.
- `worker_reasons.json`: why staff refuse a profile or stop an account. The app and the portal translate them.
- `enquiry_rules.json`: limits, times of day and reasons for enquiries.
- `booking_rules.json`: times, limits and reasons for accepted work.
- `review_rules.json`: times, lengths, labels and reasons for reviews.
- `report_rules.json`: what can be reported, why, and how staff close a report.
- `support_rules.json`: subjects and limits for questions to the team.
- `operation_rules.json`: reasons, results and limits for the daily work of staff.
- `samples/`: example requests and responses.

Every call sends `{"requestId": "...", "payload": {...}}`. A retry must reuse the same `requestId`, so that an action never happens twice.

When something changes here, update `functions/src/core/errors.ts` and `apps/mobile/lib/core/firebase/`. Tests fail on whichever side was forgotten.
