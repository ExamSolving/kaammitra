import type { Firestore } from "firebase-admin/firestore";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import { saveBooking } from "../jobs/change_booking.js";
import { prepareEnding, toCustomer, toWorker, type JobData } from "../jobs/enquiry_record.js";
import { toMillis } from "../workers/worker_record.js";
import type { AccountServices } from "./account_services.js";
import { restriction } from "./restricted_phones.js";

const DAY = 24 * 60 * 60 * 1000;
/** Open work can delay a deletion, but not for ever. */
export const MAX_DELAY_DAYS = 30;
const ACTIVE = ["confirmed", "in_progress", "awaiting_confirmation", "disputed"];
const SIDES = ["customerId", "workerId"] as const;

interface Found {
  id: string;
  path: string;
  data: JobData;
}

/** Every query here compares only for equality, so none needs an index. */
async function find(db: Firestore, collection: string, equals: Record<string, unknown> = {}): Promise<Found[]> {
  let query: FirebaseFirestore.Query = db.collection(collection);
  for (const [field, value] of Object.entries(equals)) {
    query = query.where(field, "==", value);
  }
  return (await query.get()).docs.map((doc) => ({
    id: doc.id,
    path: `${collection}/${doc.id}`,
    data: doc.data(),
  }));
}

export type EraseResult = "completed" | "waiting" | "skipped";

/**
 * Removes a person, following section 8 of the database plan. Every step can
 * run again, so an interruption only means that the next run goes on.
 */
export async function eraseAccount(
  db: Firestore,
  services: AccountServices,
  uid: string,
  now: Date,
): Promise<EraseResult> {
  const requestRef = db.doc(`deletion_requests/${uid}`);
  const request = (await requestRef.get()).data();
  const isStarted = request?.["status"] === "processing";
  if (!request || (!isStarted && request["status"] !== "pending")) {
    return "skipped";
  }
  const due = toMillis(request["scheduledFor"]);
  if (!isStarted && due > now.getTime() && request["skipsWait"] !== true) {
    return "skipped";
  }

  const jobs = (
    await Promise.all(
      SIDES.flatMap((side) => ACTIVE.map((status) => find(db, "bookings", { [side]: uid, status }))),
    )
  ).flat();
  if (!isStarted && now.getTime() < due + MAX_DELAY_DAYS * DAY) {
    // Staff need the people of an open report, and customers their worker.
    const reports = await find(db, "reports", { reportedUserId: uid, isClosed: false });
    const blockedReason = jobs.length > 0 ? "open_jobs" : reports.length > 0 ? "open_report" : null;
    if (blockedReason) {
      if (request["blockedReason"] !== blockedReason) {
        await requestRef.update({ blockedReason, updatedAt: now });
        if (blockedReason === "open_jobs") {
          await tell(db, { uid, type: "deletion_waiting", target: { kind: "account_deletion", id: uid }, state: "jobs" }, now);
        }
      }
      return "waiting";
    }
  }

  // From here on nobody can use the account, and nothing stops the rest.
  const userRef = db.doc(`users/${uid}`);
  const user = (await userRef.get()).data();
  await requestRef.update({ status: "processing", blockedReason: null, updatedAt: now });
  if (user) {
    await userRef.update({ accountStatus: "deleted", updatedAt: now });
  }
  await services.deleteLogin(uid);

  await endOpenWork(db, uid, jobs, now);
  await forgetInJobs(db, uid);
  await forgetInReviewsAndReports(db, uid);

  const worker = (await db.doc(`workers/${uid}`).get()).data();
  if (worker) {
    await eraseWorker(db, uid, worker, String(user?.["phone"] ?? request["phone"] ?? ""), now);
  }
  for (const side of SIDES) {
    await removeAll(db, await find(db, "worker_contacts", { [side]: uid }));
  }
  for (const ticket of await find(db, "support_tickets", { userId: uid })) {
    await removeAll(db, [...(await find(db, `${ticket.path}/messages`)), ticket]);
  }
  // Lists of other people that still name this person.
  const blocks = await db.collectionGroup("blocks").where("otherUid", "==", uid).get();
  await Promise.all(blocks.docs.map(({ ref }) => db.doc(ref.path).delete()));

  for (const folder of ["workers", "held", "enquiries"]) {
    await services.deleteFolder(`${folder}/${uid}/`);
  }
  for (const part of ["addresses", "favourites", "devices", "notifications", "blocks", "consents"]) {
    await removeAll(db, await find(db, `users/${uid}/${part}`));
  }
  await userRef.delete();
  // Only the fact remains, so that nobody has to wonder what happened.
  await requestRef.set({
    status: "completed",
    requestedAt: request["requestedAt"],
    requestedVia: request["requestedVia"],
    completedAt: now,
    schemaVersion: 1,
  });
  return "completed";
}

/** Unanswered enquiries always, and agreed work after the longest delay. */
async function endOpenWork(db: Firestore, uid: string, jobs: Found[], now: Date): Promise<void> {
  for (const side of SIDES) {
    const isCustomer = side === "customerId";
    for (const { id } of await find(db, "enquiries", { [side]: uid, status: "pending" })) {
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
  for (const { id, data } of jobs) {
    await db.runTransaction(async (tx) => {
      saveBooking(
        { db, tx },
        id,
        {
          status: "cancelled",
          cancelledAt: now,
          cancelledBy: "system",
          cancelReason: "no_report",
          rescheduleProposal: null,
          autoCompleteAt: null,
        },
        { type: "cancel", actorId: "system", actorRole: "system", note: "account_deleted" },
        now,
      );
      const other = data["customerId"] === uid ? toWorker(data, id) : toCustomer(data, id);
      const message: NotificationInput = { ...other, type: "booking_cancelled", state: "account_deleted" };
      tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
    });
  }
}

/** The jobs stay for the other person, without a name, words or pictures. */
async function forgetInJobs(db: Firestore, uid: string): Promise<void> {
  const own = {
    customerId: { enquiry: { customerFirstName: "", description: "", photoPaths: [] }, booking: { customerFirstName: "" } },
    workerId: { enquiry: { workerName: "" }, booking: { workerName: "" } },
  };
  for (const side of SIDES) {
    for (const { path } of await find(db, "enquiries", { [side]: uid })) {
      await db.doc(path).update(own[side].enquiry);
      if (side === "customerId") {
        await db.doc(`${path}/customer_only/address`).delete();
      }
    }
    for (const { path } of await find(db, "bookings", { [side]: uid })) {
      await db.doc(path).update(own[side].booking);
      await db.doc(`${path}/contact/details`).delete();
      for (const event of await find(db, `${path}/events`, { actorId: uid })) {
        await db.doc(event.path).update({ note: null });
      }
    }
  }
}

async function forgetInReviewsAndReports(db: Firestore, uid: string): Promise<void> {
  // An honest review stays useful for others, with "Former user" as the name.
  for (const { path } of await find(db, "reviews", { customerId: uid })) {
    await db.doc(path).update({ customerFirstName: "" });
  }
  for (const { path } of await find(db, "reviews", { workerId: uid })) {
    await db.doc(path).update({ workerName: "", reply: null, replyRemoved: true });
  }
  for (const { path } of await find(db, "reports", { reporterId: uid })) {
    await db.doc(path).update({ reporterName: "", reporterPhone: null, photoPaths: [] });
  }
  for (const { path } of await find(db, "reports", { reportedUserId: uid })) {
    await db.doc(path).update({ reportedName: "", reportedPhone: null, quote: null });
  }
}

async function eraseWorker(db: Firestore, uid: string, worker: JobData, phone: string, now: Date): Promise<void> {
  if (phone !== "") {
    const status = (await db.doc(`workers/${uid}/private/status`).get()).data();
    const rest = restriction(phone, worker, status, now);
    if (rest) {
      await db.doc(rest.path).set(rest.data);
    }
    await db.doc(`assisted_drafts/${phone}`).delete();
  }
  // Customers who saved this worker have a copy of the name.
  const saved = await db.collectionGroup("favourites").where("workerName", "==", worker["displayName"]).get();
  await Promise.all(saved.docs.filter(({ id }) => id === uid).map(({ ref }) => db.doc(ref.path).delete()));

  await removeAll(db, await find(db, `workers/${uid}/portfolio`));
  await removeAll(db, await find(db, `workers/${uid}/private`));
  await db.doc(`worker_reviews/${uid}`).delete();
  await db.doc(`workers/${uid}`).delete();
}

const removeAll = async (db: Firestore, found: Found[]): Promise<void> => {
  for (const { path } of found) {
    await db.doc(path).delete();
  }
};

const tell = async (db: Firestore, message: NotificationInput, now: Date): Promise<void> => {
  await db.doc(notificationPath(message)).set(notificationDocument(message, now));
};
