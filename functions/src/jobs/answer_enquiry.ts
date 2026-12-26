import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";
import { blockBetween } from "../support/blocks.js";
import { requireGoodStanding, toMillis } from "../workers/worker_record.js";
import { newBooking, newBookingContact, newBookingEvent } from "./booking_record.js";
import { prepareEnding, toCustomer, toWorker, type JobData } from "./enquiry_record.js";
import { ENQUIRY_RULES } from "./enquiry_rules.js";

const enquiryId = z.string().regex(/^[A-Za-z0-9_-]{3,128}$/);

/** Somebody else's enquiry looks the same as one that does not exist. */
async function readOwn(
  { db, tx, uid }: CallContext<unknown>,
  id: string,
  side: "customerId" | "workerId",
): Promise<JobData> {
  const enquiry = (await tx.get(db.doc(`enquiries/${id}`))).data();
  if (enquiry?.[side] !== uid) {
    throw new AppError("not-found");
  }
  return enquiry;
}

const answerInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("accept"), enquiryId }),
  z.strictObject({
    action: z.literal("decline"),
    enquiryId,
    reasonCode: z.enum(ENQUIRY_RULES.declineReasons),
  }),
]);

export const respondToEnquiryOptions: UserCallOptions<typeof answerInput> = {
  name: "respondToEnquiry",
  access: "user",
  input: answerInput,
  handler: async (context) => {
    const { input, db, tx, uid, now } = context;
    const id = input.enquiryId;
    const enquiry = await readOwn(context, id, "workerId");
    const wanted = input.action === "accept" ? "accepted" : "declined";
    if (enquiry["status"] === wanted) {
      // A second tap, or the answer to the first one got lost.
      return { status: wanted };
    }
    if (enquiry["status"] !== "pending") {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    if (toMillis(enquiry["expiresAt"]) <= now.getTime()) {
      throw new AppError("not-allowed-now", { fields: ["expiresAt"] });
    }
    const { customer, worker, end } = await prepareEnding(context, id, enquiry);

    if (input.action === "decline") {
      end({
        now,
        status: "declined",
        actorId: uid,
        actorRole: "worker",
        changes: { declineReason: input.reasonCode, respondedAt: now },
      });
      context.notify({ ...toCustomer(enquiry, id), type: "enquiry_declined", state: "declined" });
      return { status: "declined" };
    }

    requireGoodStanding(worker ?? {});
    const block = await blockBetween(context, uid, String(enquiry["customerId"]));
    if (block) {
      throw new AppError("not-allowed-now", { fields: [block === "own" ? "blocked" : "status"] });
    }
    const address = (await tx.get(db.doc(`enquiries/${id}/customer_only/address`))).data();
    const contact = (await tx.get(db.doc(`workers/${uid}/private/contact`))).data();
    if (customer?.["accountStatus"] !== "active" || !address) {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    end({
      now,
      status: "accepted",
      actorId: uid,
      actorRole: "worker",
      changes: { respondedAt: now, bookingId: id, bookingStatus: "confirmed" },
    });
    // The same ID as the enquiry, so there can never be a second booking.
    tx.create(db.doc(`bookings/${id}`), newBooking(id, enquiry, now));
    tx.create(
      db.doc(`bookings/${id}/contact/details`),
      newBookingContact(enquiry, customer, contact, address, now),
    );
    tx.create(
      db.doc(`bookings/${id}/events/created`),
      newBookingEvent({ type: "created", actorId: uid, actorRole: "worker" }, now),
    );
    context.notify({ ...toCustomer(enquiry, id), type: "enquiry_accepted", state: "accepted" });
    return { status: "accepted" };
  },
};

const cancelInput = z.strictObject({
  enquiryId,
  reasonCode: z.enum(ENQUIRY_RULES.cancelReasons),
});

export const cancelEnquiryOptions: UserCallOptions<typeof cancelInput> = {
  name: "cancelEnquiry",
  access: "user",
  input: cancelInput,
  handler: async (context) => {
    const { input, uid, now } = context;
    const id = input.enquiryId;
    const enquiry = await readOwn(context, id, "customerId");
    if (enquiry["status"] === "cancelled") {
      return { status: "cancelled" };
    }
    if (enquiry["status"] !== "pending") {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    const { end } = await prepareEnding(context, id, enquiry);
    end({
      now,
      status: "cancelled",
      actorId: uid,
      actorRole: "customer",
      changes: { cancelReason: input.reasonCode },
    });
    context.notify({ ...toWorker(enquiry, id), type: "enquiry_cancelled", state: "cancelled" });
    return { status: "cancelled" };
  },
};

export const respondToEnquiry = secureCallable(respondToEnquiryOptions);
export const cancelEnquiry = secureCallable(cancelEnquiryOptions);
