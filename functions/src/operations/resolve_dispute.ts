import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { coversZone } from "../core/staff.js";
import { visibleUntil } from "../jobs/booking_record.js";
import { prepareCompletion, saveBooking } from "../jobs/change_booking.js";
import { toCustomer, toWorker } from "../jobs/enquiry_record.js";
import type { TimeSlot } from "../jobs/enquiry_rules.js";
import { countForWorker } from "../jobs/worker_stats.js";
import { userId } from "../support/blocks.js";
import { OPERATION_RULES } from "./operation_rules.js";

const disputeInput = z.strictObject({
  bookingId: userId,
  outcome: z.enum(OPERATION_RULES.disputeOutcomes),
  /** What both people said. For staff only. */
  note: z.string().trim().min(3).max(500),
});

/** The last word about a complaint, after talking to both people. */
export const resolveBookingDisputeOptions: StaffCallOptions<typeof disputeInput> = {
  name: "resolveBookingDispute",
  access: "staff",
  permission: "bookings.resolve",
  input: disputeInput,
  handler: async (context) => {
    const { input, db, tx, now, staff, requestId } = context;
    const id = input.bookingId;
    const booking = (await tx.get(db.doc(`bookings/${id}`))).data();
    if (!booking) {
      throw new AppError("not-found");
    }
    if (!coversZone(staff, String(booking["zoneId"]))) {
      throw new AppError("permission-denied", { fields: ["zoneId"] });
    }
    if (booking["status"] !== "disputed") {
      // The customer may have said that it is settled.
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    const workerId = String(booking["workerId"]);
    const statsRef = db.doc(`workers/${workerId}/private/stats`);
    const workerRef = db.doc(`workers/${workerId}`);
    const isCompleted = input.outcome === "completed";
    const complete = isCompleted ? await prepareCompletion({ db, tx }, booking) : null;
    const isFault = input.outcome === "worker_fault";
    const worker = isFault ? (await tx.get(workerRef)).data() : undefined;
    const stats = isFault ? (await tx.get(statsRef)).data() : undefined;

    saveBooking(
      { db, tx },
      id,
      isCompleted
        ? { status: "completed", completedAt: now, completionType: "staff" }
        : { status: "cancelled", cancelledAt: now, cancelledBy: "staff", cancelReason: "staff_decision" },
      { type: "decide", actorId: staff.uid, actorRole: "staff", note: `${input.outcome}: ${input.note}` },
      now,
      visibleUntil(now, String(booking["scheduledDate"]), booking["timeSlot"] as TimeSlot),
    );
    complete?.(now);
    if (worker) {
      // Counts like a late cancellation in the ranking.
      const result = countForWorker(stats, "lateCancels", now);
      tx.set(statsRef, result.stats);
      if (Object.keys(result.worker).length > 0) {
        tx.update(workerRef, result.worker);
      }
    }
    for (const person of [toCustomer(booking, id), toWorker(booking, id)]) {
      context.notify({ ...person, type: "booking_decided", state: requestId });
    }
    const status = isCompleted ? "completed" : "cancelled";
    context.audit({
      action: "booking.decide",
      targetType: "bookings",
      targetId: id,
      reason: `${input.outcome}: ${input.note}`,
      before: { status: "disputed", disputeReason: booking["disputeReason"] ?? null },
      after: { status, workerId },
    });
    return { status };
  },
};

export const resolveBookingDispute = secureCallable(resolveBookingDisputeOptions);
