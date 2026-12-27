import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { razorpayKeyId, razorpayKeySecret, readKeys } from "./keys.js";
import {
  describeQuote,
  finishCheck,
  finishOrder,
  paymentIdInput,
  planIdInput,
  prepareOrder,
  proofInput,
  readOwnPayment,
  readPurchase,
  type PaymentServices,
} from "./purchase.js";
import { razorpayClient } from "./razorpay.js";

export const paymentServices: PaymentServices = { razorpay: razorpayClient(readKeys), readKeys };
export const keySecrets = { secrets: [razorpayKeyId, razorpayKeySecret], timeoutSeconds: 60 };

const orderInput = z.strictObject({ planId: planIdInput });

/** Days and credit before paying. It changes nothing. */
export const previewPurchaseOptions: UserCallOptions<typeof orderInput> = {
  name: "previewPurchase",
  access: "user",
  input: orderInput,
  rateLimit: "confirmPayment",
  handler: async (context) => {
    const { quote, pricePaise } = await readPurchase(context, context.input.planId);
    return { ...describeQuote(quote), amountPaise: pricePaise };
  },
};

/** The browser sends a plan, never a price. */
export const createPurchaseOrderOptions = (services: PaymentServices): UserCallOptions<typeof orderInput> => ({
  name: "createPurchaseOrder",
  access: "user",
  input: orderInput,
  handler: (context) => prepareOrder(context, context.input.planId, null),
  finish: ({ paymentId }, deps) => finishOrder(services, deps, String(paymentId)),
});

const confirmInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("confirm"), paymentId: paymentIdInput, ...proofInput }),
  /** After a closed window or a lost connection. */
  z.strictObject({ action: z.literal("check"), paymentId: paymentIdInput }),
]);

/** Success in the browser proves nothing. The answer comes from Razorpay. */
export const confirmPaymentOptions = (services: PaymentServices): UserCallOptions<typeof confirmInput> => ({
  name: "confirmPayment",
  access: "user",
  input: confirmInput,
  rateLimit: "confirmPayment",
  handler: (context) =>
    readOwnPayment(
      context,
      context.input.paymentId,
      context.input.action === "confirm" ? context.input : null,
      services.readKeys,
    ),
  finish: async ({ paymentId }, deps) => ({ ...(await finishCheck(services, deps, String(paymentId))) }),
});

export const previewPurchase = secureCallable(previewPurchaseOptions);
export const createPurchaseOrder = secureCallable(createPurchaseOrderOptions(paymentServices), keySecrets);
export const confirmPayment = secureCallable(confirmPaymentOptions(paymentServices), keySecrets);
