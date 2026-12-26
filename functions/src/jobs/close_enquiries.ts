import type { Firestore } from "firebase-admin/firestore";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import { prepareEnding, toCustomer, toWorker } from "./enquiry_record.js";

/**
 * Ends every enquiry that still waits for an answer, when one of the two
 * people cannot take part any more. Safe to repeat.
 */
export async function closePendingEnquiries(
  db: Firestore,
  uid: string,
  side: "customerId" | "workerId",
  now: Date,
): Promise<void> {
  const isCustomer = side === "customerId";
  const { docs } = await db.collection("enquiries").where(side, "==", uid).where("status", "==", "pending").get();
  for (const { id } of docs) {
    await db.runTransaction(async (tx) => {
      const enquiry = (await tx.get(db.doc(`enquiries/${id}`))).data();
      if (enquiry?.["status"] !== "pending") {
        return;
      }
      const { end } = await prepareEnding({ db, tx }, id, enquiry);
      end({
        now,
        status: isCustomer ? "cancelled" : "declined",
        actorId: "system",
        actorRole: "system",
        changes: isCustomer ? { cancelReason: "other" } : { declineReason: "other", respondedAt: now },
      });
      const message: NotificationInput = isCustomer
        ? { ...toWorker(enquiry, id), type: "enquiry_cancelled", state: "cancelled" }
        : { ...toCustomer(enquiry, id), type: "enquiry_declined", state: "declined" };
      tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
    });
  }
}
