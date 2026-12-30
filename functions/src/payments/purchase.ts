import type { Firestore } from "firebase-admin/firestore";
import { z } from "zod";
import { AppError } from "../core/errors.js";
import { isEmulator } from "../core/callable.js";
import type { CallContext, Dependencies } from "../core/secure_call.js";
import type { Limits } from "../plans/plan_rules.js";
import { configRef } from "../plans/rights.js";
import { requireGoodStanding, toMillis } from "../workers/worker_record.js";
import { quotePurchase, readPeriods, type Quote } from "../subscriptions/periods.js";
import { isTestKey, type Keys } from "./keys.js";
import { mayPay, PAYMENT_MODE } from "./mode.js";
import type { Razorpay } from "./razorpay.js";
import { checkPayment, type PaymentState } from "./settle_payment.js";
import { isCheckoutSignature } from "./signatures.js";

type Data = Record<string, unknown>;

/** An unpaid order for the same plan is used again for this time. */
const ORDER_MINUTES = 30;

export interface PaymentServices {
  razorpay: Razorpay;
  readKeys: () => Keys;
}

export const planIdInput = z.string().regex(/^(starter|professional|business)_(30|90)_v[1-9][0-9]{0,3}$/);
export const paymentIdInput = z.string().regex(/^[A-Za-z0-9]{5,40}$/);
/** What Razorpay gives the browser after a payment. */
export const proofInput = {
  razorpayPaymentId: z.string().regex(/^pay_[A-Za-z0-9]{6,40}$/),
  signature: z.string().regex(/^[a-f0-9]{64}$/),
};

/** Checks everything that a purchase needs. Every read, no write. */
export async function readPurchase({ db, tx, uid, now, caller }: CallContext<unknown>, planId: string) {
  if (!mayPay(caller.phone, PAYMENT_MODE, isEmulator)) {
    throw new AppError("not-allowed-now", { fields: ["testPayments"] });
  }
  const worker = (await tx.get(db.doc(`workers/${uid}`))).data();
  const plans = (await tx.get(configRef(db))).data()?.["plans"] as Data | undefined;
  const plan = (await tx.get(db.doc(`plans/${planId}`))).data();
  if (plans?.["isOn"] !== true) {
    throw new AppError("not-allowed-now", { fields: ["plans"] });
  }
  if (worker?.["verificationStatus"] !== "approved") {
    throw new AppError("not-allowed-now", { fields: ["notApproved"] });
  }
  requireGoodStanding(worker);
  if (plan?.["status"] !== "active") {
    throw new AppError("not-found");
  }
  const [tier, durationDays, pricePaise] = [String(plan["tier"]), Number(plan["durationDays"]), Number(plan["pricePaise"])];
  const quote = quotePurchase(
    await readPeriods({ db, tx }, uid, now),
    { tier, durationDays, pricePaise },
    { plans, createdAt: worker["createdAt"] },
    now,
  );
  if (!quote) {
    throw new AppError("not-allowed-now", { fields: ["laterPlan"] });
  }
  return {
    worker,
    plan: { tier, name: plan["name"] as Data, durationDays, limits: plan["limits"] as Limits },
    pricePaise,
    quote,
  };
}

/** What a purchase would do right now, for the page before paying. */
export const describeQuote = ({ kind, startsAt, endsAt, creditDays }: Quote) => ({
  kind,
  startsAt: startsAt.toISOString(),
  endsAt: endsAt.toISOString(),
  creditDays,
});

/** Saves our record first. Razorpay learns about it in `finishOrder`. */
export async function prepareOrder(
  context: CallContext<unknown>,
  planId: string,
  link: { id: string } | null,
): Promise<{ paymentId: string }> {
  const { db, tx, uid, now } = context;
  const { plan, pricePaise } = await readPurchase(context, planId);
  const { docs } = await tx.get(
    db.collection("payments").where("workerId", "==", uid).where("expiresAt", ">=", now),
  );
  const open = docs.find((doc) => {
    const data = doc.data();
    // The price is part of the plan version, so the same plan has the same price.
    return data["isOpen"] === true && (data["productRef"] as Data)["planId"] === planId;
  });
  if (open) {
    return { paymentId: open.id };
  }
  await context.takeLimit("createPurchaseOrder");
  const ref = db.collection("payments").doc();
  const paymentId = ref.path.slice("payments/".length);
  tx.create(ref, {
    workerId: uid,
    productType: "plan",
    productRef: { planId },
    /** A copy, so a payment that arrives late still gives what was shown. */
    plan,
    basePaise: pricePaise,
    discountPaise: 0,
    amountPaise: pricePaise,
    currency: "INR",
    promotionId: null,
    razorpayOrderId: null,
    razorpayPaymentId: null,
    method: null,
    status: "created",
    /** While the hourly job still asks Razorpay about it. */
    isOpen: true,
    needsReview: false,
    reviewReason: null,
    fulfilledAt: null,
    subscriptionId: null,
    refundedPaise: 0,
    failure: null,
    receiptNumber: null,
    initiatedVia: link ? "pay_link" : "website",
    linkId: link?.id ?? null,
    isTest: null,
    expiresAt: new Date(now.getTime() + ORDER_MINUTES * 60_000),
    createdAt: now,
    updatedAt: now,
    schemaVersion: 1,
  });
  return { paymentId };
}

/** Creates the order at Razorpay, exactly once for each of our records. */
export async function finishOrder(
  { razorpay, readKeys }: PaymentServices,
  { db, now }: Pick<Dependencies, "db" | "now">,
  paymentId: string,
): Promise<Data> {
  const keyId = readKeys().id;
  const ref = db.doc(`payments/${paymentId}`);
  const payment = (await ref.get()).data();
  if (!payment) {
    throw new AppError("not-found");
  }
  let orderId = payment["razorpayOrderId"] as string | null;
  if (!orderId) {
    const amountPaise = Number(payment["amountPaise"]);
    // An earlier try may have reached Razorpay without its answer reaching us.
    const earlier = payment["orderRequestedAt"] ? await razorpay.findOrder(paymentId) : null;
    await ref.update({ orderRequestedAt: now(), isTest: isTestKey(keyId) });
    const order =
      earlier ??
      (await razorpay.createOrder({
        amountPaise,
        receipt: paymentId,
        notes: { planId: String((payment["productRef"] as Data)["planId"]) },
      }));
    if (order.amount !== amountPaise || order.currency !== "INR") {
      throw new Error("Razorpay created an order with another amount.");
    }
    // Two taps at the same moment: the first saved order counts for both.
    orderId = await db.runTransaction(async (tx) => {
      const saved = (await tx.get(ref)).data()?.["razorpayOrderId"] as string | null;
      if (!saved) {
        tx.update(ref, { razorpayOrderId: order.id, updatedAt: now() });
      }
      return saved ?? order.id;
    });
  }
  return {
    paymentId,
    orderId,
    keyId,
    amountPaise: payment["amountPaise"],
    currency: payment["currency"],
    expiresAt: new Date(toMillis(payment["expiresAt"])).toISOString(),
  };
}

/** Finds the caller's own payment and checks the signature, if there is one. */
export async function readOwnPayment(
  { db, tx, uid }: CallContext<unknown>,
  paymentId: string,
  proof: { razorpayPaymentId: string; signature: string } | null,
  readKeys: () => Keys,
): Promise<{ paymentId: string }> {
  const payment = (await tx.get(db.doc(`payments/${paymentId}`))).data();
  if (payment?.["workerId"] !== uid) {
    throw new AppError("not-found");
  }
  if (
    proof &&
    !isCheckoutSignature(String(payment["razorpayOrderId"]), proof.razorpayPaymentId, proof.signature, readKeys().secret)
  ) {
    throw new AppError("invalid-input", { fields: ["signature"] });
  }
  return { paymentId };
}

/** What the page shows: our own record after asking Razorpay. */
export async function finishCheck(
  { razorpay }: PaymentServices,
  { db, now }: { db: Firestore; now(): Date },
  paymentId: string,
): Promise<{ state: PaymentState; receiptNumber: unknown; startsAt: string | null; validUntil: string | null }> {
  const { state, payment } = await checkPayment({ db, razorpay }, paymentId, now());
  const period = payment["subscriptionId"]
    ? (await db.doc(`subscriptions/${String(payment["subscriptionId"])}`).get()).data()
    : undefined;
  return {
    state,
    receiptNumber: payment["receiptNumber"] ?? null,
    startsAt: period ? new Date(toMillis(period["startsAt"])).toISOString() : null,
    validUntil: period ? new Date(toMillis(period["endsAt"])).toISOString() : null,
  };
}
