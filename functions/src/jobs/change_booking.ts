import type { Firestore, Transaction } from "firebase-admin/firestore";
import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { NotificationType } from "../core/notification_texts.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";
import { newBookingEvent, visibleUntil } from "./booking_record.js";
import { ALLOWED, BOOKING_RULES, type BookingAction, type Role } from "./booking_rules.js";
import { toCustomer, toWorker, withLateCancel, type JobData } from "./enquiry_record.js";
import { isPossibleTime, slotEnd, slotStart } from "./job_time.js";
import type { TimeSlot } from "./enquiry_rules.js";
import { countForWorker } from "./worker_stats.js";

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
const LATE_HOURS = 2;

const bookingId = z.string().regex(/^[A-Za-z0-9_-]{3,128}$/);
const timeSlot = z.enum(["morning", "afternoon", "evening"]);

/**
 * Saves a change of a booking. The enquiry gets a copy of state and time, so
 * that the lists in the app need only one query.
 */
export function saveBooking(
  { db, tx }: { db: Firestore; tx: Transaction },
  id: string,
  changes: JobData,
  event: { type: string; actorId: string; actorRole: Role | "system" | "staff"; note?: string | null },
  now: Date,
  contactUntil?: Date,
): void {
  tx.update(db.doc(`bookings/${id}`), { ...changes, updatedAt: now });
  tx.set(db.collection(`bookings/${id}/events`).doc(), newBookingEvent(event, now));
  const copy = {
    ...("status" in changes && { bookingStatus: changes["status"] }),
    ...("scheduledDate" in changes && {
      preferredDate: changes["scheduledDate"],
      timeSlot: changes["timeSlot"],
    }),
  };
  if (Object.keys(copy).length > 0) {
    tx.update(db.doc(`enquiries/${id}`), { ...copy, updatedAt: now });
  }
  if (contactUntil) {
    tx.update(db.doc(`bookings/${id}/contact/details`), { visibleUntil: contactUntil });
  }
}

/**
 * Finds the booking and the caller's part in it. Somebody else's booking looks
 * the same as one that does not exist. `isRepeated` is true for a second tap.
 */
async function openBooking(context: CallContext<unknown>, id: string, action: BookingAction) {
  const { db, tx, uid } = context;
  const booking = (await tx.get(db.doc(`bookings/${id}`))).data();
  const role: Role | null =
    booking?.["customerId"] === uid ? "customer" : booking?.["workerId"] === uid ? "worker" : null;
  if (!booking || !role) {
    throw new AppError("not-found");
  }
  const { roles, from, to } = ALLOWED[action];
  if (!roles.includes(role)) {
    throw new AppError("permission-denied");
  }
  const status = booking["status"] as (typeof from)[number];
  const isRepeated = to !== null && status === to;
  if (!isRepeated && !from.includes(status)) {
    throw new AppError("not-allowed-now", { fields: ["status"] });
  }
  const other = role === "customer" ? toWorker(booking, id) : toCustomer(booking, id);
  return {
    booking,
    role,
    isRepeated,
    time: { date: String(booking["scheduledDate"]), slot: booking["timeSlot"] as TimeSlot },
    save: (changes: JobData, note: string | null = null, contactUntil?: Date) =>
      saveBooking(
        { db, tx },
        id,
        changes,
        { type: action, actorId: uid, actorRole: role, note },
        context.now,
        contactUntil,
      ),
    /** Each step is its own event; the same request never repeats it. */
    tellOther: (type: NotificationType, time?: { date: string; slot: TimeSlot }) =>
      context.notify({
        ...other,
        about: { ...other.about, ...time },
        type,
        state: context.requestId,
      }),
  };
}

const updateInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("start"), bookingId }),
  z.strictObject({
    action: z.literal("done"),
    bookingId,
    /** Only a note for both people, never a payment. */
    finalAmountPaise: z.int().min(100).max(BOOKING_RULES.maxAmountPaise).multipleOf(100).nullable(),
  }),
  z.strictObject({ action: z.literal("confirm"), bookingId }),
  z.strictObject({
    action: z.literal("dispute"),
    bookingId,
    reasonCode: z.enum(BOOKING_RULES.disputeReasons),
    /** For staff only. */
    note: z.string().trim().max(500),
  }),
  z.strictObject({ action: z.literal("propose"), bookingId, date: z.iso.date(), timeSlot }),
  z.strictObject({ action: z.literal("accept_time"), bookingId }),
  z.strictObject({ action: z.literal("refuse_time"), bookingId }),
]);

export const updateBookingStatusOptions: UserCallOptions<typeof updateInput> = {
  name: "updateBookingStatus",
  access: "user",
  input: updateInput,
  handler: async (context) => {
    const { input, now, db, tx } = context;
    const id = input.bookingId;
    const { booking, role, isRepeated, time, save, tellOther } = await openBooking(context, id, input.action);
    if (isRepeated) {
      return { status: String(booking["status"]) };
    }
    const contactUntil = visibleUntil(now, time.date, time.slot);

    switch (input.action) {
      case "start":
        save({ status: "in_progress", startedAt: now, rescheduleProposal: null }, null, contactUntil);
        tellOther("booking_started");
        return { status: "in_progress" };
      case "done":
        save(
          {
            status: "awaiting_confirmation",
            workerDoneAt: now,
            autoCompleteAt: new Date(now.getTime() + BOOKING_RULES.daysToConfirm * DAY),
            finalAmountPaise: input.finalAmountPaise,
          },
          null,
          // Until the automatic end, and the usual days after it.
          new Date(contactUntil.getTime() + BOOKING_RULES.daysToConfirm * DAY),
        );
        tellOther("booking_done");
        return { status: "awaiting_confirmation" };
      case "confirm": {
        const complete = await prepareCompletion({ db, tx }, booking);
        save(
          { status: "completed", completedAt: now, completionType: "customer", autoCompleteAt: null },
          null,
          contactUntil,
        );
        complete(now);
        tellOther("booking_completed");
        return { status: "completed" };
      }
      case "dispute":
        save(
          { status: "disputed", disputedAt: now, disputeReason: input.reasonCode, autoCompleteAt: null },
          input.note === "" ? null : input.note,
          // Both need each other's number to settle it.
          new Date(now.getTime() + 30 * DAY),
        );
        tellOther("booking_disputed");
        return { status: "disputed" };
      case "propose": {
        const count = Number(booking["rescheduleCount"] ?? 0);
        if (!isPossibleTime(now, input.date, input.timeSlot)) {
          throw new AppError("invalid-input", { fields: ["preferredDate"] });
        }
        if (input.date === time.date && input.timeSlot === time.slot) {
          throw new AppError("invalid-input", { fields: ["sameTime"] });
        }
        if (count >= BOOKING_RULES.maxProposals) {
          throw new AppError("not-allowed-now", { fields: ["rescheduleCount"] });
        }
        save({
          // Replaces an open suggestion, also one of the other person.
          rescheduleProposal: { date: input.date, slot: input.timeSlot, proposedBy: role },
          rescheduleCount: count + 1,
        });
        tellOther("booking_time_proposed", { date: input.date, slot: input.timeSlot });
        return { status: "confirmed" };
      }
      case "accept_time":
      case "refuse_time": {
        const proposal = booking["rescheduleProposal"] as
          | { date: string; slot: TimeSlot; proposedBy: Role }
          | null;
        if (!proposal) {
          throw new AppError("not-allowed-now", { fields: ["rescheduleProposal"] });
        }
        const isOwn = proposal.proposedBy === role;
        if (input.action === "refuse_time") {
          save({ rescheduleProposal: null });
          // Taking back one's own suggestion needs no message.
          if (!isOwn) tellOther("booking_time_refused");
          return { status: "confirmed" };
        }
        if (isOwn) {
          throw new AppError("permission-denied");
        }
        if (!isPossibleTime(now, proposal.date, proposal.slot)) {
          throw new AppError("not-allowed-now", { fields: ["preferredDate"] });
        }
        save(
          { scheduledDate: proposal.date, timeSlot: proposal.slot, rescheduleProposal: null },
          null,
          visibleUntil(now, proposal.date, proposal.slot),
        );
        tellOther("booking_time_accepted", { date: proposal.date, slot: proposal.slot });
        return { status: "confirmed" };
      }
    }
  },
};

const cancelInput = z.strictObject({
  bookingId,
  reasonCode: z.enum([...BOOKING_RULES.customerCancelReasons, ...BOOKING_RULES.workerCancelReasons]),
});

export const cancelBookingOptions: UserCallOptions<typeof cancelInput> = {
  name: "cancelBooking",
  access: "user",
  input: cancelInput,
  handler: async (context) => {
    const { input, now, db, tx, uid, user } = context;
    const id = input.bookingId;
    const { booking, role, isRepeated, time, save, tellOther } = await openBooking(context, id, "cancel");
    if (isRepeated) {
      return { status: "cancelled" };
    }
    const reasons: readonly string[] =
      role === "customer" ? BOOKING_RULES.customerCancelReasons : BOOKING_RULES.workerCancelReasons;
    if (!reasons.includes(input.reasonCode)) {
      throw new AppError("invalid-input", { fields: ["reasonCode"] });
    }
    const isNoShow = input.reasonCode.startsWith("no_show");
    if (isNoShow && now < slotEnd(time.date, time.slot)) {
      // The other person can still come.
      throw new AppError("not-allowed-now", { fields: ["scheduledDate"] });
    }
    // Saying that nobody came is not a late cancellation of one's own.
    const isLate =
      !isNoShow && now.getTime() > slotStart(time.date, time.slot).getTime() - LATE_HOURS * HOUR;

    const workerId = String(booking["workerId"]);
    const counted =
      role === "worker" && isLate ? "lateCancels" : input.reasonCode === "no_show_worker" ? "noShowClaims" : null;
    const statsRef = db.doc(`workers/${workerId}/private/stats`);
    const workerRef = db.doc(`workers/${workerId}`);
    const stats = counted ? (await tx.get(statsRef)).data() : undefined;
    const worker = counted ? (await tx.get(workerRef)).data() : undefined;

    save(
      {
        status: "cancelled",
        cancelledAt: now,
        cancelledBy: role,
        cancelReason: input.reasonCode,
        isLateCancel: isLate,
        rescheduleProposal: null,
      },
      input.reasonCode,
      visibleUntil(now, time.date, time.slot),
    );
    if (counted && worker) {
      const result = countForWorker(stats, counted, now);
      tx.set(statsRef, result.stats);
      if (Object.keys(result.worker).length > 0) {
        tx.update(workerRef, result.worker);
      }
    }
    if (role === "customer" && isLate) {
      tx.update(db.doc(`users/${uid}`), withLateCancel(user));
    }
    tellOther(isNoShow ? "booking_no_show" : "booking_cancelled");
    return { status: "cancelled" };
  },
};

/** Reads now; the returned function counts the finished work for the worker. */
export async function prepareCompletion(
  { db, tx }: { db: Firestore; tx: Transaction },
  booking: JobData,
): Promise<(now: Date) => void> {
  const workerRef = db.doc(`workers/${String(booking["workerId"])}`);
  const statsRef = db.doc(`workers/${String(booking["workerId"])}/private/stats`);
  const worker = (await tx.get(workerRef)).data();
  const stats = (await tx.get(statsRef)).data();
  return (now) => {
    if (worker) {
      const result = countForWorker(stats, "completed", now);
      tx.set(statsRef, result.stats);
      tx.update(workerRef, result.worker);
    }
  };
}

export const updateBookingStatus = secureCallable(updateBookingStatusOptions);
export const cancelBooking = secureCallable(cancelBookingOptions);
