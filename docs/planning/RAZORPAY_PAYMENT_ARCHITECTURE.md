# KaamMitra: Razorpay Payment Architecture

**Document 7 of 10** · Built in Release 2 (modules M17 to M21). Nothing here is needed for the free pilot.

---

## 1. Decisions

| Decision | Choice | Reason |
|---|---|---|
| Where payment happens | KaamMitra website, not the app | Google Play rules; see `PRODUCT_REQUIREMENTS.md` section 9.1 (decision D1) |
| Billing style | Prepaid periods of 30 or 90 days | Works with every UPI app, no mandate problems, easy to explain |
| Razorpay product | Orders API with Standard Checkout | One order for each purchase |
| Capture | Automatic | A payment left uncaptured is refunded and never reaches us |
| Proof of payment | Captured status confirmed by our backend with Razorpay | The browser can be manipulated |
| Customer-to-worker payments | Outside KaamMitra | No handling of other people's money |

**Auto-renewal later.** Razorpay Subscriptions [supports cards, UPI Autopay and eMandate](https://razorpay.com/docs/payments/subscriptions/supported-payment-methods). Add it when renewal data shows that workers forget rather than choose to leave. It has its own events and mandate states, so it is a separate piece of work.

## 2. Purchase routes

| Route | Steps |
|---|---|
| Worker buys alone | Opens the website, logs in by OTP, chooses a plan, pays |
| Staff-assisted | Staff create a link with `issuePayLink`, send it by WhatsApp or show a QR code, worker pays without another OTP |

With a pay link, the link's secret token replaces the login for `createPurchaseOrder` and `confirmPayment`. It works only for the worker and product fixed when the link was created. App Check and rate limits still apply.

The app shows current plan, expiry and usage. It can state that plans are managed on the KaamMitra website, but contains no checkout, price button or link to checkout.

## 3. Complete payment flow

```mermaid
sequenceDiagram
  participant W as Worker's browser
  participant B as KaamMitra backend
  participant D as Firestore
  participant R as Razorpay
  W->>B: createPurchaseOrder (plan ID, coupon, request key)
  B->>D: check worker, plan, coupon, open orders
  B->>R: create order (amount from backend)
  R-->>B: order ID
  B->>D: save payment as created
  B-->>W: order ID, amount, public key ID
  W->>R: pay in Razorpay checkout
  par Browser result
    R-->>W: payment ID, order ID, signature
    W->>B: confirmPayment
    B->>B: verify signature
    B->>R: fetch payment
  and Webhook
    R->>B: razorpayWebhook (signed)
    B->>B: verify signature on original body
    B->>D: store event by event ID
    B->>R: processPaymentEvent fetches payment
  end
  B->>D: fulfil once: payment, subscription, entitlement
  B-->>W: plan active
```

### Step by step

1. **Choose.** The page sends a plan ID and optional coupon. It never sends a price.
2. **Create order.** `createPurchaseOrder` checks the account, plan, coupon and limits. It saves a payment record, creates a Razorpay order with our payment ID as receipt, and returns the order ID.
3. **Pay.** Razorpay's checkout handles UPI, card and bank steps. KaamMitra never sees card or bank details.
4. **Browser result.** Razorpay returns a payment ID, order ID and signature. The page sends them to `confirmPayment`.
5. **Verify.** The backend recalculates the signature using the **order ID saved in our database**, not the one sent by the browser. It then fetches the payment from Razorpay.
6. **Webhook.** Razorpay also notifies the backend directly. This works even if the worker closes the browser.
7. **Fulfil.** Whichever arrives first activates the plan. The other finds the work already done.
8. **Show result.** The page reads the backend's status. If it is not yet confirmed, it shows "Payment is being checked" and never "Failed".

## 4. When a paid benefit is allowed

All conditions must be true, using data fetched from Razorpay:

- The order ID matches our payment record.
- The payment status is `captured`.
- The amount equals `amountPaise` and the currency is `INR`.
- `fulfilledAt` is empty.

Then **one Firestore transaction**:

1. Sets the payment to `captured` with `fulfilledAt`, payment ID and method.
2. Creates `subscriptions/sub_{paymentId}` or activates the featured slot.
3. Updates `workers/{uid}/private/entitlement`.
4. Marks the coupon as used.
5. Assigns the receipt number.
6. Creates the notification and an audit entry.

If the transaction is attempted twice, the second attempt sees `fulfilledAt` and stops. If the amount does not match, the status becomes `needs_review` and nothing is activated.

## 5. Signatures

| Check | Protects | Secret used |
|---|---|---|
| Checkout signature | Result returned through the browser | API key secret |
| Webhook signature | Message sent to our server | Separate webhook secret |

Both use HMAC-SHA256. [Razorpay's guide](https://razorpay.com/docs/webhooks/validate-test) requires the webhook check to use the **original request body**. Parsing and rebuilding the JSON first can break a valid signature. Comparison uses a constant-time function.

A valid signature shows that a message is genuine. It does not show that the payment was captured for the right amount, so the checks in section 4 still apply.

## 6. Webhooks

**Events used:** `order.paid`, `payment.captured`, `payment.failed`, `refund.processed`, `refund.failed`, and dispute events. Confirm names in the Razorpay dashboard during M18.

**Handling**
1. Accept only POST requests with a signature.
2. Verify against the original body.
3. Store the event using `x-razorpay-event-id` as the document ID. If it exists, reply with success.
4. Reply quickly. Processing happens separately in `processPaymentEvent`.
5. Processing can be retried safely. After 5 failed attempts it alerts staff.

Razorpay [delivers events at least once and possibly out of order](https://razorpay.com/docs/webhooks/best-practices). It [retries failures for 24 hours](https://razorpay.com/docs/webhooks/best-practices?preferred-country=IN). Processing therefore checks the current payment at Razorpay and never assumes order. A late `payment.failed` cannot undo a captured payment, because one order may have a failed attempt followed by a successful one.

**Changing the webhook secret:** support the old and new secret together for a short time so that no event is lost.

## 7. Preventing duplicates

| Situation | Protection |
|---|---|
| Worker taps "Pay" twice | Same request key returns the same order |
| Worker opens two tabs | An unpaid order for the same product is reused for 30 minutes |
| Browser result and webhook arrive together | One transaction and `fulfilledAt` |
| Same webhook twice | Event ID is the document ID |
| Order creation times out | Payment record is saved first; a retry looks up the order by receipt before creating another |
| Refund button pressed twice | One refund record per request, and Razorpay's refund idempotency header |
| Two captured payments for one purchase | The second goes to `needs_review` and is refunded |

A Razorpay order [accepts no further payments after it is paid](https://razorpay.com/docs/payments/magic-checkout/flutter-integration?preferred-country=IN). This protects one order, but not a worker who creates two orders, so our own checks are also needed.

## 8. Payment states

```mermaid
stateDiagram-v2
    [*] --> created
    created --> authorized: bank approved
    created --> captured: confirmed
    authorized --> captured: confirmed
    created --> failed: attempt failed
    failed --> captured: later attempt succeeded
    created --> expired: 30 minutes, nothing paid
    expired --> captured: late payment confirmed
    captured --> refund_pending
    refund_pending --> partially_refunded
    refund_pending --> refunded
    refund_pending --> needs_review: refund failed
    created --> needs_review: amount or order mismatch
```

`failed` describes the latest attempt. The worker can try again with the same order until it expires. `expired` is only our label and a late payment is still accepted. If the product is no longer available, such as a featured place that has been filled, the payment is refunded or moved to the next free date with the worker's agreement.

## 9. Subscription handling

`workers/{uid}/private/entitlement` is the only place that other parts of the system check for plan rights.

| Case | Action |
|---|---|
| First purchase | Starts now and ends after 30 or 90 days |
| Early renewal, same plan | New period starts when the current one ends |
| Renewal during grace | New period starts from the original end date |
| Purchase after expiry | Starts now |
| Upgrade | Starts now; unused value becomes extra days |
| Downgrade | Saved as `scheduled` for the end of the current period |
| Expiry | `runSubscriptionLifecycle` moves `active` → `grace` → `expired` and restores Free limits |

**If the hourly job is late:** functions compare the current time with `validUntil` and `graceUntil`. A plan can never continue only because a job failed.

**After expiry:** extra photos are hidden, starting with the oldest. The worker's primary service stays active and other services are hidden. Radius returns to 5 km. Everything returns on renewal.

## 10. Failures

| Failure | What the worker sees | What happens |
|---|---|---|
| Payment declined | Reason in simple language and "Try again" | Status `failed` |
| Browser closed after payment | Plan is active on return | Webhook completes it |
| Money deducted, payment not successful | "Payment is being checked. Do not pay again" | Reconciliation checks. Time for a bank reversal depends on the bank |
| Razorpay unavailable | "Try again later" | No plan change; alert |
| Webhook delayed | Usually nothing | `confirmPayment` or reconciliation completes it |
| Backend error after capture | "Being checked" | Safe retry; alert after 5 attempts |

## 11. Refunds

1. Staff open the payment, choose full or partial, and enter a reason.
2. The backend checks the role limit and that total refunds do not exceed the payment.
3. The refund record is saved as `refund_pending`, and then the request goes to Razorpay.
4. The final status comes from the webhook or reconciliation, not from the first response.

| Refund | Effect on the plan |
|---|---|
| Full, within 48 hours | Ends now; previous unexpired period is restored |
| Duplicate payment | No effect on the valid plan |
| Partial or goodwill | Staff choose whether to shorten the plan |

Tell workers that the money returns to the original payment method and that timing depends on their bank. Razorpay's own fee may not be returned; confirm this in the account terms.

**Disputes and chargebacks:** alert staff, record the reply deadline from Razorpay, and collect the order, receipt, activation time and use of the plan. Do not remove the plan until there is a decision.

## 12. Reconciliation

| Check | How often | Finds |
|---|---|---|
| Open payments older than 10 minutes | Hourly | Missed webhook or browser result |
| All captured payments of the previous day, compared both ways | Daily | Missing, extra or different amounts |
| Pending refunds | Daily | Refunds with no final result |
| Entitlements compared with subscriptions | Daily | Plan without a valid source |
| Settlements compared with the bank | Weekly, by staff | Fees and payout differences |

Clear cases are fixed automatically using the same steps as section 4. Unclear cases go to a staff list with a suggested action. Each run saves its result, and an alert fires if a run is missed.

## 13. Coupons and featured purchases

- A coupon use is reserved with the order and released if the order expires.
- A featured place is held for 15 minutes when the order is created. Capacity is checked in a transaction.
- Both follow the same order, verification and fulfilment path. There is no separate shortcut.

## 14. Cost per sale

Razorpay lists a [2% platform fee plus 18% GST on that fee](https://razorpay.com/blog/razorpay-payment-gateway-pricing-explained/) for most domestic methods, so 2.36% in total. Confirm the rate in the signed account.

| Price | Fee | Received |
|---|---|---|
| ₹99 | ₹2.34 | ₹96.66 |
| ₹199 | ₹4.70 | ₹194.30 |
| ₹399 | ₹9.42 | ₹389.58 |
| ₹49 featured | ₹1.16 | ₹47.84 |

If KaamMitra registers for GST and prices include it, ₹199 contains ₹30.36 of GST (199 × 18 ÷ 118). An accountant should confirm whether prices include tax before the plans are published.

## 15. Security rules for payments

- Secret keys stay in Secret Manager and never in Flutter, the website, Git or logs.
- Test keys on the emulator and before payments launch. A start-up check stops a live key on the emulator, and a test key once payments are switched on.
- No client can write payment, subscription or entitlement data.
- Logs contain IDs and states, not contact details.
- Payment functions use their own service account.
- The checkout page loads only our own files and Razorpay's official script, enforced by a content security policy.

## 16. If the app must sell plans later

Alternative billing for India needs all of the following: enrolment in Play Console, Google Play billing beside Razorpay, Google's choice screen through its API, reporting within 24 hours, PCI DSS certification, and Google's reduced service fee. The same `payments` and entitlement design still works, with one more payment source. Estimate it as a separate module and read the policy again, because Google's fees and rules changed in several countries during 2026.

## 17. What the business needs before M18

- Registered business and bank account, with Razorpay verification completed.
- Terms, privacy, refund and contact pages live on the website.
- Decision on GST and receipt format.
- Person responsible for refunds and the weekly settlement check.
