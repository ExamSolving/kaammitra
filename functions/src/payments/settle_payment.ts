import type { Firestore } from "firebase-admin/firestore";
import { auditDocument } from "../core/audit.js";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import { indiaDate } from "../jobs/job_time.js";
import { configRef, entitlementRef } from "../plans/rights.js";
import { entitlementOf, graceEnd, moveScheduled, quotePurchase, readPeriods } from "../subscriptions/periods.js";
import { loadPlaces, syncWorker } from "../workers/worker_listing.js";
import { RazorpayError, type Razorpay, type RazorpayPayment } from "./razorpay.js";

type Data = Record<string, unknown>;

/** What a page may say. `pending` is never shown as a failure. */
export type PaymentState = "paid" | "pending" | "failed" | "review";

export const stateOf = (payment: Data): PaymentState =>
  payment["fulfilledAt"]
    ? "paid"
    : payment["status"] === "needs_review"
      ? "review"
      : payment["status"] === "failed"
        ? "failed"
        : "pending";

/** India's financial year: April 2027 to March 2028 is "2027-28". */
export function financialYear(time: Date): string {
  const [year, month] = indiaDate(time).split("-").map(Number) as [number, number];
  const first = month >= 4 ? year : year - 1;
  return `${first}-${String((first + 1) % 100).padStart(2, "0")}`;
}

/**
 * Writes one payment, as Razorpay itself reports it, into our records. The
 * only place that gives a paid plan. Safe to repeat and in any order: a plan
 * starts only while `fulfilledAt` is empty, and a late failure changes nothing.
 */
export async function settlePayment(
  db: Firestore,
  paymentId: string,
  reported: RazorpayPayment,
  now: Date,
): Promise<PaymentState> {
  let activated: string | null = null;
  const state = await db.runTransaction(async (tx): Promise<PaymentState> => {
    activated = null;
    const ref = db.doc(`payments/${paymentId}`);
    const payment = (await tx.get(ref)).data();
    if (!payment) {
      throw new Error("The payment record is missing.");
    }
    const review = (reason: string, changes: Data = {}): PaymentState => {
      tx.update(ref, { needsReview: true, reviewReason: reason, ...changes, updatedAt: now });
      return stateOf({ ...payment, ...changes });
    };

    if (payment["fulfilledAt"]) {
      const others = (payment["duplicatePaymentIds"] ?? []) as string[];
      return reported.status === "captured" &&
        reported.id !== payment["razorpayPaymentId"] &&
        !others.includes(reported.id)
        ? review("paid_twice", { duplicatePaymentIds: [...others, reported.id] })
        : "paid";
    }
    if (payment["status"] === "needs_review") {
      return "review";
    }
    if (reported.order_id !== payment["razorpayOrderId"]) {
      // Somebody sent the ID of another payment. Our own order is untouched.
      return stateOf(payment);
    }
    if (reported.status === "failed") {
      const changes = {
        status: "failed",
        failure: { code: reported.error_code ?? "UNKNOWN", reason: reported.error_reason ?? null },
      };
      tx.update(ref, { ...changes, updatedAt: now });
      return stateOf({ ...payment, ...changes });
    }
    if (reported.status !== "captured") {
      // Also when the money went straight back, for example because it was late.
      return stateOf({ ...payment, status: "created" });
    }

    const paid = { status: "needs_review", isOpen: false, razorpayPaymentId: reported.id, method: reported.method };
    if (reported.amount !== payment["amountPaise"] || reported.currency !== payment["currency"]) {
      return review("wrong_amount", { ...paid, capturedPaise: reported.amount });
    }
    const uid = String(payment["workerId"]);
    const { planId } = payment["productRef"] as { planId: string };
    const plan = payment["plan"] as { tier: string; name: Data; durationDays: number; limits: Data };
    const worker = (await tx.get(db.doc(`workers/${uid}`))).data();
    const user = (await tx.get(db.doc(`users/${uid}`))).data();
    const plans = (await tx.get(configRef(db))).data()?.["plans"] as Data | undefined;
    const periods = await readPeriods({ db, tx }, uid, now);
    const year = financialYear(now);
    const counterRef = db.doc(`counters/receipt_${year.replace("-", "_")}`);
    const receipt = Number((await tx.get(counterRef)).data()?.["value"] ?? 0) + 1;
    if (!worker || !user) {
      return review("no_worker", paid);
    }
    const pricePaise = Number(payment["amountPaise"]);
    const quote = quotePurchase(periods, { ...plan, pricePaise }, { plans, createdAt: worker["createdAt"] }, now);
    if (!quote) {
      return review("other_plan", paid);
    }

    const subscriptionId = `sub_${paymentId}`;
    const isLater = quote.kind === "later";
    const receiptNumber = `KM/${year}/${String(receipt).padStart(6, "0")}`;
    tx.update(ref, {
      ...paid,
      status: "captured",
      failure: null,
      fulfilledAt: now,
      subscriptionId,
      receiptNumber,
      updatedAt: now,
    });
    tx.set(counterRef, { value: receipt });
    const period = {
      workerId: uid,
      planId,
      tier: plan.tier,
      name: plan.name,
      limitsSnapshot: plan.limits,
      status: isLater ? "scheduled" : "active",
      ...quote,
      graceEndsAt: graceEnd(quote.endsAt),
      paymentId,
      source: "payment",
      replacedBy: null,
      pausedAt: null,
      remindersSent: [],
      createdAt: now,
      updatedAt: now,
      schemaVersion: 1,
    };
    tx.create(db.doc(`subscriptions/${subscriptionId}`), period);
    if (!isLater) {
      if (periods.current) {
        tx.update(db.doc(`subscriptions/${periods.current.id}`), {
          status: "replaced",
          replacedBy: subscriptionId,
          updatedAt: now,
        });
      }
      tx.set(entitlementRef(db, uid), entitlementOf(subscriptionId, period, plan.name, now));
      moveScheduled({ db, tx }, periods.scheduled, quote.endsAt, now);
    }
    if (payment["linkId"]) {
      tx.update(db.doc(`pay_links/${String(payment["linkId"])}`), { usedAt: now });
    }
    const message: NotificationInput = {
      uid,
      type: isLater ? "plan_next" : "plan_started",
      target: { kind: "own_plan", id: uid },
      state: paymentId,
    };
    tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
    tx.create(db.collection("audit_logs").doc(), {
      ...auditDocument(
        {
          action: "payment.captured",
          targetType: "payments",
          targetId: paymentId,
          reason: receiptNumber,
          after: { workerId: uid, planId, amountPaise: pricePaise, kind: quote.kind },
        },
        { uid: "system", displayName: "KaamMitra", role: "super_admin", status: "active", zoneIds: [] },
        paymentId,
        now,
      ),
      actorRole: "system",
    });
    activated = isLater ? null : uid;
    return "paid";
  });

  if (activated) {
    // Search and photos. If it fails, the hourly job and every change repeat it.
    await syncWorker(db, activated, await loadPlaces(db), now);
  }
  return state;
}

/** Tries once to take an approved payment, whatever the dashboard is set to. */
async function captured(razorpay: Razorpay, payment: RazorpayPayment, amountPaise: number): Promise<RazorpayPayment> {
  if (payment.status !== "authorized" || payment.amount !== amountPaise || payment.currency !== "INR") {
    return payment;
  }
  try {
    return await razorpay.capture(payment.id, amountPaise);
  } catch (error) {
    if (error instanceof RazorpayError && error.status === 400) {
      // Razorpay or another call was faster.
      return razorpay.payment(payment.id);
    }
    throw error;
  }
}

/**
 * Asks Razorpay what happened with an order and saves the answer. The browser,
 * the webhook, staff and the hourly job all end here, so all get one result.
 */
export async function checkPayment(
  { db, razorpay }: { db: Firestore; razorpay: Razorpay },
  paymentId: string,
  now: Date,
): Promise<{ state: PaymentState; payment: Data }> {
  const ref = db.doc(`payments/${paymentId}`);
  const payment = (await ref.get()).data();
  if (!payment) {
    throw new Error("The payment record is missing.");
  }
  const orderId = payment["razorpayOrderId"];
  if (typeof orderId === "string") {
    const all = await razorpay.paymentsOf(orderId);
    // Paid ones first. Then the newest attempt, which Razorpay lists first.
    const rank = { captured: 0, authorized: 1, created: 2, refunded: 2, failed: 3 };
    const sorted = [...all].sort((a, b) => rank[a.status] - rank[b.status]);
    const paid = sorted.filter(({ status }) => status === "captured" || status === "authorized");
    for (const item of paid.length > 0 ? paid : sorted.slice(0, 1)) {
      await settlePayment(db, paymentId, await captured(razorpay, item, Number(payment["amountPaise"])), now);
    }
  }
  const saved = (await ref.get()).data() ?? payment;
  return { state: stateOf(saved), payment: saved };
}
