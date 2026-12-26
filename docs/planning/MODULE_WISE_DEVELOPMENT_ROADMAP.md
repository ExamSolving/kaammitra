# KaamMitra: Module-wise Development Roadmap

**Document 9 of 10** · Module numbers are also the implementation order.

---

## 1. How to work

- Complete one module at a time: plan, build, test, show, approve.
- Every module leaves the app working. Unfinished features stay behind a configuration switch.
- Backend and rules are released before the app screens that need them.
- All earlier tests run with every module, so new work cannot silently break old work.
- Module sizes compare complexity and are not time promises. **S** is a few simple screens, **M** has some rules and backend work, **L** has several connected states, and **XL** must be divided first.

## 2. Order and dependencies

| Module | Name | Release | Size | Depends on |
|---|---|---|---|---|
| M00 | Foundation and environments | R1 | M | None |
| M01 | Design system and localisation | R1 | M | M00 |
| M02 | Trusted backend core | R1 | M | M00 |
| M03 | Authentication, consent and modes | R1 | M | M01, M02 |
| M04 | Service catalogue and localities | R1 | M | M02, M03 |
| M05 | Admin shell and staff access | R1 | M | M02, M04 |
| M06 | Customer profile and addresses | R1 | S | M03, M04 |
| M07 | Worker onboarding and profile | R1 | L | M03, M04 |
| M08 | Verification, suspension and reinstatement | R1 | M | M05, M07 |
| M09 | Discovery and worker profile | R1 | L | M04, M06, M08 |
| M10 | Notifications | R1 | M | M02, M03 |
| M11 | Enquiries | R1 | L | M06, M09, M10 |
| M12 | Bookings | R1 | L | M11 |
| M13 | Reviews and moderation | R1 | M | M12 |
| M14 | Reports, support and account deletion | R1 | M | M05, M12, M13 |
| M15 | Admin operations | R1 | M | M08, M12, M13, M14 |
| M16 | Hardening and pilot launch | R1 | L | M00–M15 |
| M17 | Plans and entitlements | R2 | M | M16 and the pilot gate |
| M18 | Razorpay payments and worker website | R2 | L | M17 |
| M19 | Subscription lifecycle, refunds and reconciliation | R2 | L | M18 |
| M20 | Featured listings | R2 | M | M19 |
| M21 | Coupons and referrals | R2 | M | M19 |
| M22 | Insights and reports | R2 | M | M17, M15 |
| M23 | Expansion | Later | XL | M16 for product features |

```mermaid
flowchart LR
  M00 --> M01 --> M03
  M00 --> M02 --> M03
  M03 --> M04 --> M05
  M04 --> M06 --> M09
  M04 --> M07 --> M08 --> M09
  M05 --> M08
  M03 --> M10
  M09 --> M11 --> M12 --> M13 --> M14 --> M15 --> M16
  M10 --> M11
  M16 --> M17 --> M18 --> M19
  M19 --> M20
  M19 --> M21
  M17 --> M22
```

**Shortest useful path:** the first real demonstration is possible after M12, when a customer can find a worker and complete a job.

**Work that can overlap** if more than one person is available: M05 with M06, and M10 with M08.

## 3. Checks that apply to every module

A module is done only when all of these are true, in addition to its own condition:

- [ ] Works in Hindi and English, with large text and no internet
- [ ] Loading, empty, error and success states exist
- [ ] New rules and functions have tests for allowed and refused access
- [ ] No private data in logs, analytics or notifications
- [ ] Reads for each new screen have been counted
- [ ] All earlier tests pass
- [ ] Documents updated if a decision changed
- [ ] Shown on a real low-cost Android phone and accepted by the owner

## 4. Modules

Paths without a prefix are inside `apps/mobile/lib/`. Paths marked *admin* are inside `apps/admin/src/` (Next.js).

### M00 · Foundation and environments

**R1** · Size **M** · Order **1 of 24**

| Item | Detail |
|---|---|
| Purpose | Create the repository, projects and automated checks that every later module relies on. |
| Screens | One placeholder screen per app |
| Features | Flutter app and npm workspace; sample data contract check; one production Firebase project; emulators; Crashlytics; budget alerts; continuous integration |
| App files and folders | `apps/mobile/lib/main.dart`, `bootstrap.dart`, `core/config/`, `core/errors/`; Next.js shells in `apps/admin/` and `apps/website/`; `packages/contracts/` |
| Firebase collections | None. Deny-all rules are deployed |
| Cloud Functions | None. Empty deployable project |
| Depends on | None; decisions D9, D13, D14 |
| Tests | Build and start test for each app; deny-all rule test; pipeline fails on a formatting or analysis error |
| Definition of done | The mobile app, admin portal and website run, a test crash is reported, a push to Git runs all checks, and a budget alert has been tested |

### M01 · Design system and localisation

**R1** · Size **M** · Order **2 of 24**

| Item | Detail |
|---|---|
| Purpose | Give every later screen the same look, states and languages. |
| Screens | Component gallery (debug builds only), language choice |
| Features | Tokens, theme, fonts, buttons, inputs, cards, job slip, sheets, dialogs, skeletons, empty, error and offline states; Hindi and English |
| App files and folders | `design/tokens.json`; `core/design/tokens/`, `theme/`, `widgets/`; `l10n/`; web `packages/web_ui/`; `core/network/connectivity_provider.dart` |
| Firebase collections | None |
| Cloud Functions | None |
| Depends on | M00 |
| Tests | Widget and image tests in both languages; 200% text; contrast; missing translation check |
| Definition of done | All components in the gallery pass both languages and large text, and the owner approves the look |

### M02 · Trusted backend core

**R1** · Size **M** · Order **3 of 24**

| Item | Detail |
|---|---|
| Purpose | Build the shared safety steps before any feature needs them. |
| Screens | None |
| Features | Function middleware for App Check, login, permission, validation, rate limits, request keys and errors; audit writer; notification record helper; secrets; seed data |
| App files and folders | `core/firebase/functions_client.dart`, `core/errors/error_mapper.dart`; backend `functions/src/core/`; `packages/contracts/` |
| Firebase collections | `audit_logs`, `rate_limits`, `request_keys`, `app_config` |
| Cloud Functions | None public; middleware and test function only |
| Depends on | M00 |
| Tests | Unit tests for every middleware step; repeated request returns the same result; clients cannot reach technical collections |
| Definition of done | A sample function rejects every invalid caller and writes an audit entry |

### M03 · Authentication, consent and modes

**R1** · Size **M** · Order **4 of 24**

| Item | Detail |
|---|---|
| Purpose | Let people sign in only when needed and record consent. |
| Screens | Splash, login, OTP, consent, name, update required, maintenance |
| Features | Phone OTP, guest state, session, mode switch, consent, sign out, start-up checks, return to the intended screen |
| App files and folders | `features/auth/`, `app/router/guards/`, `app/providers/session_provider.dart` |
| Firebase collections | `users`, `users/consents`, `users/devices`, `app_config` |
| Cloud Functions | `bootstrapUser`, `recordConsent` |
| Depends on | M01, M02; decision D5 |
| Tests | Test numbers, wrong and expired OTP, resend, no network; guard tests; user cannot change protected fields |
| Definition of done | A new user signs in on a real phone, consent is stored, and a suspended user is stopped |

### M04 · Service catalogue and localities

**R1** · Size **M** · Order **5 of 24**

| Item | Detail |
|---|---|
| Purpose | Provide the services and places used by search, profiles and jobs. |
| Screens | Locality picker, service list (exact position without a map: M06); admin catalogue and locality screens |
| Features | Language names, search words, aliases, optional GPS, nearest locality, cached catalogue |
| App files and folders | `features/catalogue/`, `core/services/location_service.dart`; admin `features/catalogue/` |
| Firebase collections | `services`, `service_areas`, `app_config` |
| Cloud Functions | `upsertService`, `upsertServiceArea` |
| Depends on | M02, M03; decision D12. Admin screens are completed with M05 |
| Tests | Search with Hindi, English and local spellings; permission refused; cache refresh; public read and no client write |
| Definition of done | The confirmed Padrauna list is loaded and a customer can choose a place without GPS |

### M05 · Admin shell and staff access

**R1** · Size **M** · Order **6 of 24**

| Item | Detail |
|---|---|
| Purpose | Give staff a secure workspace with correct permissions. |
| Screens | Staff login, second factor, home, staff list, audit log, configuration |
| Features | Invitations, roles, zones, disable, permission-based menu, reason dialog, shared table |
| App files and folders | None. Next.js: `apps/admin/src/app/`, `lib/`, `components/`, `features/staff_auth/`, `features/staff/` |
| Firebase collections | `admin_users`, `audit_logs`, `app_config` |
| Cloud Functions | `manageStaff`, `startStaffSession`, `updateAppConfig` |
| Depends on | M02, M04 |
| Tests | Permission matrix for all three roles; disabled staff lose access; nobody can change their own role |
| Definition of done | All staff roles are tested and the catalogue can be managed from the web |

### M06 · Customer profile and addresses

**R1** · Size **S** · Order **7 of 24**

| Item | Detail |
|---|---|
| Purpose | Store the details needed to send an enquiry. |
| Screens | Short onboarding, profile, edit profile, address list and form, settings |
| Features | Name, default locality, up to 5 addresses with optional exact position, language, marketing choice |
| App files and folders | `features/customer_profile/` |
| Firebase collections | `users`, `users/addresses` |
| Cloud Functions | None; the app writes its own data, limited by rules (decision 0006) |
| Depends on | M03, M04 |
| Tests | Address validation; another user cannot read an address; maximum number |
| Definition of done | A customer can add, edit and choose an address in either language |

### M07 · Worker onboarding and profile

**R1** · Size **L** · Order **8 of 24**

| Item | Detail |
|---|---|
| Purpose | Turn a worker's details into a complete profile ready for review. |
| Screens | 6 onboarding steps with preview, edit profile, portfolio, availability, hours |
| Features | Drafts, services, prices, radius, coverage, photo process, availability, pause, submit |
| App files and folders | `features/worker_profile/`, `core/services/photo_picker.dart` |
| Firebase collections | `workers`, `workers/private`, `workers/portfolio` |
| Cloud Functions | `saveWorkerProfile`, `submitWorkerProfile`, `setWorkerAvailability`, `saveWorkerPhoto`, `deleteWorkerPhoto` |
| Depends on | M03, M04; decision D6 |
| Tests | Resume a draft; limits; bad files; location removed from photos; protected fields rejected; slow network |
| Definition of done | A worker finishes a profile on a low-cost phone and it is submitted but not public |

### M08 · Verification, suspension and reinstatement

**R1** · Size **M** · Order **9 of 24**

| Item | Detail |
|---|---|
| Purpose | Decide who may be listed and remove unsafe profiles quickly. |
| Screens | Worker status and appeal; admin queue, detail, checklist, assisted onboarding, suspend |
| Features | Approve, request changes, reject, suspend, reinstate, ban, pending changes, claim a draft by OTP |
| App files and folders | `features/worker_profile/`; admin `features/workers/` |
| Firebase collections | `workers`, `workers/private`, `worker_reviews`, `assisted_drafts`, `admin_users`, `audit_logs` |
| Cloud Functions | `reviewWorkerApplication`, `setWorkerAccountStatus`, `requestReinstatement`, `createAssistedDraft`, `claimAssistedDraft` |
| Depends on | M05, M07 |
| Tests | Every state change allowed and refused; time limit for moderators; audit entry for each decision |
| Definition of done | Staff approve a real test worker in the field and a suspension removes a listing within a minute |

### M09 · Discovery and worker profile

**R1** · Size **L** · Order **10 of 24**

| Item | Detail |
|---|---|
| Purpose | Help a customer find and contact a suitable worker. |
| Screens | Customer home, search, results, filters, worker profile, gallery, saved workers |
| Features | Guest browsing, ranking, sorting, filters, distance, call, WhatsApp, favourites |
| App files and folders | `features/customer_home/`, `features/discovery/` (also saved workers) |
| Firebase collections | `workers`, `workers/portfolio`, `services`, `service_areas`, `users/favourites` |
| Cloud Functions | `syncWorkerListing`, `syncAfterAreaChange`, `getWorkerContact`, `refreshRankScores` |
| Depends on | M04, M06, M08; decision D7 |
| Tests | Correct locality results; unlisted workers hidden; paging; contact limit; reads per session; guest returns after login |
| Definition of done | A guest finds a listed worker in 3 taps from home and no phone number is in public data |

### M10 · Notifications

**R1** · Size **M** · Order **11 of 24**

| Item | Detail |
|---|---|
| Purpose | Deliver job updates and keep a list inside the app. |
| Screens | Notification list, permission explanation, preferences |
| Features | Device registration, translated templates, push, unread count, open related screen, removal of old devices |
| App files and folders | `features/notifications/`, `core/services/push_service.dart` |
| Firebase collections | `users/notifications`, `users/devices` |
| Cloud Functions | Shared notification helper from M02; no new public function |
| Depends on | M02, M03 |
| Tests | App open, in background and closed; permission refused; sign out removes the device; two phone brands with strict battery saving |
| Definition of done | A test event appears in the list even when push fails |

### M11 · Enquiries

**R1** · Size **L** · Order **12 of 24**

| Item | Detail |
|---|---|
| Purpose | Carry a customer's request to a worker and get an answer. |
| Screens | Enquiry form, review and send, customer job list, enquiry detail; worker dashboard, enquiry detail |
| Features | Photos, slots, urgent flag, limits, duplicate protection, accept, decline, cancel, expiry, alternatives |
| App files and folders | `features/jobs/` domain, data, application and enquiry screens; `features/worker_dashboard/` |
| Firebase collections | `enquiries`, `enquiries/private`, `enquiry_locks`, `bookings` |
| Cloud Functions | `createEnquiry`, `respondToEnquiry`, `cancelEnquiry`, `expireEnquiries` |
| Depends on | M06, M09, M10 |
| Tests | Double tap; retry after lost network; two actions at once; working-hour expiry; address hidden before acceptance |
| Definition of done | The full path works on two phones and acceptance creates exactly one booking |

### M12 · Bookings

**R1** · Size **L** · Order **13 of 24**

| Item | Detail |
|---|---|
| Purpose | Manage the job from acceptance to completion. |
| Screens | Booking detail for both roles, reschedule, cancel, confirm, dispute, history |
| Features | Status timeline, contact details, reschedule, late cancellation, no-show, automatic completion, amount note, book again |
| App files and folders | `features/jobs/presentation/customer/`, `presentation/worker/`, `application/booking_controller.dart` |
| Firebase collections | `bookings`, `bookings/private`, `bookings/events` |
| Cloud Functions | `updateBookingStatus`, `cancelBooking`, `autoCompleteBookings` |
| Depends on | M11 |
| Tests | Full table of allowed and refused changes by role; 72-hour completion; contact details close after 7 days |
| Definition of done | All booking outcomes can be reached and none can be forced by the wrong person |

### M13 · Reviews and moderation

**R1** · Size **M** · Order **14 of 24**

| Item | Detail |
|---|---|
| Purpose | Build reputation from real jobs. |
| Screens | Leave a review, review list, worker reply; admin review queue |
| Features | One review per booking, edit time, tags, filter, reply, hold, remove, correct totals |
| App files and folders | `features/reviews/`; admin `features/reviews/` |
| Firebase collections | `reviews`, `workers`, `bookings` |
| Cloud Functions | `submitReview`, `replyToReview`, `moderateReview` |
| Depends on | M12 |
| Tests | Rating totals after add, edit and removal; simultaneous reviews; no review without a completed booking |
| Definition of done | Rating totals match the reviews after a repeated-change test |

### M14 · Reports, support and account deletion

**R1** · Size **M** · Order **15 of 24**

| Item | Detail |
|---|---|
| Purpose | Keep people safe and give them control of their data. |
| Screens | Report, block, help, tickets, delete account, legal pages; admin complaint, ticket and data request queues; website deletion page |
| Features | Priority for safety, block, ticket replies, 7-day deletion wait, erase and anonymise |
| App files and folders | `features/support/`; admin `features/reports/`, `features/support/`, `features/public/` |
| Firebase collections | `reports`, `support_tickets`, `users/blocks`, `deletion_requests` |
| Cloud Functions | `createReport`, `resolveReport`, `blockUser`, `saveSupportTicket`, `answerSupportTicket`, `requestAccountDeletion`, `processAccountDeletions`, `finishAccountDeletion` |
| Depends on | M05, M12, M13 |
| Tests | Reporter's identity hidden; blocked users cannot contact; deletion with open jobs; every data location cleared |
| Definition of done | A test account is completely removed according to the retention table |

### M15 · Admin operations

**R1** · Size **M** · Order **16 of 24**

| Item | Detail |
|---|---|
| Purpose | Let a small team run the town each day. |
| Screens | Overview, unanswered enquiries, customers, bookings, disputes, broadcasts, reports |
| Features | 30-minute follow-up list, dispute decision, customer block, daily totals, CSV, broadcasts |
| App files and folders | None. Admin `features/jobs/`, `customers/`, `news/`, `statistics/` |
| Firebase collections | `stats`, `broadcasts`, `enquiries`, `bookings`, `users` |
| Cloud Functions | `setUserAccountStatus`, `liftBlocks`, `resolveBookingDispute`, `noteFollowUp`, `sendBroadcast`, `deliverNews`, `aggregateDailyStats`, `refreshStats`, `exportReport` |
| Depends on | M08, M12, M13, M14 |
| Tests | Totals against sample data; permission tests; broadcast respects choice and daily limit; export logged |
| Definition of done | Staff can complete a full day's tasks using a written checklist |

### M16 · Hardening and pilot launch

**R1** · Size **L** · Order **17 of 24**

| Item | Detail |
|---|---|
| Purpose | Prove that the product is safe and stable, then launch. |
| Screens | No new screens |
| Features | Security tests, speed, backup practice, App Check enforcement, store listing, closed test, field training |
| App files and folders | Fixes only; `integration_test/`; release configuration |
| Firebase collections | All R1 collections |
| Cloud Functions | All R1 functions; one nightly check, `checkRatings` |
| Depends on | M00–M15; decision D11 |
| Tests | Everything in `TESTING_AND_RELEASE_PLAN.md` sections 2–8 except payments |
| Definition of done | Release checklist is signed, no critical defects remain, and the app is approved on Google Play |

### M17 · Plans and entitlements

**R2** · Size **M** · Order **18 of 24**

| Item | Detail |
|---|---|
| Purpose | Define what each plan allows and enforce it everywhere. |
| Screens | Read-only plan status in the app; admin plan versions |
| Features | Plan versions, limits, Free fallback, move pilot workers to Free or a trial, hide extra items |
| App files and folders | `features/worker_plan/`; admin `features/billing/plans/` |
| Firebase collections | `plans`, `workers/private` |
| Cloud Functions | `upsertPlan`; plan limits added to `saveWorkerProfile` and `syncWorkerListing` |
| Depends on | M16 and the pilot gate; decisions D1–D4 |
| Tests | Every limit at, below and above its value; old plan versions unchanged; expiry by time |
| Definition of done | Limits work for all plans with manually created test rights, and the app contains no purchase |

### M18 · Razorpay payments and worker website

**R2** · Size **L** · Order **19 of 24**

| Item | Detail |
|---|---|
| Purpose | Take payment safely and activate the correct plan once. |
| Screens | Website login, plans, summary, checkout, result, pay link; admin transactions |
| Features | Orders, checkout, signatures, webhook, single fulfilment, pay links |
| App files and folders | `apps/website/`; `functions/src/payments/`; admin `features/billing/transactions/`; read-only `features/worker_plan/` |
| Firebase collections | `payments`, `payment_events`, `pay_links`, `subscriptions`, `counters` |
| Cloud Functions | `createPurchaseOrder`, `confirmPayment`, `razorpayWebhook`, `processPaymentEvent`, `issuePayLink` |
| Depends on | M17; approved Razorpay account |
| Tests | All payment cases in the testing plan section 6 |
| Definition of done | Test payments activate exactly once in every order of events, and no secret is in client code |

### M19 · Subscription lifecycle, refunds and reconciliation

**R2** · Size **L** · Order **20 of 24**

| Item | Detail |
|---|---|
| Purpose | Keep plans, money and records correct over time. |
| Screens | Payment history, receipts, change plan; admin subscriptions, refunds, reconciliation |
| Features | Reminders, grace, expiry, renewal, upgrade credit, downgrade, refunds, daily matching |
| App files and folders | `apps/website/` account pages; `functions/src/subscriptions/`; admin `features/billing/` |
| Firebase collections | `subscriptions`, `payments/refunds`, `reconciliation_runs` |
| Cloud Functions | `runSubscriptionLifecycle`, `changeSubscription`, `refundPayment`, `reconcilePayments` |
| Depends on | M18; decision D10 |
| Tests | Simulated time for all dates; upgrade arithmetic; missed job; deliberate mismatches; refund limits by role |
| Definition of done | Two weeks of test-mode payments reconcile with no unexplained difference. **Payments can go live after this module, not before** |

### M20 · Featured listings

**R2** · Size **M** · Order **21 of 24**

| Item | Detail |
|---|---|
| Purpose | Sell limited sponsored places fairly. |
| Screens | Website featured purchase; sponsored places in results; admin slots |
| Features | Capacity 3, hold, dates, plan-included days, label, automatic end |
| App files and folders | `features/discovery/presentation/widgets/sponsored_section.dart`; website; admin `features/growth/featured/` |
| Firebase collections | `featured_slots`, `workers`, `payments`, `counters` |
| Cloud Functions | `grantFeatured`; featured support in `createPurchaseOrder` and `runSubscriptionLifecycle` |
| Depends on | M19 |
| Tests | Two buyers for the last place; late payment; expiry; label in both languages; suspended worker removed |
| Definition of done | Capacity cannot be exceeded and every paid place is labelled |

### M21 · Coupons and referrals

**R2** · Size **M** · Order **22 of 24**

| Item | Detail |
|---|---|
| Purpose | Support growth without inviting fraud. |
| Screens | Coupon on the website, referral page, share worker; admin promotions and referrals |
| Features | Limits, reservation, public profile page, reward days, risk flags |
| App files and folders | `features/worker_plan/referral/`, `features/discovery/application/share_controller.dart`; website; admin `features/growth/` |
| Firebase collections | `promotions`, `promotions/redemptions`, `referrals` |
| Cloud Functions | `upsertPromotion`, `previewPromotion`, `applyReferralCode`, `settleReferrals` |
| Depends on | M19 |
| Tests | Simultaneous last coupon; release after an unpaid order; self-referral; same device; code guessing |
| Definition of done | Discounts match the payment exactly and rewards need a real completed job |

### M22 · Insights and reports

**R2** · Size **M** · Order **23 of 24**

| Item | Detail |
|---|---|
| Purpose | Show workers the value of a plan and show staff where supply is missing. |
| Screens | Worker insights; admin supply gaps, funnel, retention, revenue |
| Features | Batched views, daily totals, plan-based access |
| App files and folders | `features/worker_insights/`; admin `features/reports/` |
| Firebase collections | `workers/stats_daily`, `stats` |
| Cloud Functions | `recordProfileViews`; extended `aggregateDailyStats` |
| Depends on | M17, M15 |
| Tests | Totals against known data; own views excluded; cost per 1,000 views; access by plan |
| Definition of done | Numbers agree across worker, admin and source records |

### M23 · Expansion

**Later** · Size **XL** · Order **24 of 24**

| Item | Detail |
|---|---|
| Purpose | Hold later ideas until evidence supports them. |
| Screens | To be designed for each item |
| Features | More towns, request to several workers, auto-renewal, lead charges, chat, voice, dark mode, languages, team accounts, iOS, separate worker app |
| App files and folders | To be planned per item |
| Firebase collections | To be planned per item |
| Cloud Functions | To be planned per item |
| Depends on | M16 for product features; M19 for billing features |
| Tests | To be planned per item |
| Definition of done | Each item has its own approved plan before work starts |

## 5. Milestones

| Milestone | After | What it proves | Decision |
|---|---|---|---|
| A. Foundation | M05 | Secure base, look and staff access | Is the design right? |
| B. Supply | M08 | Real workers can be registered and checked | Start field onboarding |
| C. First full job | M12 | The core idea works | Trial with 5–10 friendly users |
| D. Pilot | M16 | Safe to open to the town | Launch free |
| E. Monetisation | M19 | Money and plans are correct | Launch paid plans |
| F. Growth | M22 | Paid visibility and insight | Next town or improve this one |

Start registering workers at milestone B. Launching with an empty list would waste the first customers' visit.

## 6. Complexity

| Area | Complexity | Hardest part |
|---|---|---|
| Customer experience | Medium | Good results when supply is small |
| Worker experience | Medium to high | Easy onboarding on low-cost phones |
| Enquiries and bookings | High | Many states and two people acting at once |
| Admin | Medium | Many screens and correct permissions |
| Payments | High | Late, repeated and missing events |
| Security and privacy | High | Must be correct in every module |
| Operations | High | Workers' response and trust, which software cannot solve alone |

| Release | Modules | S | M | L |
|---|---|---|---|---|
| Release 1 | 17 | 1 | 11 | 5 |
| Release 2 | 6 | 0 | 4 | 2 |
| Later | 1 (M23) | – | – | To be divided |

**Outside waiting time:** business registration, Razorpay approval, Play Console verification, trademark search, legal review, and closed testing. Begin these during M00 because they can delay launch more than development.

## 7. Development risks

| Risk | Response |
|---|---|
| Scope grows during the pilot | New ideas go to M23 and are reviewed at milestones |
| Admin work is underestimated | It is included as five separate R1 modules: M05, M08, M13, M14 and M15 |
| Payment work starts too early | Pilot gate must be met before M17 |
| Quality differs between modules | Same completion checks every time |
| Dart and TypeScript models drift apart | Shared sample data tested in both languages |
| Emulator behaves differently from real services | Test on a real phone with test accounts at the end of each module |

## 8. Approval needed to start

M00 can begin when **D9** (Mumbai region), **D13** (name, domain and package ID) and **D14** (budget) are approved. **D8** is decided: Next.js for the admin portal. The full decision list is in `PRODUCT_REQUIREMENTS.md` section 12.

## 9. Planning checklist

- [x] Product scope, users and business rules
- [x] Missing features identified and assigned a release
- [x] Roles, permissions and worker lifecycle
- [x] System, Flutter and admin structure
- [x] Database collections, indexes and access rules
- [x] Security, privacy, backup and abuse prevention
- [x] Payment, refund and reconciliation design
- [x] Design system in two languages
- [x] 24 modules with dependencies, tests and completion conditions
- [x] Testing and release plan
- [x] Cost estimate and main risks
- [ ] Owner decisions D1–D14
- [ ] Legal and tax advice
- [ ] Field check of localities, categories and price willingness
