import { logger } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onRequest } from "firebase-functions/v2/https";
import { firestore } from "../core/callable.js";
import { keySecrets, paymentServices } from "./buy_plan.js";
import { handleEvent, receiveEvent } from "./webhook.js";

/** Only this file needs it, so the mode `test` works without this secret. */
const razorpayWebhookSecret = defineSecret("RAZORPAY_WEBHOOK_SECRET");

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
