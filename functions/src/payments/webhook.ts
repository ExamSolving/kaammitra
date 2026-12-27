import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onRequest } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { firestore } from "../core/callable.js";
import { toMillis } from "../workers/worker_record.js";
import { keySecrets, paymentServices } from "./buy_plan.js";
import { razorpayWebhookSecret } from "./keys.js";
import type { PaymentServices } from "./purchase.js";
import { checkRefunds } from "./refunds.js";
import { checkPayment } from "./settle_payment.js";
import { isWebhookSignature } from "./signatures.js";

type Data = Record<string, unknown>;

const DAY = 24 * 60 * 60 * 1000;
const MAX_ATTEMPTS = 5;
/** The others are accepted and ignored. */
const USED = [
  "order.paid",
  "payment.authorized",
  "payment.captured",
  "payment.failed",
  "refund.created",
  "refund.processed",
  "refund.failed",
  "payment.dispute.created",
  "payment.dispute.won",
  "payment.dispute.lost",
  "payment.dispute.closed",
];

/**
 * Checks a message from Razorpay and saves it once. The work happens later in
 * `handleEvent`, because Razorpay waits only some seconds for an answer.
 */
export async function receiveEvent(
  db: Firestore,
  request: { method: string; body: Buffer | undefined; signature: string; eventId: string },
  webhookSecret: string,
  now: Date,
): Promise<200 | 400 | 405> {
  const { method, body, signature, eventId } = request;
  if (method !== "POST") {
    return 405;
  }
  if (!body || !isWebhookSignature(body, signature, webhookSecret) || !/^[A-Za-z0-9_-]{4,100}$/.test(eventId)) {
    return 400;
  }
  const event = JSON.parse(body.toString("utf8")) as {
    event?: string;
    payload?: { payment?: { entity?: Data }; order?: { entity?: Data }; dispute?: { entity?: Data } };
  };
  if (!event.event || !USED.includes(event.event)) {
    return 200;
  }
  const payment = event.payload?.payment?.entity;
  const respondBy = event.payload?.dispute?.entity?.["respond_by"];
  const ref = db.doc(`payment_events/${eventId}`);
  await db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).data()) {
      return;
    }
    tx.create(ref, {
      eventType: event.event,
      razorpayOrderId: payment?.["order_id"] ?? event.payload?.order?.entity?.["id"] ?? null,
      razorpayPaymentId: payment?.["id"] ?? null,
      // Nothing about the person who paid.
      payload: { amount: payment?.["amount"] ?? null, status: payment?.["status"] ?? null, respondBy: respondBy ?? null },
      receivedAt: now,
      processedAt: null,
      attempts: 0,
      result: null,
      expireAt: new Date(now.getTime() + 365 * DAY),
      schemaVersion: 1,
    });
  });
  return 200;
}

async function react(
  services: { db: Firestore } & Pick<PaymentServices, "razorpay">,
  paymentId: string,
  { eventType, payload }: Data,
  now: Date,
): Promise<string> {
  const type = String(eventType);
  if (type.startsWith("payment.dispute.")) {
    // The plan stays until there is a decision. Somebody must answer in time.
    const respondBy = Number((payload as Data)["respondBy"]);
    await services.db.doc(`payments/${paymentId}`).update({
      needsReview: true,
      reviewReason: "dispute",
      dispute: { state: type.split(".")[2], respondBy: respondBy > 0 ? new Date(respondBy * 1000) : null },
      updatedAt: now,
    });
    logger.error("Payment dispute", { paymentId, type });
    return type;
  }
  const { state } = await checkPayment(services, paymentId, now);
  if (type.startsWith("refund.")) {
    await checkRefunds(services, paymentId, now);
  }
  return state;
}

/** The event only says "look now". What is true comes from Razorpay itself. */
export async function handleEvent(
  { db, razorpay }: { db: Firestore } & Pick<PaymentServices, "razorpay">,
  eventId: string,
  now: Date,
): Promise<void> {
  const ref = db.doc(`payment_events/${eventId}`);
  const event = (await ref.get()).data();
  if (!event || event["processedAt"]) {
    return;
  }
  const attempts = Number(event["attempts"]) + 1;
  try {
    const { docs } = await db
      .collection("payments")
      .where("razorpayOrderId", "==", String(event["razorpayOrderId"]))
      .limit(1)
      .get();
    const result = docs[0] ? await react({ db, razorpay }, docs[0].id, event, now) : "unknown_order";
    await ref.update({ processedAt: now, attempts, result });
  } catch (error) {
    const isLast = attempts >= MAX_ATTEMPTS;
    await ref.update({ attempts, ...(isLast && { processedAt: now, result: "failed" }) });
    if (!isLast) {
      throw error;
    }
    logger.error("Payment event failed", { eventId, error: String(error) });
  }
}

/** For messages that never arrived. Every open order is asked about for a day. */
export async function checkOpenPayments(
  { db, razorpay }: { db: Firestore } & Pick<PaymentServices, "razorpay">,
  now: Date,
): Promise<number> {
  const { docs } = await db
    .collection("payments")
    .where("isOpen", "==", true)
    .where("createdAt", "<=", new Date(now.getTime() - 10 * 60_000))
    .orderBy("createdAt")
    .limit(100)
    .get();
  let paid = 0;
  for (const { id } of docs) {
    try {
      const { state, payment } = await checkPayment({ db, razorpay }, id, now);
      if (state === "paid") {
        paid += 1;
      } else if (state !== "review" && toMillis(payment["expiresAt"]) <= now.getTime()) {
        // Only a label for lists. A payment that comes later still counts.
        await db.doc(`payments/${id}`).update({
          ...(payment["status"] === "created" && { status: "expired" }),
          isOpen: toMillis(payment["createdAt"]) > now.getTime() - DAY,
          updatedAt: now,
        });
      }
    } catch (error) {
      logger.error("Open payment could not be checked", { id, error: String(error) });
    }
  }
  return paid;
}

/** Refunds without a final answer. */
export async function checkOpenRefunds(
  { db, razorpay }: { db: Firestore } & Pick<PaymentServices, "razorpay">,
  now: Date,
): Promise<number> {
  const { docs } = await db.collection("payments").where("refundStatus", "==", "pending").limit(100).get();
  for (const { id } of docs) {
    try {
      await checkRefunds({ db, razorpay }, id, now);
    } catch (error) {
      logger.error("Refund could not be checked", { id, error: String(error) });
    }
  }
  return docs.length;
}

export const razorpayWebhook = onRequest(
  { secrets: [razorpayWebhookSecret], cors: false },
  async (request, response) => {
    const status = await receiveEvent(
      firestore(),
      {
        method: request.method,
        body: request.rawBody,
        signature: request.get("x-razorpay-signature") ?? "",
        eventId: request.get("x-razorpay-event-id") ?? "",
      },
      razorpayWebhookSecret.value(),
      new Date(),
    );
    if (status !== 200) {
      logger.warn("Webhook refused", { status });
    }
    response.status(status).send("");
  },
);

export const processPaymentEvent = onDocumentCreated(
  { document: "payment_events/{eventId}", retry: true, ...keySecrets },
  async ({ params }) => {
    await handleEvent({ db: firestore(), razorpay: paymentServices.razorpay }, params.eventId, new Date());
  },
);

export const reconcileOpenPayments = onSchedule(
  { schedule: "35 * * * *", timeZone: "Asia/Kolkata", maxInstances: 1, ...keySecrets, timeoutSeconds: 540 },
  async () => {
    const services = { db: firestore(), razorpay: paymentServices.razorpay };
    const paid = await checkOpenPayments(services, new Date());
    const refunds = await checkOpenRefunds(services, new Date());
    logger.info("Open payments checked", { paid, refunds });
  },
);
