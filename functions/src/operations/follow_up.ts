import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { coversZone } from "../core/staff.js";
import { userId } from "../support/blocks.js";

const followUpInput = z.strictObject({
  enquiryId: userId,
  /** For example "Worker answers in the evening". */
  note: z.string().trim().min(3).max(500),
});

/** Remembers a call about an unanswered enquiry, so nobody calls twice. */
export const noteFollowUpOptions: StaffCallOptions<typeof followUpInput> = {
  name: "noteFollowUp",
  access: "staff",
  permission: "enquiries.view",
  input: followUpInput,
  handler: async (context) => {
    const { input, db, tx, now, staff } = context;
    const ref = db.doc(`enquiries/${input.enquiryId}`);
    const enquiry = (await tx.get(ref)).data();
    if (!enquiry) {
      throw new AppError("not-found");
    }
    if (!coversZone(staff, String(enquiry["zoneId"]))) {
      throw new AppError("permission-denied", { fields: ["zoneId"] });
    }
    // Both people can read the enquiry, so it holds only the time.
    tx.update(ref, { followedUpAt: now });
    tx.set(db.collection(`enquiries/${input.enquiryId}/events`).doc(), {
      type: "follow_up",
      actorId: staff.uid,
      actorRole: "staff",
      at: now,
      note: input.note,
    });
    context.audit({
      action: "enquiry.follow_up",
      targetType: "enquiries",
      targetId: input.enquiryId,
      reason: input.note,
    });
    return { followedUp: true };
  },
};

export const noteFollowUp = secureCallable(noteFollowUpOptions);
