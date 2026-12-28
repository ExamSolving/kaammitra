import type { Firestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { logger } from "firebase-functions/v2";
import { firestore } from "../core/callable.js";
import { notificationDocument, notificationPath } from "../core/notifications.js";
import { toMillis } from "../workers/worker_record.js";
import { expiryMessages, prepareEnding } from "./enquiry_record.js";

const AT_ONCE = 200;

/** Closes enquiries that nobody answered in time. Safe to repeat. */
export async function expireOldEnquiries(db: Firestore, now: Date): Promise<number> {
  const { docs } = await db
    .collection("enquiries")
    .where("status", "==", "pending")
    .where("expiresAt", "<=", now)
    .orderBy("expiresAt")
    .limit(AT_ONCE)
    .get();
  let count = 0;
  for (const { id } of docs) {
    // One by one, so a single broken record cannot stop the others.
    try {
      count += await db.runTransaction(async (tx) => {
        const enquiry = (await tx.get(db.doc(`enquiries/${id}`))).data();
        // The worker may have answered a moment ago.
        if (enquiry?.["status"] !== "pending" || toMillis(enquiry["expiresAt"]) > now.getTime()) {
          return 0;
        }
        const { end } = await prepareEnding({ db, tx }, id, enquiry);
        end({ now, status: "expired", actorId: "system", actorRole: "system" });
        for (const message of expiryMessages(enquiry, id)) {
          tx.create(db.doc(notificationPath(message)), notificationDocument(message, now));
        }
        return 1;
      });
    } catch (error) {
      logger.error("Enquiry could not be closed", { id, error });
    }
  }
  return count;
}


/** An enquiry ends within three weeks, so this is 90 days after its end. */
const KEEP_DAYS = 111;

/** Pictures show the inside of homes. Nobody needs them for long. */
export async function deleteOldPhotos(now: Date): Promise<number> {
  // Opens the default app, which the storage library needs too.
  firestore();
  const oldest = now.getTime() - KEEP_DAYS * 24 * 60 * 60 * 1000;
  const [files] = await getStorage()
    .bucket(`${process.env["GCLOUD_PROJECT"] ?? ""}.firebasestorage.app`)
    .getFiles({ prefix: "enquiries/" });
  const old = files.filter(({ metadata }) => Date.parse(String(metadata.timeCreated)) < oldest);
  for (const file of old) {
    await file.delete({ ignoreNotFound: true });
  }
  return old.length;
}
