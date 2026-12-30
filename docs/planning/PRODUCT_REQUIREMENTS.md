# KaamMitra: Product Requirements

**Status:** Draft for approval · **Date:** 23 December 2026 · **Document 1 of 10**

Tagline: *Your Local Worker, Just One Tap Away.*
Launch: Padrauna, Kushinagar, Uttar Pradesh.

---

## 1. Summary

KaamMitra helps a household or shop in Padrauna find a trustworthy electrician, plumber or mechanic nearby, contact them, and keep a record of the job. Workers get a public profile, a steady flow of enquiries and a reputation that follows them.

Four conclusions shape the whole plan:

1. **Paid plans should be sold on a website, not inside the Android app.** Google Play requires its own billing system for digital features and subscriptions sold in an app. A worker's paid visibility is most likely in that category. See section 9.
2. **The pilot should be free.** Workers will not pay for visibility on a platform with no customers. Payments are designed now and built after the pilot meets its targets.
3. **Supply quality matters more than features.** 60 checked, responsive workers beat 500 unverified listings. Field onboarding is part of the product.
4. **OTP messages will be the largest technology cost at launch**, ahead of database, storage and maps. The design asks for login only when it is needed.

## 2. Problem and users

| User | Situation today | What they need |
|---|---|---|
| Household customer | Asks neighbours or walks to the bazaar; no idea of price or reliability | A nearby, checked worker who answers |
| Shop or small office | Loses trade while a fan, AC or shutter is broken | Fast response and a repeatable contact |
| Independent worker | Depends on word of mouth; idle days between jobs | More local enquiries at low cost |
| Worker with a small shop | Already has some customers, wants a wider area | Visibility, proof of quality, analytics |
| KaamMitra staff | No system | Verification, dispute handling, clear records |

**Design assumptions to test in the pilot:** many workers use shared or low-storage Android phones, prefer Hindi, respond to calls faster than to app notifications, and may read little text. The interface is therefore Hindi-ready from day one, icon-led and light on typing.

## 3. Goals and measures

| Goal | Measure | Pilot target (proposed) |
|---|---|---|
| Customers find someone | Searches that return at least 3 workers | 80% |
| Workers respond | Enquiries answered within 2 hours, 8 am to 8 pm | 70% |
| Work gets done | Accepted enquiries that reach a completed booking | 50% |
| Trust | Average published rating; complaints per 100 bookings | 4.2 or above; under 5 |
| Repeat use | Customers who return within 60 days | 25% |
| Willingness to pay | Active workers who say they would pay ₹99 or more | 20% of those interviewed |

These are proposed targets, not benchmarks. The pilot will show whether they are realistic.

**Gate for turning on payments:** at least 60 listed workers, 200 completed bookings in total, and 70% of enquiries answered within 2 hours for four consecutive weeks.

## 4. Scope

### Release 1: Pilot MVP (free for everyone)

Phone login, customer and worker modes, categories and localities, search, worker profiles with portfolio, call and WhatsApp, enquiries, bookings, reviews, notifications, reports and support, account deletion, verification by staff, and an admin web app.

### Release 2: Monetisation

Plans and entitlements, Razorpay on the website, renewals and grace periods, refunds, reconciliation, featured listings, coupons, referrals and worker analytics.

### Later

Auto-renewal, one enquiry to several workers, lead charges, in-app chat, more languages, more districts, iOS, separate worker app.

### Out of scope

- Holding or transferring money between customer and worker. The customer pays the worker directly in cash or by UPI. This avoids escrow, payouts and the regulatory work that comes with them.
- Guaranteeing workmanship or insurance.
- Hiring workers as employees or setting their prices.

The full list with phases is in `COMPLETE_FEATURE_LIST.md`.

## 5. Gaps found in the original brief

| Gap | Why it matters | Resolution | Phase |
|---|---|---|---|
| Account deletion | Google Play requires it in the app and through a web link | Added, with a 7-day cooling-off period | R1 |
| Consent and privacy notices | Core duties under India's data protection rules start in May 2027 | Versioned consent records, plain-language Hindi and English notice | R1 |
| Blocking a user | Reports alone do not stop harassment | Customer and worker can block each other | R1 |
| Worker reports a customer | The brief covers only one direction | Reports work both ways | R1 |
| Enquiry expiry | Unanswered enquiries leave customers waiting | Expires after 12 working hours; staff see unanswered ones sooner | R1 |
| No-show and dispute states | Bookings do not only complete or cancel | Added to the booking lifecycle | R1 |
| Missed notifications | Many budget phones restrict background apps | Staff queue for unanswered enquiries, followed up by phone | R1 |
| Browsing without login | Saves OTP cost and removes friction | Login asked only at first contact or enquiry | R1 |
| Assisted onboarding | Many workers will need help with a profile | Staff can create a draft that the worker confirms by OTP | R1 |
| Fake reviews | Reputation is the main asset | Only completed bookings can be reviewed, once | R1 |
| Minors | Consent rules for children are strict | Service limited to adults aged 18 and over | R1 |
| Forced update | Old versions may break or be unsafe | Minimum supported version in remote configuration | R1 |
| Invoices for paid plans | Workers and accountant need records | Receipt per payment; tax invoice if registered for GST | R2 |
| Price transparency | Main cause of local disputes | Visit charge and starting price shown, marked as estimates | R1 |
| Emergency jobs | Power cuts and leaks need speed | "Urgent" flag in R1, faster routing later | R1 / Later |

## 6. Business rules

**Enquiries**
- An enquiry goes to one chosen worker in Release 1.
- A customer can have one open enquiry per worker and service, 5 open in total, and create 10 per day.
- The worker accepts or declines. Accepting creates a booking automatically.
- An unanswered enquiry expires after 12 hours counted between 7 am and 9 pm. The app then suggests other workers.

**Contact**
- Signed-in customers can call or WhatsApp a listed worker directly. Each contact is recorded so that spam and response can be measured.
- The worker sees the customer's phone number and full address only after accepting. Before that they see locality and job details.

**Bookings**
- The worker marks a job done. The customer confirms, or it completes automatically after 72 hours without a dispute.
- Either side can cancel with a reason before work starts. Repeated late cancellation lowers ranking and can trigger review by staff.

**Reviews**
- One review per completed booking, within 30 days. Editable once within 48 hours.
- Workers can reply once. Staff can remove reviews only for policy reasons, never because a worker pays.

**Trust**
- The verification badge is never sold. It reflects checks made by staff.
- Paid positions are labelled "Sponsored" in both languages.

## 7. Worker lifecycle

Two separate states keep the logic simple. `verificationStatus` records whether the profile has been checked. `accountStatus` records whether the account is in good standing. A worker appears in search only when verification is `approved` and the account is `active`.

```mermaid
stateDiagram-v2
    [*] --> draft
    draft --> submitted: worker submits
    submitted --> changes_requested: staff ask for fixes
    changes_requested --> submitted: worker resubmits
    submitted --> approved: checks pass
    submitted --> rejected: checks fail
    rejected --> submitted: re-apply after 30 days
```

```mermaid
stateDiagram-v2
    [*] --> active
    active --> paused: worker pauses listing
    paused --> active: worker resumes
    active --> suspended: staff action
    suspended --> active: reinstated
    suspended --> banned: serious or repeated breach
    active --> deleted: account deletion
    paused --> deleted: account deletion
```

**Onboarding steps:** phone OTP, name and photo, services, experience, starting price, home locality and radius, work photos, consent, submit. Progress is saved at every step.

**Approval checks:** phone reachable, face matches photo, identity document seen, address locality confirmed, two work photos or a reference. Target decision time: 2 working days.

**Suspension:** staff choose a reason, the listing disappears at once, open bookings are shown to staff for follow-up, and the worker is told why and how to appeal. Any paid period is paused while a suspension is under review, and unused days are restored if the worker is cleared.

**Reactivation:** the worker submits an appeal with a note. A different staff member from the one who suspended decides whenever the team has more than one. Banned accounts need Super Admin approval.

**Edits after approval:** changes to photo, name or services go back to staff as a pending change while the approved version stays live. Price, availability and description update immediately after automatic checks.

## 8. Roles

| Role | Can do | Cannot do |
|---|---|---|
| Customer | Search, contact, book, review, report | See private worker data; edit booking outcomes alone |
| Worker | Manage own profile, enquiries, bookings, plan | Change own verification, rank, rating or plan rights |
| Moderator | Review workers, reviews, reports, tickets | See payments; refund; manage staff or configuration |
| Admin | Everything operational, including refunds up to ₹500 | Manage staff, change plans, edit system configuration |
| Super Admin | Everything, including staff, plans, configuration, large refunds | Edit or delete audit logs |

One person can be both customer and worker with the same phone number and switch modes. Staff accounts are separate from customer and worker accounts. The exact permission matrix is in `FIREBASE_SECURITY_PLAN.md`.

### One app or two?

**Recommendation: one app now.** One download, one release process and one install campaign suit a small-town launch. Reconsider when two or more of these are true for three months:

- Worker features add more than about 30% to the app's download size.
- Worker and customer releases regularly block each other.
- More than 1,000 workers are active each week.
- Workers need background location or other permissions that customers should not be asked for.

The feature-first structure keeps worker and customer code apart, so a later split mainly means a second entry point.

## 9. Monetisation

### 9.1 The Google Play constraint

[Google's payments policy](https://support.google.com/googleplay/android-developer/answer/9858738) requires Play billing for in-app features, services and subscriptions, and excludes payments for physical goods and services. A plumber's visit is a physical service. A plumber's *higher ranking in our app* is most naturally read as a digital one. Google's published examples do not mention marketplace listing fees, so this is our interpretation, not a confirmed ruling.

| Option | How it works | Approximate cost on ₹199 | Assessment |
|---|---|---|---|
| **A. Website sales (recommended)** | App sells nothing. Workers buy on the KaamMitra website or through a pay link sent by staff | ₹4.70 (Razorpay 2% plus GST on the fee) | Lowest cost, simplest, suits assisted selling. The app may name the website but must not link to checkout |
| B. Alternative billing in India | Razorpay offered in the app next to Play billing | ₹26.59 (Google 11% plus Razorpay) | Allowed under [Google's India programme](https://support.google.com/googleplay/android-developer/answer/13306652), but needs both systems, enrolment, PCI DSS certification and reporting within 24 hours |
| C. Play billing only | Google handles payment | ₹29.85 (15%) | Easy checkout, but no Razorpay and a higher fee |

Option A relies on Google's [consumption-only rule](https://support.google.com/googleplay/android-developer/answer/10281818). It allows an app to unlock something bought elsewhere **only if nothing at all can be bought inside the app**. If KaamMitra later takes any payment in the app, this decision must be revisited.

### 9.2 Evaluation of the proposed prices

- **₹99 and ₹199 are plausible.** One extra job a month should cover either. Test this in interviews.
- **₹399 is hard to justify at launch.** A single operator in one town gains little beyond Professional. Hold it until shops with several workers ask for it.
- **Monthly payment creates churn and effort.** Offer 30-day and 90-day prepaid periods.
- **Revenue will be small at first.** 150 workers with 10% on the ₹199 plan brings ₹2,985 a month before fees. Treat Padrauna as proof of the model, not as a profitable town.

### 9.3 Plans

**Changed on 30 December 2026:** the limits below are replaced by `docs/decisions/0026-plans-in-the-app.md`.

| Entitlement | Free ₹0 | Starter ₹99 | Professional ₹199 | Business ₹399 (held) |
|---|---|---|---|---|
| Listing and enquiries | Yes | Yes | Yes | Yes |
| Services listed | 1 | 2 | 3 | 5 |
| Portfolio photos | 3 | 8 | 20 | 40 |
| Maximum service radius | 5 km | 10 km | 20 km | 35 km |
| Ranking boost (of 100 points) | 0 | 4 | 8 | 10 |
| Featured days per 30-day period | 0 | 0 | 2 | 5 |
| Analytics | None | Monthly summary | Detailed | Detailed |
| 90-day price (about 10% off) | – | ₹269 | ₹539 | ₹1,079 |

All limits are stored as configuration, so they can change without an app release. During the free pilot every worker has Professional limits, without the ranking boost or featured days.

**Free workers can always receive and accept enquiries.** Blocking them would hurt customers first.

### 9.4 Subscription rules

| Event | Rule |
|---|---|
| Activation | Only after the backend confirms a captured payment with Razorpay |
| Renewal | Prepaid. Reminders 7, 3 and 1 days before expiry. Early renewal adds to the end date |
| Upgrade | Immediate. Unused value converts to extra days on the new plan, rounded down |
| Downgrade | Starts when the current period ends |
| Grace period | 3 days with full benefits, then Free limits |
| Expiry | Nothing is deleted. Extra photos and services are hidden and return on renewal |
| Failed payment | No change to the plan. The worker can try again |
| Cancellation | The plan runs to the end of the paid period |
| Refund | Duplicate or faulty charges: always. Change of mind: within 48 hours if no featured days were used. Otherwise at staff discretion |

*Upgrade example:* 15 days left on Starter is worth 15 × ₹3.30 = ₹49.50. Professional costs ₹6.63 a day, so the worker gets 30 + 7 days.

**Featured listing:** proposed ₹49 for 7 days, one service in one zone, at most 3 featured workers per service and zone. Paid only, labelled "Sponsored", and never available to unverified workers.

**Lead charges:** not before there is evidence of lead quality. They need an agreed definition of a qualified lead, a dispute process and probably a prepaid wallet, which brings its own rules.

## 10. Risks

| Risk | Likelihood | Impact | Response |
|---|---|---|---|
| Too few customers for workers to stay | High | High | One town, a few categories, field marketing, free pilot |
| Workers do not answer | High | High | Staff follow-up queue, response rate in ranking, call-first design |
| Customers and workers bypass the app after first contact | Certain | Medium | Accepted. Revenue comes from visibility, not commission |
| Play Store rejects the payment approach | Medium | High | Option A; read the policy again before Release 2 |
| OTP cost or SMS fraud | Medium | Medium | Late login, India-only SMS, budget alerts |
| Safety incident at a customer's home | Low | Very high | Identity checks, reports, fast suspension, written incident process |
| Personal data leak | Low | Very high | Private data separated, minimal identity data, tested rules |
| One-person dependency | High | Medium | Documents, automated checks, no exotic technology |

## 11. Legal and compliance items

These need a lawyer or chartered accountant. They are flags, not legal advice.

- **Data protection:** the DPDP Rules were notified in November 2025, and [most duties for businesses begin on 13 May 2027](https://www.barandbench.com/law-firms/view-point/meity-notifies-final-digital-personal-data-protection-rules-2025). Build to that standard now.
- **Consumer and intermediary rules:** grievance contact, clear terms, and labelling of paid placement.
- **Tax:** GST registration, treatment of plan fees, and invoice format.
- **Identity documents:** whether and how any identity number may be recorded. The plan avoids storing copies.
- **Brand:** trademark and domain search for "KaamMitra" before design money is spent.

## 12. Decisions that need approval

| # | Decision | Recommendation | Needed before |
|---|---|---|---|
| D1 | Where paid plans are sold | **Used in M17, please confirm before M18:** Website and staff pay links; nothing sold in the app | M17 |
| D2 | When to start charging | After the pilot gate in section 3. Built and switched off; a Super Admin switches it on in the portal | M17 |
| D3 | Plans at monetisation launch | **Used in M17, please confirm before M18:** Free, ₹99 and ₹199; hold ₹399 | M17 |
| D4 | Billing style | **Used in M17, please confirm before M18:** Prepaid 30 and 90 days; auto-renewal later | M17 |
| D5 | OTP provider | Firebase for the pilot; compare Indian providers above 1,000 paid SMS a month | M03 |
| D6 | Identity checks | Staff see the document; no copy is stored | M07 |
| D7 | Direct call and WhatsApp | Allowed for signed-in customers before an enquiry | M09 |
| D8 | Web technology | **Decided 23 Dec 2026:** Next.js with TypeScript for the admin portal. Proposed: Next.js for the public website too, both as static builds on Firebase Hosting | M00 |
| D9 | Data region | Mumbai (`asia-south1`); cannot be changed later | M00 |
| D10 | Refund policy | As in section 9.4 | M19 |
| D11 | Business set-up | Registered entity; organisation Play Console account; GST advice | M16 |
| D12 | Launch coverage | 5 categories, about 25 localities, named field and support person | M04 |
| D13 | Name, domain and Android package ID | Clear the trademark first; the package ID is permanent once published | M00 |
| D14 | Monthly technology budget | ₹10,000 ceiling with alerts at 50%, 80% and 100% | M00 |

**Suggested launch categories (D12):** electrician, plumber, AC and appliance repair, two-wheeler mechanic, and mason or painter. Add others when at least 5 workers are ready in the category.
