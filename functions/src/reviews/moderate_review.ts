import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { requireZone } from "../workers/staff_worker.js";
import type { WorkerData } from "../workers/worker_record.js";
import { changeTotals, countedStars } from "./rating_totals.js";
import { REVIEW_RULES } from "./review_rules.js";

const common = {
  reviewId: z.string().regex(/^[A-Za-z0-9_-]{3,128}$/),
  /** For the audit log, never for the two people. */
  note: z.string().trim().min(3).max(500),
};

const moderationInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("publish"), ...common }),
  z.strictObject({ action: z.literal("remove"), ...common, reasonCode: z.enum(REVIEW_RULES.removeReasons) }),
  z.strictObject({ action: z.literal("remove_reply"), ...common }),
]);

/** Staff never change words or stars. They only decide what is shown. */
export const moderateReviewOptions: StaffCallOptions<typeof moderationInput> = {
  name: "moderateReview",
  access: "staff",
  permission: "reviews.moderate",
  input: moderationInput,
  handler: async (context) => {
    const { input, db, tx, now, requestId } = context;
    const ref = db.doc(`reviews/${input.reviewId}`);
    const review = (await tx.get(ref)).data();
    if (!review) {
      throw new AppError("not-found");
    }
    const workerId = String(review["workerId"]);
    const workerRef = db.doc(`workers/${workerId}`);
    const worker = (await tx.get(workerRef)).data();
    await requireZone(context, worker?.["homeAreaId"]);

    const changes: WorkerData = {};
    switch (input.action) {
      case "publish":
        if (review["status"] === "published") {
          throw new AppError("not-allowed-now", { fields: ["status"] });
        }
        Object.assign(changes, { status: "published", heldFor: null, removeReason: null });
        break;
      case "remove":
        if (review["status"] === "removed") {
          throw new AppError("not-allowed-now", { fields: ["status"] });
        }
        Object.assign(changes, {
          status: "removed",
          heldFor: null,
          removeReason: input.reasonCode,
          editableUntil: now,
        });
        break;
      case "remove_reply":
        if (!review["reply"]) {
          throw new AppError("not-allowed-now", { fields: ["reply"] });
        }
        Object.assign(changes, { reply: null, replyRemoved: true });
        break;
    }

    const after = { ...review, ...changes };
    tx.update(ref, { ...changes, updatedAt: now });
    const [remove, add] = [countedStars(review), countedStars(after)];
    if (worker && remove !== add) {
      tx.update(workerRef, changeTotals(worker, { remove, add }));
    }
    context.audit({
      action: `review.${input.action}`,
      targetType: "reviews",
      targetId: input.reviewId,
      reason: input.action === "remove" ? `${input.reasonCode}: ${input.note}` : input.note,
      before: summary(review),
      after: summary(after),
    });
    if (input.action === "publish") {
      context.notify({
        uid: workerId,
        type: "review_received",
        target: { kind: "own_reviews", id: input.reviewId },
        state: requestId,
      });
    } else {
      const isReply = input.action === "remove_reply";
      context.notify({
        uid: isReply ? workerId : String(review["customerId"]),
        type: isReply ? "reply_removed" : "review_removed",
        target: { kind: isReply ? "own_reviews" : "sent_enquiry", id: input.reviewId },
        state: requestId,
      });
    }
    return { status: String(after["status"]) };
  },
};

const summary = (review: WorkerData): WorkerData => ({
  workerId: review["workerId"],
  status: review["status"],
  rating: review["rating"],
  comment: review["comment"] ?? null,
  reply: (review["reply"] as { text?: string } | null)?.text ?? null,
});

export const moderateReview = secureCallable(moderateReviewOptions);
