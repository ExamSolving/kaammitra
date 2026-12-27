# KaamMitra: System Architecture

**Document 3 of 10**

---

## 1. Principles

1. **The backend decides anything that affects trust or money.** The app requests; Cloud Functions validate and write.
2. **One managed platform.** Firebase covers login, data, files, functions, messaging and hosting. No servers to maintain.
3. **Private data lives in separate documents.** Firestore rules allow or refuse a whole document, not single fields.
4. **Every reader has a cost.** Lists are paged, catalogues are cached, and live listeners are used only for active jobs.
5. **Configuration over releases.** Limits, plans, categories and localities change without a new app version.

## 2. Overview

```mermaid
flowchart LR
  subgraph Clients
    M[Android app<br/>Flutter: customer + worker]
    A[Admin portal<br/>Next.js]
    P[Website · Next.js<br/>plans, pay links, legal pages]
  end
  subgraph Firebase [Firebase · Mumbai]
    AU[Authentication]
    AC[App Check]
    FS[(Firestore)]
    ST[(Storage)]
    CF[Cloud Functions]
    MSG[Cloud Messaging]
  end
  RZ[Razorpay]
  GM[Google Maps]
  M --> AU
  M --> FS
  M --> ST
  M --> CF
  M --> GM
  A --> AU
  A --> FS
  A --> CF
  P --> CF
  P -- checkout --> RZ
  CF --> FS
  CF --> MSG
  MSG --> M
  CF -- orders, refunds --> RZ
  RZ -- signed webhook --> CF
  AC -. checks callers .-> CF
  AC -. checks callers .-> FS
```

## 3. Components

| Component | Choice | Notes |
|---|---|---|
| Mobile | Flutter, Riverpod, GoRouter | Android first. Versions are pinned at the start of M00 |
| Admin | Next.js and TypeScript, static build on Firebase Hosting | See 3.1 |
| Website | Next.js and TypeScript, static build on Firebase Hosting, separate from admin | Plans, checkout, public legal pages, deletion request |
| Functions | TypeScript, 2nd generation, `asia-south1` | No minimum instances at launch, so occasional cold starts |
| Database | Firestore Standard edition, Native mode, Mumbai | Default database only; named databases have no free quota |
| Files | Cloud Storage, Mumbai | Compressed images only |
| Push | Cloud Messaging | Best effort, never the only record of an event |
| Monitoring | Crashlytics, Analytics, Cloud Logging | Personal data kept out of logs and events |

### 3.1 Admin portal: Next.js

**Decision (owner, 23 December 2026):** the admin portal uses Next.js instead of Flutter Web.

| Effect | Detail |
|---|---|
| Gain | Better tables, search, copy and paste, and faster loading |
| Gain | Same language as Cloud Functions, so request types and validation are shared |
| Cost | Screens and models are not shared with the Flutter app |
| Cost | Two skill sets to maintain: Dart for mobile, TypeScript for web and backend |

**Next.js is the portal, not the backend.** Cloud Functions remain the only place that approves workers, changes roles, refunds money or writes audit entries. The mobile app, scheduled jobs, database triggers and Razorpay webhooks all need them. Putting some of these rules in Next.js as well would create two backends that can disagree. The portal therefore has no API routes, server actions or Firebase Admin SDK.

### 3.2 Hosting the web apps

| Option | Assessment |
|---|---|
| **Static build on Firebase Hosting (recommended)** | No web server to run, secure or pay for. Suits a portal behind a login. Data goes directly between the browser and Mumbai |
| Firebase App Hosting | Runs Next.js on a server. Google's [announced regions](https://firebase.blog/posts/2025/04/apphosting-general-availability) are Iowa, Taiwan and the Netherlands. Mumbai was not listed, so staff data would pass through another country. Check the current list before choosing it |
| Vercel or similar | Good Next.js support, but another supplier, bill and place that handles personal data |

A static build has limits: no server rendering for each request, no middleware and no server actions. Record pages use an address such as `/workers/view?id=...`, because worker IDs are not known at build time. **Hiding a page in the browser is not security.** Anyone can download the portal's code, so rules and functions must refuse every request that is not permitted.

If a server is needed later, for example for public worker pages that search engines can index, that part of the website can move without changing the backend. This should be decided in M21.

## 4. Where writes happen

| Data | Written by | Reason |
|---|---|---|
| Own name, language, addresses, favourites, device token, read marks | App directly, limited by rules | Low risk, faster, no function cost |
| Worker profile and availability | Function | Affects search, ranking and plan limits |
| Enquiries and bookings | Function | Rate limits, duplicate checks, valid transitions |
| Reviews and rating totals | Function | Fraud control and correct arithmetic |
| Verification, suspension, roles | Function, staff only | Privileged |
| Plans, payments, subscriptions, featured slots | Function | Money |
| Audit log | Function only | Must be tamper-resistant |

## 5. Cloud Functions catalogue

This is the complete list. Other documents refer to these names.

| Function | Type | Purpose | Module |
|---|---|---|---|
| `bootstrapUser` | Callable | Creates the user record after first login | M03 |
| `recordConsent` | Callable | Stores notice version and time | M03 |
| `upsertService` | Callable, staff | Service catalogue | M04 |
| `upsertServiceArea` | Callable, staff | Localities and zones | M04 |
| `manageStaff` | Callable, Super Admin | Invite, role, disable | M05 |
| `startStaffSession` | Callable, staff | Checks access after login, activates invitations | M05 |
| `updateAppConfig` | Callable, Super Admin | System configuration | M05 |
| `saveWorkerProfile` | Callable | Validates and stores profile changes | M07 |
| `submitWorkerProfile` | Callable | Sends the profile for review | M07 |
| `setWorkerAvailability` | Callable | Available, busy, off, pause | M07 |
| `saveWorkerPhoto` | Callable | Checks a picture, removes metadata, makes a thumbnail | M07 |
| `deleteWorkerPhoto` | Callable | Removes a work photo and its files | M07 |
| `reviewWorkerApplication` | Callable, staff | Approve, request changes, reject; publish or refuse a later change | M08 |
| `setWorkerAccountStatus` | Callable, staff | Suspend, reinstate, ban, refuse an appeal | M08 |
| `requestReinstatement` | Callable | Worker appeal | M08 |
| `createAssistedDraft` | Callable, staff | Prepares or deletes a profile for a phone number | M08 |
| `claimAssistedDraft` | Callable | The login with this number takes it over as a draft | M08 |
| `getWorkerContact` | Callable | Returns the phone number and records the contact | M09 |
| `sendPush` | Firestore trigger | Sends each saved notification to the person's phones | M10 |
| `syncWorkerListing` | Firestore trigger | Rebuilds search keys and listing state | M09 |
| `syncAfterAreaChange` | Firestore trigger | Updates the search keys when a place is added, moved or closed | M09 |
| `refreshRankScores` | Scheduled, nightly | Recalculates ranking | M09 |
| `createEnquiry` | Callable | Validates, checks duplicates, notifies | M11 |
| `respondToEnquiry` | Callable | Accept or decline; creates the booking | M11 |
| `cancelEnquiry` | Callable | Customer cancels before a response | M11 |
| `saveEnquiryPhoto` | Callable | Checks and cleans a picture of the problem | M11 |
| `expireEnquiries` | Scheduled, 15 min | Closes enquiries without an answer | M11 |
| `deleteOldEnquiryPhotos` | Scheduled, daily | Deletes pictures after 111 days | M11 |
| `updateBookingStatus` | Callable | Start, done, confirm, dispute, reschedule | M12 |
| `cancelBooking` | Callable | Cancel with a reason | M12 |
| `autoCompleteBookings` | Scheduled, hourly | Completes after 72 hours | M12 |
| `checkOpenBookings` | Scheduled, daily | Reminds workers, closes forgotten work | M12 |
| `submitReview` | Callable | Review and rating totals | M13 |
| `replyToReview` | Callable | Worker reply | M13 |
| `moderateReview` | Callable, staff | Publish or remove | M13 |
| `createReport` | Callable | Report a user, review or booking | M14 |
| `resolveReport` | Callable, staff | Outcome and linked action | M14 |
| `blockUser` | Callable | Block or unblock between two users | M14 |
| `saveSupportTicket` | Callable | Ask, reply, close | M14 |
| `answerSupportTicket` | Callable, staff | Answer, note, close | M14 |
| `requestAccountDeletion` | Callable | Starts or cancels deletion | M14 |
| `processAccountDeletions` | Scheduled, daily | Erases or anonymises data | M14 |
| `finishAccountDeletion` | Callable, Super Admin | The same at once, when the person asked for it | M14 |
| `setUserAccountStatus` | Callable, staff | Block or unblock a customer | M15 |
| `liftBlocks` | Scheduled, hourly | Ends blocks whose time is over | M15 |
| `noteFollowUp` | Callable, staff | Remembers a call about an unanswered enquiry | M15 |
| `resolveBookingDispute` | Callable, staff | Dispute outcome | M15 |
| `sendBroadcast` | Callable, staff | News to people who agreed, or a test to one phone | M15 |
| `deliverNews` | Trigger on `broadcasts` | Writes the news into every list | M15 |
| `aggregateDailyStats` | Scheduled, nightly | Totals of the last 8 days | M15 |
| `refreshStats` | Callable, staff | The same at once | M15 |
| `exportReport` | Callable, staff | CSV, recorded in the audit log | M15 |
| `upsertPlan` | Callable, Super Admin | New plan versions, on and off sale | M17 |
| `switchPlans` | Callable, Super Admin | End of the free pilot, with a trial, and the way back | M17 |
| `grantPlan` | Callable, Super Admin | Plan as a gift, for tests and goodwill | M17 |
| `createPurchaseOrder` | Callable | Prices the purchase and creates a Razorpay order | M18 |
| `confirmPayment` | Callable | Verifies checkout result with Razorpay | M18 |
| `razorpayWebhook` | HTTPS | Verifies and stores webhook events | M18 |
| `processPaymentEvent` | Firestore trigger | Applies stored events once | M18 |
| `issuePayLink` | Callable, staff | Expiring link for one worker and purchase | M18 |
| `runSubscriptionLifecycle` | Scheduled, hourly | M17: end of plans and of the trial. M19: start, reminders, featured end | M17, M19 |
| `changeSubscription` | Callable | Schedule a downgrade; staff extension | M19 |
| `refundPayment` | Callable, staff | Full or partial refund | M19 |
| `reconcilePayments` | Scheduled, hourly and daily | Finds missed or mismatched payments | M19 |
| `grantFeatured` | Callable, staff | Included or goodwill featured days | M20 |
| `upsertPromotion` | Callable, staff | Coupons | M21 |
| `previewPromotion` | Callable | Shows the discount before payment | M21 |
| `applyReferralCode` | Callable | Links a new user to a referrer | M21 |
| `settleReferrals` | Scheduled, daily | Checks conditions and gives rewards | M21 |
| `recordProfileViews` | Callable | Batched view counts | M22 |

**Standard steps for every callable:** App Check, sign-in, account status, permission, input validation, rate limit, idempotency key, transaction, audit entry for privileged actions, typed error code. These live in shared middleware built in M02.

## 6. Search

### 6.1 Approach

Firestore cannot combine two "array contains" filters in one query. Each worker document therefore holds combined keys in the form `serviceId|areaId`. A customer looking for a plumber in one locality needs a single filter, sorted by rank and paged 20 at a time.

- A **locality** is a planning unit such as a ward group, bazaar or village cluster, not every hamlet. Village names are stored as aliases that point to a locality.
- When a worker chooses a radius, the backend works out the localities covered and writes the keys. The cap is 60 localities and 5 services, plus one key `any|area` for each locality, so at most 360 keys.
- Distance shown to customers is calculated on the phone from map points.
- Text search runs on the phone against a cached catalogue of services, common problems and local words such as "motor", "nal" and "wiring".

### 6.2 Alternatives considered

| Option | Verdict |
|---|---|
| Geohash queries | Works, but [Google notes](https://firebase.google.com/docs/firestore/solutions/geoqueries) one radius search needs several queries and false matches must be filtered out. Combining that with ranking is awkward. Coordinates are stored so it can be added later |
| Dedicated search service | Better text search, but adds cost and another system to synchronise. Consider above about 5,000 workers |

### 6.3 Ranking

Score out of 100, recalculated nightly and after important events:

| Signal | Points |
|---|---|
| Rating, adjusted so that a few reviews do not dominate | 30 |
| Response rate and speed | 20 |
| Completion and low late cancellation | 15 |
| Recent activity | 15 |
| Profile completeness | 10 |
| Plan boost (maximum) | 10 |

New workers start with neutral values for 30 days so they can be found. The boost is capped so that a poor worker cannot buy the top position. Featured positions are fetched separately, limited to 3 and labelled "Sponsored".

## 7. Main flows

### 7.1 Enquiry to review

```mermaid
sequenceDiagram
  participant C as Customer app
  participant F as Functions
  participant D as Firestore
  participant W as Worker app
  participant S as Staff
  C->>F: createEnquiry
  F->>D: check limits and duplicates, save
  F->>W: push notification
  alt worker answers
    W->>F: respondToEnquiry (accept)
    F->>D: create booking and share contact details
    F->>C: push: accepted
    W->>F: updateBookingStatus (done)
    C->>F: confirm, then submitReview
  else no answer in 30 minutes
    S->>W: phone follow-up from the unanswered queue
  else no answer by deadline
    F->>C: expired, with alternatives
  end
```

### 7.2 Notifications

Each event first writes a notification record and then attempts a push. If the push fails, the record still appears when the app opens. Phone makers often restrict background apps, so staff also see enquiries unanswered for 30 minutes. Paid SMS or WhatsApp Business messages are a later option once volume justifies the cost.

## 8. States

| Object | States |
|---|---|
| Worker verification | `draft`, `submitted`, `changes_requested`, `approved`, `rejected` |
| Account | `active`, `paused`, `suspended`, `banned`, `deleted` |
| Enquiry | `pending`, `accepted`, `declined`, `expired`, `cancelled` |
| Booking | `confirmed`, `in_progress`, `awaiting_confirmation`, `completed`, `cancelled`, `disputed` |
| Payment | `created`, `authorized`, `captured`, `failed`, `expired`, `refund_pending`, `partially_refunded`, `refunded`, `needs_review` |
| Subscription | `scheduled`, `active`, `grace`, `expired`, `cancelled`, `refunded` |

Allowed booking changes: `confirmed` → `in_progress` or `cancelled`; `in_progress` → `awaiting_confirmation` or `disputed`; `awaiting_confirmation` → `completed` or `disputed`; `disputed` → `completed` by the customer, or `completed` or `cancelled` by staff. After 7 days without news, `confirmed` → `cancelled` (`no_report`) and `in_progress` → `awaiting_confirmation` by the system. A no-show is recorded as `cancelled` with the reason `no_show_worker` or `no_show_customer`.

## 9. Environments

| Environment | Purpose | Data |
|---|---|---|
| Local | Daily development on the Firebase Emulator Suite | Generated |
| Production | The only Firebase project. Razorpay stays in test mode until payments launch | Test data until launch, then real |

The owner chose to work directly in production (23 December 2026). New rules, functions and data changes are tested on the emulator first. All test data is deleted before launch.

## 10. Cost

### 10.1 Facts checked in December 2026

| Item | Published position |
|---|---|
| Blaze plan | [Needed](https://firebase.google.com/pricing) for phone login, Functions and Storage. Free quotas still apply |
| Phone login | [US$0.07 per SMS to India](https://cloud.google.com/identity-platform/pricing); the first 10 each day are free |
| Firestore | Free each day: 50,000 reads, 20,000 writes and 20,000 deletes |
| Storage | Free quotas for new buckets apply [only in three US regions](https://firebase.google.com/pricing), so Mumbai is billed from the start |
| Functions | 2 million calls a month free, plus compute allowances |
| Maps in India | [Maps SDK unlimited; 70,000 geocoding calls a month free](https://developers.google.com/maps/billing-and-pricing/pricing-india) |

### 10.2 Estimate

Assumptions: ₹90 per US dollar, 1.3 SMS per new user, 2 sessions per active user per day, 40 reads per session, and a cautious US$0.06 per 100,000 reads. The Mumbai read price was not confirmed on Google's page, so check it in the pricing calculator.

| Monthly item | Pilot: 650 new users, 300 active a day | Growth: 3,000 new users, 3,000 active a day |
|---|---|---|
| SMS sent, less 300 free | 845 − 300 = 545 → US$38 | 3,900 − 300 = 3,600 → US$252 |
| Firestore reads | 24,000 a day → free | 240,000 a day → US$3.42 |
| Files and downloads | Under US$2 | About US$8 |
| Functions, hosting, backups, logs | US$0–5 | US$5–20 |
| **Approximate total** | **US$40–45 (₹3,600–4,050)** | **US$268–283 (₹24,000–25,500)** |

At growth volume, SMS is about nine-tenths of the bill. That is when a local OTP provider is worth comparing (decision D5).

Not included: domain, Play Console registration, support phone, staff and marketing.

### 10.3 Cost controls

- Login only when needed, and long sessions so users rarely need a second OTP.
- Page size 20 and no live listeners on lists.
- Catalogue and localities cached, with a version number that shows when to refresh.
- Images compressed on the phone to about 250 KB, with thumbnails of about 20 KB.
- Dashboard totals calculated once a night, not by reading every document.
- Budget alerts at 50%, 80% and 100%. **Alerts do not stop spending**, so function instance limits and SMS limits are also set.

## 11. Growth path

| Stage | Change |
|---|---|
| 1 town | As designed |
| 5–10 towns | Zones per town, local moderators limited to their zones |
| 1 state | Dedicated search service, exports to BigQuery, minimum function instances |
| Several states | State-level tax and support processes, regional languages, possible separate worker app |

Area IDs carry state and district from the start, so expansion does not require moving data.

## 12. Architectural risks

| Risk | Response |
|---|---|
| Firestore region cannot be changed | Approve Mumbai before M00 |
| Copied data becomes out of date | One trigger owns each copy, plus a nightly repair check |
| Popular documents receive too many writes | Totals are updated per worker, views are batched |
| Slow first call to an idle function | Loading states; add minimum instances to key functions later |
| Dependence on Firebase | Repository interfaces isolate it in the mobile app, and one data layer does so in the web apps; weekly exports |
| Scheduled job fails silently | Each run records success; an alert fires if a run is missed |
| Unexpected bill | Limits, alerts and App Check |
