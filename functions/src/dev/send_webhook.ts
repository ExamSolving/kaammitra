import { createHmac, randomUUID } from "node:crypto";
import { readFileSync } from "node:fs";
import { parseEnv } from "node:util";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";

/**
 * Razorpay cannot reach this computer. This sends the same kind of message for
 * the newest order that has no result yet, signed with the local secret. It
 * says only "look now": without a real test payment, no plan starts.
 */
async function main(): Promise<void> {
  const secret = parseEnv(readFileSync("functions/.secret.local", "utf8"))["RAZORPAY_WEBHOOK_SECRET"] ?? "";
  if (secret.length < 16) {
    throw new Error("The keys are missing. Run: bash scripts/razorpay_test_keys.sh");
  }
  initializeApp();
  const db = getFirestore();
  const { docs } = await db.collection("payments").where("isOpen", "==", true).orderBy("createdAt", "desc").limit(1).get();
  const payment = docs[0];
  if (!payment?.get("razorpayOrderId")) {
    console.log("There is no open order. Start a payment on http://localhost:3001 first.");
    return;
  }
  const body = JSON.stringify({
    event: "order.paid",
    payload: { order: { entity: { id: payment.get("razorpayOrderId") } } },
  });
  const url = `http://127.0.0.1:5001/${process.env["GCLOUD_PROJECT"]}/asia-south1/razorpayWebhook`;
  const signature = createHmac("sha256", secret).update(body).digest("hex");
  const send = (id: string, sign: string) =>
    fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-razorpay-signature": sign, "x-razorpay-event-id": id },
      body,
    }).then(({ status }) => status);

  const id = `local_${randomUUID()}`;
  console.log(`Wrong signature: answer ${await send(id, "0".repeat(64))}, expected 400`);
  console.log(`Right signature: answer ${await send(id, signature)}, expected 200`);
  console.log(`The same again:  answer ${await send(id, signature)}, expected 200`);
  for (let second = 0; second < 30; second += 1) {
    await new Promise((resolve) => setTimeout(resolve, 1000));
    const event = await db.doc(`payment_events/${id}`).get();
    if (event.get("processedAt")) {
      const saved = await payment.ref.get();
      console.log(`Result: ${event.get("result")}. Payment ${payment.id} is "${saved.get("status")}".`);
      return;
    }
  }
  console.log("No result after 30 seconds. Look into the window of scripts/dev.sh.");
}

main().catch((error: unknown) => {
  console.error(String(error));
  process.exitCode = 1;
});
