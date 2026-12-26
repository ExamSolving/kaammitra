# KaamMitra: Testing and Release Plan

**Document 10 of 10**

---

## 1. Approach

Test most where a mistake hurts someone: private data, job states and money. Do not chase a single coverage number.

| Level | Covers | Runs |
|---|---|---|
| Unit | Rules, calculations, mapping, function logic | Every change |
| Widget | Mobile screens in each state and language | Every change |
| Web component | Admin and website components, forms and permissions | Every change |
| Contract | Dart and TypeScript read the same sample data | Every change |
| Browser | Admin and website journeys in Chrome, Edge and Firefox | Before merging a module |
| Security rules | Allowed and refused access | Every change |
| Function integration | Functions with emulated database and login | Every change |
| App integration | Complete journeys | Before merging a module and nightly |
| Real device | Push, camera, calls, battery limits, slow network | End of each module |
| Payment sandbox | Razorpay test mode | M18 to M21 and before any payment change |

**Coverage targets:** 90% or more for payment, subscription, permission and state-change code. 70% for other domain and application code. Screens are judged by journeys.

## 2. Unit tests

- Booking and enquiry changes for every role and state, both allowed and refused.
- Expiry counted only between 7 am and 9 pm, including month end.
- Plan dates, early renewal, grace, upgrade credit and downgrade.
- Money in paise, discounts, rounding and refund totals.
- Search keys, distance and ranking, including new workers.
- Phone, PIN code and text validation in Hindi and English.
- Mapping when database fields are missing or unknown.

## 3. Widget tests

- Each screen: loading, content, empty, error and offline.
- Hindi and English, 320 px width, 200% text size.
- Image comparison for shared components.
- Screen reader labels on icons, rating and status.
- Double tap on any send, accept or pay button.

**Admin portal and website:** component tests with Vitest and Testing Library; browser tests with Playwright. Cover the menu for each role, table filters and paging, the reason dialog, session end, and a direct visit to a page that the role may not use.

## 4. Integration journeys

1. Guest searches, opens a worker, logs in, returns to the same worker and sends an enquiry.
2. Worker registers, staff approve, worker appears in search.
3. Enquiry → accept → start → done → confirm → review.
4. Decline, expiry and alternative workers.
5. Cancel, no-show and dispute decided by staff.
6. Suspended worker disappears; appeal and return.
7. One person uses both modes.
8. Report, block and account deletion.
9. Network is lost during enquiry, upload and acceptance.

## 5. Emulator and security rules

- The local setup includes Authentication, Firestore, Storage, Functions and generated sample data.
- Each path in the security plan has at least one allowed and one refused test, for guest, owner, other user, worker, all three staff roles, disabled staff and suspended user.
- Tests check queries as well as single documents.
- The ten tests in `FIREBASE_SECURITY_PLAN.md` section 13 block a release if any fails.
- **Limits of the emulator:** it does not fully reproduce missing indexes, App Check, push delivery, quotas or speed. Test these on a real phone with test accounts.

## 6. Payment sandbox tests

| Case | Expected result |
|---|---|
| Successful UPI and card | Plan active once |
| Declined, then successful on the same order | Plan active once |
| Browser closed after payment | Webhook activates the plan |
| Webhook before browser result, and after | Same final result |
| Same webhook five times | One activation |
| Events in the wrong order | Correct final state |
| Wrong checkout signature | Rejected |
| Wrong webhook signature | Rejected; nothing stored |
| Changed amount or another order's payment | `needs_review`; no plan |
| Webhook unavailable | Hourly reconciliation activates the plan |
| Two tabs, double tap | One order |
| Late payment after our expiry | Accepted once |
| Full, partial, repeated and failed refunds | Correct totals and plan effect |
| Coupon: last use by two people | Only one succeeds |
| Last featured place by two people | Only one succeeds; other refunded or moved |
| Used, expired or revoked pay link | Rejected |
| Live key on the emulator, or test key after payments launch | Service refuses to start |

After sandbox tests, make one real low-value payment and refund in production before opening sales.

## 7. Performance and cost

Test phone: 3 GB of memory, Android 10 or similar, on a slow 4G connection. Confirm the minimum Android version from phones actually used in Padrauna.

| Measure | Target |
|---|---|
| First open to usable home | Under 4 seconds |
| Later open | Under 2 seconds |
| Search results | Under 2 seconds |
| Send an enquiry | Under 3 seconds; up to 6 on first call |
| Slow frames while scrolling | Under 1% |
| Download size | Under 30 MB |
| Reads in a normal session | 40 or fewer |
| Sessions without a crash | 99.5% or more |

These are design targets to measure in M09 and M16. Before launch, run a load test at 5 times the expected pilot traffic, and compare the measured cost with the estimate.

## 8. Usability and field tests

- 5 customers and 5 workers from Padrauna test the prototype, and again at milestone C.
- Include people who prefer Hindi, people over 50, and low-cost phones.
- Observe without helping. Fix anything that stops 2 or more people.
- Test notifications on at least three phone brands common in the area.

## 9. Monitoring

| Area | Tool | Alert |
|---|---|---|
| Crashes | Crashlytics | Crash-free sessions under 99% |
| Speed | Performance Monitoring | Start-up or enquiry 50% slower |
| Functions | Cloud Monitoring | Errors above 2% for 10 minutes |
| Scheduled jobs | Success record | A run is missed |
| OTP | Daily count | Sent more than 3 times completed |
| Payments | Reconciliation | Any unexplained difference |
| Cost | Budget alerts | 50%, 80%, 100% |
| Operations | Admin overview | Enquiries unanswered for 30 minutes |

**Analytics events** (not in the first release, see decision 0016)**:** `search_performed`, `worker_viewed`, `contact_tapped`, `enquiry_started`, `enquiry_sent`, `enquiry_answered`, `booking_completed`, `review_submitted`, `onboarding_step`, `onboarding_submitted`. Properties contain service and zone only, never names, phone numbers, addresses or free text.

## 10. Environments and configuration

| Item | Local emulator | Production |
|---|---|---|
| Firebase | Runs on the developer's computer | One project |
| App ID | Same | Final ID, permanent |
| Razorpay | Test mode | Test mode until payments launch, then live |
| App Check | Off | Enforced |
| Data | Generated | Test data until launch, then real |
| Deployment | None | Manual approval and version tag |

**Order of deployment:** indexes, rules, functions, website and admin, then mobile app. Wait until indexes are ready. Never copy real user data to the emulator.

## 11. Android signing

- Use Play App Signing. Google holds the signing key and we hold a separate upload key.
- Keep the upload key and password in a password manager, with a second secure copy that a second trusted person can reach.
- Never store keys in Git.
- Register both upload and Play signing fingerprints in Firebase and the Maps key restrictions. **Missing the Play fingerprint is a common reason why login or maps fail only in the store version.**
- Increase the version code for each upload. Keep symbol files so that crash reports are readable.

## 12. Google Play preparation

**Account**
- An organisation account is recommended (decision D11).
- A personal account created after 13 November 2023 must run a [closed test with at least 12 testers for 14 continuous days](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) before applying for production.
- Even with an organisation account, run a two-week closed test with local people.

**Technical**
- New apps must [target Android 16 (API level 36)](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB_ALL) since 31 August 2026. Check again before release because the level usually rises every year.
- Upload an Android App Bundle.

**Policy**
- [Account deletion](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en-GB) in the app and through a web link.
- Accurate Data safety form, including data used by Firebase, Maps and other packages.
- Privacy policy in Hindi and English.
- Reporting and blocking, because users can post reviews and photos.
- Clear reason for location; no background location.
- Test login for Google's reviewers with sample data and written steps.
- Release 2: read the payments policy again and check that the app contains no checkout or link to checkout.

**Store listing**
- Hindi and English text, screenshots from the real app, icon and feature image.
- No claim such as "best" or "number one". Do not suggest that all workers are guaranteed.

## 13. Pilot rollout

| Step | People | Move forward when |
|---|---|---|
| 1. Team | 5–10 | All journeys work on real phones |
| 2. Closed test | 12–30 local people, 14 days or more | No critical defects; feedback handled |
| 3. Worker onboarding | 60 or more checked workers | At least 5 in each launch category |
| 4. Soft launch | One part of Padrauna | 70% of enquiries answered in 2 hours |
| 5. Town launch | All launch localities | Stable for 2 weeks |

Use staged release percentages for later updates. With a small number of users, percentages show little, so watch crashes and support calls closely.

## 14. Release checklist

The list in use is `docs/GO_LIVE_CHECKLIST.md`. It contains these points in working order.

**Product**
- [ ] All R1 modules accepted
- [ ] Hindi reviewed by a native speaker
- [ ] Localities and categories confirmed in the field
- [ ] 60 workers checked

**Security**
- [ ] All rule and function tests pass
- [ ] App Check enforced
- [ ] Staff second factor enabled; unused accounts removed
- [ ] Secrets checked; Maps key restricted
- [ ] Backup restored successfully into a temporary database
- [ ] Incident person named and steps practised

**Quality**
- [ ] No critical or high-severity defects
- [ ] Performance targets measured on a low-cost phone
- [ ] Crash report and every alert tested
- [ ] Upgrade from the previous version tested

**Legal and store**
- [ ] Terms, privacy, grievance contact and community rules live
- [ ] Data safety form complete
- [ ] Deletion works in the app and on the website
- [ ] Reviewer login works
- [ ] Lawyer's comments handled

**Operations**
- [ ] Support phone and hours decided
- [ ] Staff trained on verification, follow-up, complaints and suspension
- [ ] Budget alerts reach two people
- [ ] Rollback steps practised

**Release 2, before accepting money**
- [ ] Two weeks of test-mode reconciliation without unexplained difference
- [ ] Real payment and refund completed
- [ ] Refund policy, receipts and tax treatment approved
- [ ] Google Play policy checked again

## 15. If something goes wrong

| Problem | First action |
|---|---|
| Faulty app version | Stop the rollout, release a fix with a higher version; use the feature switch if possible |
| Faulty function | Redeploy the previous version |
| Faulty rule | Redeploy the previous rules; if data may be exposed, block access first |
| Damaged data | Stop writes, restore a copy to a new database, compare, then repair |
| Payment problem | Turn off new purchases, keep the webhook running, reconcile |
| Data leak | Contain, preserve evidence, follow the incident steps |

Android users cannot be moved back to an older version. Feature switches and compatible database changes are therefore the real protection.

**Severity:** *critical* means safety, private data, money or no one can use the app: act immediately. *High* means a main journey is broken: fix the same day. *Medium* has a workaround: next release. *Low* is cosmetic.

## 16. After launch

- Weeks 1–2: daily review of crashes, unanswered enquiries, complaints and cost.
- Weekly: ask 5 customers and 5 workers for feedback.
- Monthly: update packages, review access, check cost per completed booking.
- Every 3 months: practise a restore, review rules and store policies.
