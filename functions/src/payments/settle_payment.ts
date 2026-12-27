import type { Firestore } from "firebase-admin/firestore";
import { auditDocument } from "../core/audit.js";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import { indiaDate } from "../jobs/job_time.js";
import { PLAN_RULES } from "../plans/plan_rules.js";
import { configRef, entitlementRef } from "../plans/rights.js";
import { loadPlaces, syncWorker } from "../workers/worker_listing.js";
import { toMillis } from "../workers/worker_record.js";
import { RazorpayError, type Razorpay, type RazorpayPayment } from "./razorpay.js";

type Data = Record<string, unknown>;

const DAY = 24 * 60 * 60 * 1000;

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
 * When a period that is bought now ends. Days are never lost: a running period
 * of the same plan and the trial of the pilot are counted first.
 */
export function periodEnd(
  { plans, entitlement, tier, days }: { plans: Data | undefined; entitlement: Data | undefined; tier: unknown; days: number },
  now: Date,
  /** Workers from before the switch have a trial. */
  createdAt: unknown,
): Date {
  const isRunning = toMillis(entitlement?.["graceUntil"]) > now.getTime();
  // A renewal in the days of grace counts from the original end.
  const running = isRunning && entitlement?.["tier"] === tier ? toMillis(entitlement?.["validUntil"]) : 0;
  const trial =
    plans?.["isOn"] === true && toMillis(createdAt) < toMillis(plans["startedAt"]) ? toMillis(plans["trialUntil"]) : 0;
  const from = running > 0 ? Math.max(running, trial) : Math.max(now.getTime(), trial);
  return new Date(from + days * DAY);
}

/** A running paid plan of another kind. Module M19 combines them. */
export const isOtherPaidPlan = (entitlement: Data | undefined, tier: unknown, now: Date): boolean =>
  toMillis(entitlement?.["graceUntil"]) > now.getTime() &&
  entitlement?.["source"] === "payment" &&
  entitlement["tier"] !== tier;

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
      return stateOf({ ...payment, status: "created" });
    }

    const paid = { status: "needs_review", isOpen: false, razorpayPaymentId: reported.id, method: reported.method };
    if (reported.amount !== payment["amountPaise"] || reported.currency !== payment["currency"]) {
      return review("wrong_amount", paid);
    }
    const uid = String(payment["workerId"]);
    const { planId } = payment["productRef"] as { planId: string };
    const plan = payment["plan"] as { tier: string; name: Data; durationDays: number; limits: Data };
    const worker = (await tx.get(db.doc(`workers/${uid}`))).data();
    const user = (await tx.get(db.doc(`users/${uid}`))).data();
    const plans = (await tx.get(configRef(db))).data()?.["plans"] as Data | undefined;
    const entitlement = (await tx.get(entitlementRef(db, uid))).data();
    const year = financialYear(now);
    const counterRef = db.doc(`counters/receipt_${year.replace("-", "_")}`);
    const receipt = Number((await tx.get(counterRef)).data()?.["value"] ?? 0) + 1;
    if (!worker || !user) {
      return review("no_worker", paid);
    }
    if (isOtherPaidPlan(entitlement, plan.tier, now)) {
      return review("other_plan", paid);
    }

    const subscriptionId = `sub_${paymentId}`;
    const endsAt = periodEnd({ plans, entitlement, tier: plan.tier, days: plan.durationDays }, now, worker["createdAt"]);
    const graceEndsAt = new Date(endsAt.getTime() + PLAN_RULES.graceDays * DAY);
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
    if (toMillis(entitlement?.["graceUntil"]) > now.getTime()) {
      tx.update(db.doc(`subscriptions/${String(entitlement?.["subscriptionId"])}`), {
        status: "replaced",
        replacedBy: subscriptionId,
        updatedAt: now,
      });
    }
    tx.create(db.doc(`subscriptions/${subscriptionId}`), {
      workerId: uid,
      planId,
      tier: plan.tier,
      limitsSnapshot: plan.limits,
      status: "active",
      startsAt: now,
      endsAt,
      graceEndsAt,
      paymentId,
      source: "payment",
      creditDays: 0,
      replacedBy: null,
      pausedAt: null,
      remindersSent: [],
      createdAt: now,
      updatedAt: now,
      schemaVersion: 1,
    });
    tx.set(entitlementRef(db, uid), {
      planId,
      subscriptionId,
      tier: plan.tier,
      name: plan.name,
      limits: plan.limits,
      validUntil: endsAt,
      graceUntil: graceEndsAt,
      source: "payment",
      updatedAt: now,
      schemaVersion: 1,
    });
    if (payment["linkId"]) {
      tx.update(db.doc(`pay_links/${String(payment["linkId"])}`), { usedAt: now });
    }
    const message: NotificationInput = {
      uid,
      type: "plan_started",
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
          after: { workerId: uid, planId, amountPaise: payment["amountPaise"] },
        },
        { uid: "system", displayName: "KaamMitra", role: "super_admin", status: "active", zoneIds: [] },
        paymentId,
        now,
      ),
      actorRole: "system",
    });
    activated = uid;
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
