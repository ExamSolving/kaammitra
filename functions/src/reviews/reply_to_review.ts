import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { publicText } from "../workers/worker_fields.js";
import { hasInsult, REVIEW_RULES } from "./review_rules.js";

const replyInput = z.strictObject({
  reviewId: z.string().regex(/^[A-Za-z0-9_-]{3,128}$/),
  text: publicText(REVIEW_RULES.maxReply)
    .min(2)
    .refine((text) => !hasInsult(text)),
});

/** One public answer of the worker, which cannot be changed. */
export const replyToReviewOptions: UserCallOptions<typeof replyInput> = {
  name: "replyToReview",
  access: "user",
  input: replyInput,
  rateLimit: "replyToReview",
  handler: async ({ input, db, tx, uid, now, notify }) => {
    const ref = db.doc(`reviews/${input.reviewId}`);
    const review = (await tx.get(ref)).data();
    if (review?.["workerId"] !== uid || review["status"] !== "published") {
      throw new AppError("not-found");
    }
    if (review["reply"] || review["replyRemoved"] === true) {
      throw new AppError("not-allowed-now", { fields: ["reply"] });
    }
    tx.update(ref, {
      reply: { text: input.text, at: now },
      // The customer cannot change what was answered.
      editableUntil: now,
      updatedAt: now,
    });
    notify({
      uid: String(review["customerId"]),
      type: "review_answered",
      target: { kind: "sent_enquiry", id: input.reviewId },
      state: "answered",
    });
    return { status: "published" };
  },
};

export const replyToReview = secureCallable(replyToReviewOptions);
