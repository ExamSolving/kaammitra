# KaamMitra: Firebase Security Plan

**Document 6 of 10** · Rules are described in plain language. The actual rule files are written and tested in the module that needs them.

---

## 1. What we are protecting against

| Threat | Main protection |
|---|---|
| Worker gives themselves verification, rank or a paid plan | Those fields can be written only by the backend |
| Someone copies all worker phone numbers | Numbers are not in public documents; each reveal is logged and limited |
| Customer's address leaks | Shared only after acceptance, for a limited time |
| Person makes themselves staff | Roles assigned only by a Super Admin through the backend |
| Fake payment success | Backend confirms with Razorpay and checks signatures |
| OTP bombing or SMS fraud | India-only SMS, app verification, budget alerts |
| Fake enquiries or reviews | Limits, one-open-enquiry lock, reviews only for completed jobs |
| Staff member misuses access | Least privilege, reasons, audit log |
| Stolen staff password | Second factor, short sessions, instant disable |
| Harmful file upload | Type and size limits, server-side processing |

## 2. Layers

1. **App Check** confirms that requests come from the genuine app or website.
2. **Authentication** identifies the person.
3. **Security rules** decide which documents can be read or written.
4. **Cloud Functions** check permission, input, limits and state.
5. **Audit log and alerts** reveal misuse.

No single layer is trusted alone. App Check in particular reduces abuse but does not prove that a person is honest.

## 3. Authentication

**Customers and workers**
- Phone OTP. New Firebase projects [allow no SMS regions by default](https://firebase.google.com/docs/auth/android/phone-auth), so only India is enabled.
- The app's signing fingerprints are registered so Play Integrity can verify it. Firebase falls back to reCAPTCHA if that is unavailable.
- Test phone numbers are removed before launch.
- Sessions stay signed in. Changes to payment-related details need a recent login. Account deletion has a wait of 7 days instead (decision 0014).

**Known weakness:** phone numbers can be recycled or taken over by SIM swap. For this reason an account never holds money, and a sudden device change on a worker account is recorded.

**Staff**
- Separate accounts with email and password plus a second factor. The second factor is an authenticator app, which needs the Identity Platform upgrade of Firebase Authentication and sends no SMS.
- No public registration. A Super Admin sends invitations.
- Sign out after 30 minutes without activity and 12 hours at most.
- The login lasts only for the browser session and is not remembered after the browser closes.
- Two Super Admin accounts from the start, one kept as an emergency account.
- The first Super Admin is created by a one-time script that is run by the owner and recorded.

## 4. Roles and permissions

Customer and worker are **relationships to data**, not privileges. The app mode in `users.activeMode` never grants access. Being a worker means owning a `workers` document.

Staff roles are stored only in **`admin_users`**. Rules and staff functions read this record for every request, so a changed role or a disabled account counts at once. Copying roles into login claims was dropped in M05, because claims stay valid for up to an hour after a change. When a staff account is disabled, the backend also ends its sessions.

### Permission matrix

| Permission | Moderator | Admin | Super Admin |
|---|---|---|---|
| `workers.review` | Yes | Yes | Yes |
| `workers.suspend` | Temporary, up to 7 days | Yes | Yes |
| `workers.ban` | No | Recommend | Yes |
| `customers.view` | Limited view | Yes | Yes |
| `customers.block` | Temporary, up to 7 days | Yes | Yes |
| `catalogue.edit` | No | Yes | Yes |
| `enquiries.view` | Yes | Yes | Yes |
| `bookings.view` | Yes | Yes | Yes |
| `bookings.resolve` | Yes | Yes | Yes |
| `reviews.moderate` | Yes | Yes | Yes |
| `reports.resolve` (also support) | Yes | Yes | Yes |
| `accounts.delete` (without the wait) | No | No | Yes |
| `analytics.view` | Operational only | Yes | Yes |
| `broadcasts.send` | No | Yes | Yes |
| `reports.export` | No | Yes, logged | Yes, logged |
| `payments.view` | No | Yes | Yes |
| `payments.link` | Create pay links | Yes | Yes |
| `payments.refund` | No | Up to ₹500 | Any amount |
| `payments.reconcile` | No | Yes | Yes |
| `promotions.edit` | No | Yes | Yes |
| `plans.edit` | No | No | Yes |
| `staff.manage` | No | No | Yes |
| `config.edit` | No | No | Yes |
| `audit.view` | Own actions | Yes | Yes |

A moderator can also be limited to zones. Nobody can change their own role or approve a worker account that uses their own phone number.

## 5. Firestore rules

**Starting point:** deny everything, then allow specific paths.

| Path | Read | Write from an app |
|---|---|---|
| `users/{uid}` | Owner; staff | Owner, named fields only, with type and length checks |
| `users/{uid}/addresses` | Owner | Owner, valid shape |
| `users/{uid}/favourites` | Owner | Owner; create and delete |
| `users/{uid}/devices` | None | Owner |
| `users/{uid}/notifications` | Owner | Owner, `readAt` only |
| `users/{uid}/consents`, `blocks` | Owner | None |
| `workers/{id}` | Anyone if listed; owner; staff | None |
| `workers/{id}/private/contact`, `status`, `entitlement` | Owner; staff | None |
| `workers/{id}/private/verification` | Staff | None |
| `worker_reviews/{id}` | Staff | None |
| `assisted_drafts/{phone}` | Staff; the login with this number | None |
| `worker_contacts/{id}` | None | None |
| `workers/{id}/portfolio` | Anyone if visible; owner; staff | None |
| `services`, `service_areas`, `app_config/public` | Anyone | None |
| `enquiries`, `bookings` | Participants; staff | None |
| `enquiries/{id}/customer_only/address` | Customer only | None |
| `bookings/{id}/contact/details` | Participants until `visibleUntil` | None |
| `reviews` | Anyone if published; author and staff in every state. The worker does not see a held one | None |
| `plans` | Anyone if active; staff | None |
| `payments`, `subscriptions`, `featured_slots` | Owning worker; staff | None |
| `support_tickets` with `messages` | Owner, without notes of staff; staff | None |
| `deletion_requests/{uid}` | Owner; staff | None |
| `reports`, `promotions`, `stats` | Staff | None |
| `broadcasts` | Admin, Super Admin | None |
| `audit_logs` | Staff with permission | None |
| Technical collections, `payment_events`, `pay_links` | None (staff read for events) | None |

**Points that are easy to get wrong**

- Rules do not filter results. A query must itself ask only for permitted documents.
- Rules cannot hide one field, which is why private data has its own documents.
- Cloud Functions bypass rules, so each function must check permission itself.
- Extra document lookups inside rules are billed as reads.
- A suspended user keeps a valid login. Rules and functions check `accountStatus` before allowing writes.

**Protected fields.** No app can write any of these: staff role, `accountStatus`, `verificationStatus`, `isListed`, `badges`, ratings, `rankScore`, `searchKeys`, `featuredKeys`, entitlement, payment, subscription or refund data.

## 6. Storage rules

| Path | Who can upload | Limits | Who can read |
|---|---|---|---|
| `workers/{uid}/profile/`, `portfolio/` | Functions | – | Public |
| `held/{uid}/` | Functions, during a suspension | – | Nobody |
| `enquiries/{customerId}/` | Functions | – | Whoever knows the random name; it is only in the enquiry |

No app can write to the storage. Folders cannot be listed.

**Image process** (decision 0007)
1. The app makes the picture smaller and sends it to `saveWorkerPhoto`.
2. The function checks the real file type, size and dimensions, creates a new clean image, removes hidden data including GPS position, and makes a thumbnail.
3. Only the clean version is stored.

A new image can only be seen publicly after processing. Profile photos also need staff approval. Automated detection of unsuitable images is a later option; in the pilot, staff look at new portfolio photos.

**Public files:** anyone who has the address of a public worker photo can open it even after the listing ends, until the file is deleted. Suspension therefore moves the worker's images out of the public folder.

## 7. Privacy

| Data | Rule |
|---|---|
| Worker phone | Never in the public document. `getWorkerContact` needs login, allows 15 different workers a day, and records each reveal |
| Worker home | Only the locality is public. Distance is measured to the locality centre |
| Customer phone and address | Visible to the worker only after acceptance, until 7 days after the job |
| Identity document | Seen by staff, not stored. Only type, date and checker are recorded |
| Location | Read once when asked. No background tracking |
| Analytics | No names, phone numbers, addresses or free text |
| Logs | Phone numbers shortened to the last 2 digits |

**An honest limit:** once a number has been shown, we cannot control how it is used. The worker is told this clearly before registering.

**Legal preparation:** [India's core data protection duties start on 13 May 2027](https://www.barandbench.com/law-firms/view-point/meity-notifies-final-digital-personal-data-protection-rules-2025), including notice, consent, security, user rights and breach reporting. Build for them from Release 1: consent records, correction and deletion requests, a retention schedule, a grievance contact, and a breach procedure that can meet the [72-hour reporting limit](https://www.barandbench.com/amp/story/law-firms/view-point/meity-notifies-final-digital-personal-data-protection-rules-2025). A lawyer must confirm the details.

## 8. Abuse prevention

### OTP

- Login only when needed.
- India-only SMS region.
- Resend after 30 seconds, then longer waits, with a limit per phone on the device. Firebase applies its own limits, which we cannot fully configure.
- Alert when SMS sent is more than three times completed logins.
- Emergency switch that hides login and shows the support number.
- Google also offers [SMS fraud protection using reCAPTCHA](https://docs.cloud.google.com/identity-platform/docs/recaptcha-tfp) with Identity Platform. Turn it on if attacks appear, after checking the price.

### Limits per account

| Action | Limit |
|---|---|
| Create an enquiry | 10 a day, 5 open |
| Reveal a worker's number | 15 different workers a day |
| Submit a report | 5 a day |
| Upload images | 40 a day |
| Change worker profile | 20 a day |
| Try a coupon | 10 an hour |
| Create a payment order | 10 an hour |
| Create a support ticket | 5 a day |

Stored in configuration and reviewed after the pilot. New accounts get half the enquiry and contact limits for 24 hours.

### Duplicate enquiries

Three protections work together: the button is disabled after a tap, a request key returns the first result if the request is repeated, and a lock allows one open enquiry for the same customer, worker and service.

### Spam and fraud signals

Many enquiries cancelled quickly, the same customer and worker completing many jobs, several accounts on one device, or repeated text. These create a staff review item. They do not block anyone automatically in the pilot.

## 9. Payment security

- Razorpay secret and webhook secret are in Secret Manager. Only payment functions can read them.
- The website contains only the public key ID.
- The price always comes from the backend.
- Paid benefits begin only after a verified captured payment.
- Test keys are used only on the local emulator and before payments launch. They are replaced by live keys at launch.
- Full design: `RAZORPAY_PAYMENT_ARCHITECTURE.md`.

## 10. Audit log

**Recorded:** verification decisions, suspension, bans, review removal, dispute results, refunds, plan grants, plan and configuration changes, catalogue changes, staff changes, exports, broadcasts, pay links, and opening a customer's private contact details.

The entry is written in the same transaction as the action. If the entry fails, the action fails. Actions at Razorpay cannot share a transaction, so the request is logged first and the result afterwards.

## 11. Backup and recovery

| Item | Method | Aim |
|---|---|---|
| Firestore | Scheduled backups, daily (7 days) and weekly (8 weeks) | Lose at most 24 hours |
| Firestore, recent mistakes | Point-in-time recovery, turned on from Release 2 because it adds cost | Lose minutes |
| Storage | Soft delete for 7 days, versioning for final images | Restore deleted files |
| Audit log | Weekly export to a locked bucket | Tamper evidence |
| Rules, indexes, functions | Git | Redeploy |
| Payments | Razorpay is a second source | Rebuild through reconciliation |

Target time to restore: 8 hours. **Practise a restore into a temporary database before launch and every 3 months.** A backup that has never been restored cannot be trusted.

## 12. Operations

- Production access for named people only, with a second factor on Google accounts.
- Deployment through continuous integration without downloadable service account keys where possible.
- Separate service accounts for payment and general functions.
- Maps keys restricted by app signature, website and API.
- Dependency and secret scanning on every change.
- App Check runs in monitoring mode for one week and is then enforced.

**Admin portal (Next.js, static build)**
- The code is public to anyone who finds the address. It contains no secrets and no private data.
- A content security policy limits scripts and connections to the portal, Google and Firebase. The portal cannot be shown inside another site.
- Text written by users is always shown as text, never as HTML.
- App Check uses reCAPTCHA Enterprise for web.
- npm packages are locked, scanned and kept few, because a harmful package would run with a staff member's access.

**Alerts:** function errors above 2%, webhook signature failures, unusual SMS volume, a scheduled job that did not run, budget thresholds, new staff accounts, and refunds above ₹1,000 in a day.

**Incident steps:** contain (disable the account, key or feature), preserve logs, assess who is affected, inform users and authorities as the law requires, fix, and write a short review. Name one responsible person before launch.

## 13. Security tests that must pass before the pilot

1. A guest cannot read an unlisted worker, any phone number or any user record.
2. A customer cannot read another customer's address, enquiry or booking.
3. A worker cannot write any protected field in section 5.
4. A worker cannot see a customer's contact details before accepting or after the visibility period.
5. A user cannot create or change a staff record or payment.
6. A moderator cannot read payments. A disabled staff member loses access.
7. A blocked or suspended user cannot create an enquiry.
8. Each function rejects missing login, wrong role, bad input and repeated requests.
9. Oversized, renamed or non-image files are rejected.
10. Location data is absent from processed photos.

**Where they are** (in `functions/test`; `bash scripts/test_backend.sh` runs all of them):

| Points | Test |
|---|---|
| 1 to 4 | `emulator/rules.emulator.test.ts`, with the real database rules |
| 5, 6 | the same file, "everything without a rule of its own" and "staff data". Payments do not exist yet and are closed for everybody |
| 5 to 8 | `unit/access.test.ts`: every function, every role. A new function must be added there |
| 8 | `unit/secure_call.test.ts` and `emulator/core.emulator.test.ts` for repeated and parallel requests |
| 9, 10 | `unit/workers.test.ts` and `unit/enquiries.test.ts` |
