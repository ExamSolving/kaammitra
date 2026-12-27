import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { indiaDate } from "../jobs/job_time.js";
import { prepareTakeBack } from "../subscriptions/take_back.js";
import { loadPlaces, syncWorker } from "../workers/worker_listing.js";
import { keySecrets, paymentServices } from "./buy_plan.js";
import { paymentIdInput, type PaymentServices } from "./purchase.js";
import { RazorpayError, type Razorpay, type RazorpayRefund } from "./razorpay.js";
import { HIGH_REFUNDS_PAISE, REFUND_RULES } from "./refund_rules.js";

type Data = Record<string, unknown>;

/** `requested`: saved by us. `pending`: Razorpay works on it. */
export type RefundStatus = "requested" | "pending" | "processed" | "failed";

/** Every payment at Razorpay for one of our orders. Normally one. */
export const razorpayIds = (payment: Data): string[] => [
  ...(payment["razorpayPaymentId"] ? [String(payment["razorpayPaymentId"])] : []),
  ...((payment["duplicatePaymentIds"] ?? []) as string[]),
];

/** What arrived. It differs from the order only when somebody must look at it. */
export const arrivedPaise = (payment: Data): number => Number(payment["capturedPaise"] ?? payment["amountPaise"]);

/** Returned or on its way back, for each payment at Razorpay. */
const reserved = (payment: Data): Record<string, number> => ({ ...(payment["refunds"] as Record<string, number>) });

/** Nothing is left to decide once all unexpected money went back. */
function isSettled(payment: Data): boolean {
  const back = reserved(payment);
  const full = (id: string) => (back[id] ?? 0) >= arrivedPaise(payment);
  const extra = payment["fulfilledAt"] ? ((payment["duplicatePaymentIds"] ?? []) as string[]) : razorpayIds(payment);
  return ["paid_twice", "wrong_amount", "no_worker", "other_plan"].includes(String(payment["reviewReason"])) && extra.every(full);
}

/** Saves what Razorpay says about a refund. Safe to repeat and in any order. */
export async function settleRefund(
  db: Firestore,
  { paymentId, refundId }: { paymentId: string; refundId: string },
  reported: { status: "pending" | "processed" | "failed"; id: string | null; failure?: string },
  now: Date,
): Promise<RefundStatus> {
  let changedWorker: string | null = null;
  const status = await db.runTransaction(async (tx): Promise<RefundStatus> => {
    changedWorker = null;
    const paymentRef = db.doc(`payments/${paymentId}`);
    const refundRef = db.doc(`payments/${paymentId}/refunds/${refundId}`);
    const payment = (await tx.get(paymentRef)).data();
    const refund = (await tx.get(refundRef)).data();
    if (!payment || !refund) {
      throw new Error("The refund record is missing.");
    }
    const before = refund["status"] as RefundStatus;
    if (before === "processed" || before === "failed" || before === reported.status) {
      return before;
    }
    const uid = String(payment["workerId"]);
    const amount = Number(refund["amountPaise"]);
    // Only now is it certain that the money goes back.
    const isAccepted = before === "requested" && reported.status !== "failed";
    const ending =
      isAccepted && refund["endPlan"] === true && payment["subscriptionId"]
        ? await prepareTakeBack({ db, tx }, String(payment["subscriptionId"]), now)
        : null;
    const user = isAccepted ? (await tx.get(db.doc(`users/${uid}`))).data() : undefined;

    const changes: Data = {};
    if (reported.status === "failed") {
      const back = reserved(payment);
      const target = String(refund["razorpayPaymentId"]);
      back[target] = Math.max(0, (back[target] ?? 0) - amount);
      Object.assign(changes, { refunds: back, refundStatus: "failed", openRefundId: null });
      if (before === "pending") {
        // Razorpay had accepted it, so a plan may already have ended.
        Object.assign(changes, { needsReview: true, reviewReason: "refund_failed" });
      }
    } else if (reported.status === "processed") {
      Object.assign(changes, {
        refundStatus: "done",
        openRefundId: null,
        refundedPaise: Number(payment["refundedPaise"] ?? 0) + amount,
      });
      if (payment["needsReview"] === true && isSettled(payment)) {
        changes["needsReview"] = false;
      }
    }
    tx.update(refundRef, {
      status: reported.status,
      razorpayRefundId: reported.id ?? refund["razorpayRefundId"] ?? null,
      failure: reported.failure ?? null,
      ...(ending && { planEnded: true }),
      ...(reported.status !== "pending" && { finishedAt: now }),
      updatedAt: now,
    });
    tx.update(paymentRef, { ...changes, updatedAt: now });
    ending?.write();
    if (user) {
      const message: NotificationInput = {
        uid,
        type: "refund_started",
        target: { kind: "own_plan", id: uid },
        state: refundId,
      };
      tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
    }
    changedWorker = ending?.uid ?? null;
    return reported.status;
  });
  if (changedWorker) {
    await syncWorker(db, changedWorker, await loadPlaces(db), now);
  }
  return status;
}

/**
 * Sends a saved refund to Razorpay. The same key goes with every try, so the
 * money can never go back twice. Without a clear answer it stays `requested`.
 */
export async function sendRefund(
  { db, razorpay }: { db: Firestore; razorpay: Razorpay },
  paymentId: string,
  refundId: string,
  now: Date,
): Promise<RefundStatus> {
  const refund = (await db.doc(`payments/${paymentId}/refunds/${refundId}`).get()).data();
  if (!refund) {
    throw new AppError("not-found");
  }
  if (refund["status"] !== "requested") {
    return refund["status"] as RefundStatus;
  }
  const target = String(refund["razorpayPaymentId"]);
  const save = (answer: RazorpayRefund) =>
    settleRefund(db, { paymentId, refundId }, { status: answer.status, id: answer.id }, now);
  try {
    return await save(
      await razorpay.refund(target, { amountPaise: Number(refund["amountPaise"]), key: refundId }),
    );
  } catch (error) {
    if (!(error instanceof RazorpayError) || error.status !== 400) {
      logger.warn("Refund has no answer yet", { paymentId, refundId, error: String(error) });
      return "requested";
    }
    // Refused, unless an earlier try had worked without us hearing about it.
    const known = (await razorpay.refundsOf(target)).find(({ receipt }) => receipt === refundId);
    return known
      ? save(known)
      : settleRefund(db, { paymentId, refundId }, { status: "failed", id: null, failure: error.description }, now);
  }
}

/** Compares all refunds of one payment with Razorpay, also those made there. */
export async function checkRefunds(
  { db, razorpay }: { db: Firestore; razorpay: Razorpay },
  paymentId: string,
  now: Date,
): Promise<void> {
  const payment = (await db.doc(`payments/${paymentId}`).get()).data();
  if (!payment) {
    return;
  }
  for (const target of razorpayIds(payment)) {
    const own = (await db.collection(`payments/${paymentId}/refunds`).get()).docs;
    for (const reported of await razorpay.refundsOf(target)) {
      const mine = own.find(
        (item) => item.id === reported.receipt || item.data()["razorpayRefundId"] === reported.id,
      );
      if (mine) {
        await settleRefund(db, { paymentId, refundId: mine.id }, { status: reported.status, id: reported.id }, now);
      } else if (reported.status !== "failed") {
        await importRefund(db, paymentId, target, reported, now);
      }
    }
  }
  const { docs } = await db.collection(`payments/${paymentId}/refunds`).get();
  for (const item of docs) {
    if (item.data()["status"] === "requested") {
      await sendRefund({ db, razorpay }, paymentId, item.id, now);
    }
  }
}

/** Somebody refunded in Razorpay's dashboard. The plan needs a decision. */
async function importRefund(db: Firestore, paymentId: string, target: string, reported: RazorpayRefund, now: Date) {
  await db.runTransaction(async (tx) => {
    const paymentRef = db.doc(`payments/${paymentId}`);
    const refundRef = db.doc(`payments/${paymentId}/refunds/${reported.id}`);
    const payment = (await tx.get(paymentRef)).data();
    if (!payment || (await tx.get(refundRef)).data()) {
      return;
    }
    const back = reserved(payment);
    back[target] = (back[target] ?? 0) + reported.amount;
    tx.create(refundRef, {
      razorpayPaymentId: target,
      razorpayRefundId: reported.id,
      amountPaise: reported.amount,
      reasonCode: "dashboard",
      note: null,
      endPlan: false,
      status: "processed",
      failure: null,
      requestedBy: null,
      requestedByName: null,
      createdAt: now,
      finishedAt: now,
      updatedAt: now,
      schemaVersion: 1,
    });
    tx.update(paymentRef, {
      refunds: back,
      hasRefund: true,
      refundStatus: "done",
      refundedPaise: Number(payment["refundedPaise"] ?? 0) + reported.amount,
      needsReview: true,
      reviewReason: "refund_elsewhere",
      updatedAt: now,
    });
  });
}

const reason = z.string().trim().min(3).max(200);

const refundInput = z.strictObject({
  paymentId: paymentIdInput,
  razorpayPaymentId: z.string().regex(/^pay_[A-Za-z0-9]{6,40}$/),
  amountPaise: z.int().min(REFUND_RULES.minPaise).max(2_000_000),
  reasonCode: z.enum(REFUND_RULES.reasons),
  /** The plan before it comes back, if it would still run. */
  endPlan: z.boolean(),
  reason,
});

export const refundPaymentOptions = (services: PaymentServices): StaffCallOptions<typeof refundInput> => ({
  name: "refundPayment",
  access: "staff",
  permission: "payments.refund",
  input: refundInput,
  handler: async ({ input, db, tx, now, staff, audit, requestId }) => {
    const refuse = (field: string): never => {
      throw new AppError("not-allowed-now", { fields: [field] });
    };
    const ref = db.doc(`payments/${input.paymentId}`);
    const payment = (await tx.get(ref)).data();
    if (!payment || !razorpayIds(payment).includes(input.razorpayPaymentId)) {
      throw new AppError("not-found");
    }
    if (payment["openRefundId"]) {
      refuse("refundOpen");
    }
    const back = reserved(payment);
    const earlier = back[input.razorpayPaymentId] ?? 0;
    if (earlier + input.amountPaise > arrivedPaise(payment)) {
      refuse("refundAmount");
    }
    const total = Object.values(back).reduce((sum, amount) => sum + amount, input.amountPaise);
    if (staff.role !== "super_admin" && total > REFUND_RULES.adminMaxPaise) {
      throw new AppError("permission-denied", { fields: ["refundLimit"] });
    }
    if (input.endPlan) {
      const period = payment["subscriptionId"]
        ? (await tx.get(db.doc(`subscriptions/${String(payment["subscriptionId"])}`))).data()
        : undefined;
      if (input.razorpayPaymentId !== payment["razorpayPaymentId"] || !period) {
        refuse("refundPlan");
      }
      if (period?.["status"] === "replaced") {
        // Its days are part of a newer period.
        refuse("newerPlan");
      }
    }
    const dayRef = db.doc(`counters/refunds_${indiaDate(now)}`);
    const today = Number((await tx.get(dayRef)).data()?.["value"] ?? 0) + input.amountPaise;

    tx.create(db.doc(`payments/${input.paymentId}/refunds/${requestId}`), {
      razorpayPaymentId: input.razorpayPaymentId,
      razorpayRefundId: null,
      amountPaise: input.amountPaise,
      reasonCode: input.reasonCode,
      note: input.reason,
      endPlan: input.endPlan,
      status: "requested",
      failure: null,
      requestedBy: staff.uid,
      requestedByName: staff.displayName,
      createdAt: now,
      finishedAt: null,
      updatedAt: now,
      schemaVersion: 1,
    });
    back[input.razorpayPaymentId] = earlier + input.amountPaise;
    tx.update(ref, {
      refunds: back,
      hasRefund: true,
      refundStatus: "pending",
      openRefundId: requestId,
      updatedAt: now,
    });
    tx.set(dayRef, { value: today });
    audit({
      action: "payment.refund",
      targetType: "payments",
      targetId: input.paymentId,
      reason: input.reason,
      after: { amountPaise: input.amountPaise, reasonCode: input.reasonCode, endPlan: input.endPlan },
    });
    return { paymentId: input.paymentId, refundId: requestId, today };
  },
  finish: async ({ paymentId, refundId, today }, { db, now }) => {
    if (Number(today) > HIGH_REFUNDS_PAISE) {
      logger.error("Many refunds today", { paise: today });
    }
    const status = await sendRefund({ db, razorpay: services.razorpay }, String(paymentId), String(refundId), now());
    const refund = (await db.doc(`payments/${String(paymentId)}/refunds/${String(refundId)}`).get()).data();
    return { status, failure: refund?.["failure"] ?? null };
  },
});

const closeInput = z.strictObject({ paymentId: paymentIdInput, reason });

/** Somebody has looked at a payment under "To check" and nothing is left to do. */
export const closePaymentReviewOptions: StaffCallOptions<typeof closeInput> = {
  name: "closePaymentReview",
  access: "staff",
  permission: "payments.reconcile",
  input: closeInput,
  handler: async ({ input, db, tx, now, audit }) => {
    const ref = db.doc(`payments/${input.paymentId}`);
    const payment = (await tx.get(ref)).data();
    if (payment?.["needsReview"] !== true) {
      throw new AppError("not-found");
    }
    tx.update(ref, { needsReview: false, updatedAt: now });
    audit({
      action: "payment.review_closed",
      targetType: "payments",
      targetId: input.paymentId,
      reason: input.reason,
      before: { reviewReason: payment["reviewReason"] },
    });
    return { closed: true };
  },
};

export const refundPayment = secureCallable(refundPaymentOptions(paymentServices), keySecrets);
export const closePaymentReview = secureCallable(closePaymentReviewOptions);
