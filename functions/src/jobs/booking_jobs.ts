import type { Firestore, Transaction } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { firestore } from "../core/callable.js";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import { toMillis } from "../workers/worker_record.js";
import { visibleUntil } from "./booking_record.js";
import { BOOKING_RULES } from "./booking_rules.js";
import { prepareCompletion, saveBooking } from "./change_booking.js";
import { toCustomer, toWorker, type JobData } from "./enquiry_record.js";
import type { TimeSlot } from "./enquiry_rules.js";
import { indiaDate } from "./job_time.js";

const DAY = 24 * 60 * 60 * 1000;
const AT_ONCE = 200;
/** Work without any news this many days after its date is closed. */
const FORGOTTEN_DAYS = 7;
const SYSTEM = { actorId: "system", actorRole: "system" } as const;

/** One by one, so a single broken record cannot stop the others. */
async function forEachBooking(
  db: Firestore,
  ids: string[],
  change: (tx: Transaction, id: string, booking: JobData) => Promise<NotificationInput[] | null>,
  now: Date,
): Promise<number> {
  let count = 0;
  for (const id of ids) {
    try {
      count += await db.runTransaction(async (tx) => {
        const booking = (await tx.get(db.doc(`bookings/${id}`))).data();
        const messages = booking ? await change(tx, id, booking) : null;
        for (const message of messages ?? []) {
          tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
        }
        return messages ? 1 : 0;
      });
    } catch (error) {
      logger.error("Booking could not be changed", { id, error });
    }
  }
  return count;
}

/** The customer had three days to confirm or complain. Safe to repeat. */
export async function completeUnanswered(db: Firestore, now: Date): Promise<number> {
  const { docs } = await db
    .collection("bookings")
    .where("status", "==", "awaiting_confirmation")
    .where("autoCompleteAt", "<=", now)
    .orderBy("autoCompleteAt")
    .limit(AT_ONCE)
    .get();
  return forEachBooking(
    db,
    docs.map(({ id }) => id),
    async (tx, id, booking) => {
      // The customer may have answered a moment ago.
      const due = toMillis(booking["autoCompleteAt"]);
      if (booking["status"] !== "awaiting_confirmation" || due === 0 || due > now.getTime()) {
        return null;
      }
      const complete = await prepareCompletion({ db, tx }, booking);
      saveBooking(
        { db, tx },
        id,
        { status: "completed", completedAt: now, completionType: "automatic", autoCompleteAt: null },
        { ...SYSTEM, type: "confirm" },
        now,
        visibleUntil(now, String(booking["scheduledDate"]), booking["timeSlot"] as TimeSlot),
      );
      complete(now);
      return [toWorker(booking, id), toCustomer(booking, id)].map((to) => ({
        ...to,
        type: "booking_completed" as const,
        state: "automatic",
      }));
    },
    now,
  );
}

/** Nothing stays open for ever because somebody forgot a button. */
export async function closeForgotten(db: Firestore, now: Date): Promise<number> {
  const lastDate = indiaDate(new Date(now.getTime() - FORGOTTEN_DAYS * DAY));
  let count = 0;
  for (const status of ["confirmed", "in_progress"] as const) {
    const { docs } = await db
      .collection("bookings")
      .where("status", "==", status)
      .where("scheduledDate", "<=", lastDate)
      .orderBy("scheduledDate")
      .limit(AT_ONCE)
      .get();
    count += await forEachBooking(
      db,
      docs.map(({ id }) => id),
      async (tx, id, booking) => {
        if (booking["status"] !== status || String(booking["scheduledDate"]) > lastDate) {
          return null;
        }
        if (status === "confirmed") {
          // Nobody knows what happened, so it counts for nobody.
          saveBooking(
            { db, tx },
            id,
            {
              status: "cancelled",
              cancelledAt: now,
              cancelledBy: "system",
              cancelReason: "no_report",
              rescheduleProposal: null,
            },
            { ...SYSTEM, type: "cancel", note: "no_report" },
            now,
          );
          return [];
        }
        // The work was started, so the customer is asked, as after "done".
        const autoCompleteAt = new Date(now.getTime() + BOOKING_RULES.daysToConfirm * DAY);
        saveBooking(
          { db, tx },
          id,
          { status: "awaiting_confirmation", workerDoneAt: now, autoCompleteAt },
          { ...SYSTEM, type: "done" },
          now,
          new Date(autoCompleteAt.getTime() + BOOKING_RULES.contactDays * DAY),
        );
        return [{ ...toCustomer(booking, id), type: "booking_done", state: "system" }];
      },
      now,
    );
  }
  return count;
}

/** On the next morning the worker is asked about work that is still open. */
export async function remindWorkers(db: Firestore, now: Date): Promise<number> {
  const yesterday = indiaDate(new Date(now.getTime() - DAY));
  let count = 0;
  for (const status of ["confirmed", "in_progress"]) {
    const { docs } = await db
      .collection("bookings")
      .where("status", "==", status)
      .where("scheduledDate", "==", yesterday)
      .limit(AT_ONCE)
      .get();
    for (const doc of docs) {
      const message: NotificationInput = {
        ...toWorker(doc.data(), doc.id),
        type: "booking_reminder",
        state: yesterday,
      };
      await db.doc(notificationPath(message)).set(notificationDocument(message, now));
      count += 1;
    }
  }
  return count;
}

export const autoCompleteBookings = onSchedule(
  { schedule: "5 * * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 300, maxInstances: 1 },
  async () => {
    logger.info("Bookings completed", { count: await completeUnanswered(firestore(), new Date()) });
  },
);

export const checkOpenBookings = onSchedule(
  { schedule: "30 9 * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 300, maxInstances: 1 },
  async () => {
    const db = firestore();
    const now = new Date();
    logger.info("Open bookings checked", {
      reminded: await remindWorkers(db, now),
      closed: await closeForgotten(db, now),
    });
  },
);
