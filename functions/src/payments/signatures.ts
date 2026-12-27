import { createHmac, timingSafeEqual } from "node:crypto";

const hmac = (message: string | Buffer, secret: string): string =>
  createHmac("sha256", secret).update(message).digest("hex");

function isSame(expected: string, given: string): boolean {
  const [a, b] = [Buffer.from(expected), Buffer.from(given)];
  return a.length === b.length && timingSafeEqual(a, b);
}

/** The result that came through the browser. `orderId` is ours, never the browser's. */
export const isCheckoutSignature = (orderId: string, paymentId: string, signature: string, keySecret: string) =>
  isSame(hmac(`${orderId}|${paymentId}`, keySecret), signature);

/** A message to our server. It must be the original text, not parsed and written again. */
export const isWebhookSignature = (body: Buffer, signature: string, webhookSecret: string) =>
  webhookSecret.length >= 16 && isSame(hmac(body, webhookSecret), signature);
