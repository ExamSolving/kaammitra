import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { z } from "zod";
import { firestore, secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { toMillis } from "../core/time.js";
import { indiaDate } from "../jobs/job_time.js";
import { DAY } from "../subscriptions/periods.js";
import { keySecrets, paymentServices } from "./buy_plan.js";
import type { PaymentServices } from "./purchase.js";
import { RazorpayError, type Razorpay, type RazorpayPayment } from "./razorpay.js";
import { arrivedPaise, checkRefunds, razorpayIds } from "./refunds.js";
import { checkPayment } from "./settle_payment.js";

type Data = Record<string, unknown>;

export interface Issue {
  code:
    /** Razorpay has money for an order that we do not know. */
    | "unknown_payment"
    /** Paid, but no plan was started, and asking again did not help. */
    | "not_activated"
    | "wrong_amount"
    /** We count it as paid, Razorpay does not. */
    | "not_at_razorpay"
    | "refund_differs"
    /** A worker has a paid plan without a payment behind it. */
    | "plan_without_payment"
    /** A paid period that the worker cannot use. */
    | "plan_not_used"
    | "check_failed";
  paymentId?: string;
  razorpayPaymentId?: string;
  workerId?: string;
}

const PAGE = 100;
const dayStart = (date: string) => new Date(`${date}T00:00:00+05:30`);
const isPaid = ({ status }: RazorpayPayment) => status === "captured" || status === "refunded";

/**
 * Compares one day in both directions: every payment at Razorpay with our
 * records, and every payment of ours with Razorpay. Clear cases are repaired
 * with the usual steps. The rest is listed for staff.
 */
export async function reconcileDay(
  { db, razorpay }: { db: Firestore; razorpay: Razorpay },
  date: string,
  now: Date,
): Promise<Data> {
  const from = dayStart(date);
  const to = new Date(from.getTime() + DAY);
  const issues: Issue[] = [];
  let [checked, fixed, razorpayPaise, ownPaise] = [0, 0, 0, 0];
  const seen = new Set<string>();
  const services = { db, razorpay };
  /** One broken record must not hide the others. */
  const step = async (about: Omit<Issue, "code">, work: () => Promise<void>) => {
    try {
      await work();
    } catch (error) {
      logger.error("Comparison failed", { ...about, error: String(error) });
      issues.push({ code: "check_failed", ...about });
    }
  };

  const reported: RazorpayPayment[] = [];
  for (let skip = 0; ; skip += PAGE) {
    const page = await razorpay.paymentsBetween(from, to, PAGE, skip);
    reported.push(...page);
    if (page.length < PAGE) {
      break;
    }
  }
  for (const item of reported.filter(isPaid)) {
    checked += 1;
    razorpayPaise += item.amount;
    await step({ razorpayPaymentId: item.id }, async () => {
      const { docs } = await db
        .collection("payments")
        .where("razorpayOrderId", "==", String(item.order_id))
        .limit(1)
        .get();
      const paymentId = docs[0]?.id;
      if (!paymentId) {
        issues.push({ code: "unknown_payment", razorpayPaymentId: item.id });
        return;
      }
      const about = { paymentId, razorpayPaymentId: item.id };
      let payment = docs[0]!.data();
      if (!razorpayIds(payment).includes(item.id)) {
        // The browser and every message got lost, or it was paid twice.
        payment = (await checkPayment(services, paymentId, now)).payment;
        fixed += razorpayIds(payment).includes(item.id) ? 1 : 0;
      }
      if (!razorpayIds(payment).includes(item.id)) {
        issues.push({ code: "not_activated", ...about });
        return;
      }
      seen.add(item.id);
      ownPaise += arrivedPaise(payment);
      if (item.amount !== arrivedPaise(payment)) {
        issues.push({ code: "wrong_amount", ...about });
      } else if (!payment["fulfilledAt"] && payment["needsReview"] === true) {
        issues.push({ code: "not_activated", ...about });
      }
      if (item.amount_refunded !== refundedOf(payment, item.id)) {
        await checkRefunds(services, paymentId, now);
        payment = (await db.doc(`payments/${paymentId}`).get()).data() ?? payment;
        if ((await razorpay.payment(item.id)).amount_refunded === refundedOf(payment, item.id)) {
          fixed += 1;
        } else {
          issues.push({ code: "refund_differs", ...about });
        }
      }
    });
  }

  const own = await db.collection("payments").where("fulfilledAt", ">=", from).where("fulfilledAt", "<", to).get();
  for (const { id: paymentId, ...found } of own.docs.map((item) => ({ id: item.id, data: item.data() }))) {
    const target = String(found.data["razorpayPaymentId"]);
    if (seen.has(target)) {
      continue;
    }
    checked += 1;
    // Paid shortly before midnight, or missing at Razorpay.
    await step({ paymentId, razorpayPaymentId: target }, async () => {
      const item = await razorpay.payment(target).catch((error: unknown) => {
        if (error instanceof RazorpayError && error.status === 400) return null;
        throw error;
      });
      if (!item || !isPaid(item) || item.order_id !== found.data["razorpayOrderId"]) {
        issues.push({ code: "not_at_razorpay", paymentId, razorpayPaymentId: target });
      }
    });
  }

  const open = await db.collection("payments").where("refundStatus", "==", "pending").limit(200).get();
  for (const { id: paymentId } of open.docs) {
    await step({ paymentId }, () => checkRefunds(services, paymentId, now));
  }

  checked += await comparePlans(db, now, issues);

  const run = {
    date,
    checked,
    fixed,
    issues: issues.slice(0, 100),
    issueCount: issues.length,
    razorpayPaise,
    ownPaise,
    finishedAt: now,
    schemaVersion: 1,
  };
  await db.doc(`reconciliation_runs/payments_${date}`).set(run);
  if (issues.length > 0) {
    // Google Cloud sends a warning for every error in the log.
    logger.error("Payments differ", { date, issues: issues.length });
  }
  return run;
}

const refundedOf = (payment: Data, id: string): number => Number((payment["refunds"] as Data | undefined)?.[id] ?? 0);

/** Paid rights need a paid period, and the other way round. */
async function comparePlans(db: Firestore, now: Date, issues: Issue[]): Promise<number> {
  const rights = await db.collectionGroup("private").where("graceUntil", ">=", now).get();
  const used = new Set<string>();
  for (const item of rights.docs) {
    const data = item.data();
    const workerId = item.ref.path.split("/")[1]!;
    const id = String(data["subscriptionId"]);
    used.add(id);
    if (data["source"] !== "payment") {
      continue;
    }
    const period = (await db.doc(`subscriptions/${id}`).get()).data();
    const paymentId = String(period?.["paymentId"]);
    const payment = period && (await db.doc(`payments/${paymentId}`).get()).data();
    if (period?.["status"] !== "active" || !payment?.["fulfilledAt"] || payment["workerId"] !== workerId) {
      issues.push({ code: "plan_without_payment", workerId });
    }
  }
  const periods = await db
    .collection("subscriptions")
    .where("status", "==", "active")
    .where("graceEndsAt", ">=", now)
    .get();
  for (const { id, data } of periods.docs.map((item) => ({ id: item.id, data: item.data() }))) {
    if (!used.has(id) && data["source"] === "payment" && toMillis(data["createdAt"]) < now.getTime()) {
      issues.push({ code: "plan_not_used", workerId: String(data["workerId"]), paymentId: String(data["paymentId"]) });
    }
  }
  return rights.docs.length;
}

const runInput = z.strictObject({ date: z.iso.date() });

/** For a day that was missed, and on the local emulator, where no job runs. */
export const runReconciliationOptions = (services: PaymentServices): StaffCallOptions<typeof runInput> => ({
  name: "runReconciliation",
  access: "staff",
  permission: "payments.reconcile",
  input: runInput,
  handler: async ({ input, now, audit }) => {
    if (input.date > indiaDate(now)) {
      throw new AppError("invalid-input", { fields: ["date"] });
    }
    audit({
      action: "payment.reconcile",
      targetType: "reconciliation_runs",
      targetId: `payments_${input.date}`,
      reason: "Started by hand",
    });
    return { date: input.date };
  },
  finish: async ({ date }, { db, now }) => {
    services.readKeys();
    const run = await reconcileDay({ db, razorpay: services.razorpay }, String(date), now());
    return { date, issueCount: run["issueCount"] };
  },
});

export const runReconciliation = secureCallable(runReconciliationOptions(paymentServices), {
  ...keySecrets,
  timeoutSeconds: 540,
});

export const reconcilePayments = onSchedule(
  { schedule: "10 3 * * *", timeZone: "Asia/Kolkata", maxInstances: 1, retryCount: 3, ...keySecrets, timeoutSeconds: 540 },
  async () => {
    const now = new Date();
    await reconcileDay({ db: firestore(), razorpay: paymentServices.razorpay }, indiaDate(new Date(now.getTime() - DAY)), now);
  },
);
