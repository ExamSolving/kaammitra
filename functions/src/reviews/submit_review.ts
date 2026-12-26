import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { zoneOf } from "../workers/review_queue.js";
import { publicText } from "../workers/worker_fields.js";
import { toMillis } from "../workers/worker_record.js";
import { changeTotals, countedStars, type Stars } from "./rating_totals.js";
import { hasInsult, REVIEW_RULES, USUAL_REVIEWS_PER_PAIR } from "./review_rules.js";

const HOUR = 60 * 60 * 1000;
const GOOD_FROM = 4;

const reviewInput = z
  .strictObject({
    bookingId: z.string().regex(/^[A-Za-z0-9_-]{3,128}$/),
    rating: z.int().min(1).max(5),
    tags: z
      .array(z.enum([...REVIEW_RULES.goodTags, ...REVIEW_RULES.badTags]))
      .max(4)
      .refine((tags) => new Set(tags).size === tags.length),
    comment: publicText(REVIEW_RULES.maxComment),
  })
  .refine(
    ({ rating, tags }) => {
      const fitting: readonly string[] = rating >= GOOD_FROM ? REVIEW_RULES.goodTags : REVIEW_RULES.badTags;
      return tags.every((tag) => fitting.includes(tag));
    },
    { path: ["tags"] },
  );

/** The first review of a finished job, or its one correction. */
export const submitReviewOptions: UserCallOptions<typeof reviewInput> = {
  name: "submitReview",
  access: "user",
  input: reviewInput,
  rateLimit: "submitReview",
  handler: async (context) => {
    const { input, db, tx, uid, now } = context;
    const id = input.bookingId;
    const bookingRef = db.doc(`bookings/${id}`);
    // The same ID as the booking, so there can never be a second review.
    const reviewRef = db.doc(`reviews/${id}`);
    const booking = (await tx.get(bookingRef)).data();
    if (booking?.["customerId"] !== uid) {
      throw new AppError("not-found");
    }
    if (booking["status"] !== "completed") {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    const saved = (await tx.get(reviewRef)).data();
    if (saved) {
      if (saved["status"] === "removed" || toMillis(saved["editableUntil"]) <= now.getTime()) {
        throw new AppError("not-allowed-now", { fields: ["editableUntil"] });
      }
    } else if (now.getTime() - toMillis(booking["completedAt"]) > REVIEW_RULES.daysToReview * 24 * HOUR) {
      throw new AppError("not-allowed-now", { fields: ["completedAt"] });
    }

    const workerId = String(booking["workerId"]);
    const workerRef = db.doc(`workers/${workerId}`);
    const worker = (await tx.get(workerRef)).data();
    const byPair = await tx.get(
      db
        .collection("reviews")
        .where("customerId", "==", uid)
        .where("workerId", "==", workerId)
        .limit(USUAL_REVIEWS_PER_PAIR + 1),
    );
    const others = byPair.docs.filter((item) => item.id !== id).length;
    const zoneId = await zoneOf(context, worker?.["homeAreaId"]);
    const heldFor = hasInsult(input.comment) ? "words" : others >= USUAL_REVIEWS_PER_PAIR ? "repeat" : null;

    const review = {
      workerId,
      customerId: uid,
      serviceId: booking["serviceId"],
      // The worker's town, because its staff decide.
      zoneId,
      customerFirstName: booking["customerFirstName"],
      workerName: booking["workerName"] ?? "",
      rating: input.rating,
      tags: input.tags,
      comment: input.comment === "" ? null : input.comment,
      // An answer to other words would be misleading.
      reply: null,
      replyRemoved: false,
      status: heldFor ? "held" : "published",
      heldFor,
      removeReason: null,
      // The second version is the last one.
      editableUntil: saved ? now : new Date(now.getTime() + REVIEW_RULES.hoursToEdit * HOUR),
      isEdited: saved !== undefined,
      createdAt: saved?.["createdAt"] ?? now,
      updatedAt: now,
      schemaVersion: 1,
    };
    tx.set(reviewRef, review);
    if (!saved) {
      tx.update(bookingRef, { reviewId: id, updatedAt: now });
    }
    const [remove, add] = [countedStars(saved), countedStars(review)] as [Stars | null, Stars | null];
    if (worker && remove !== add) {
      // Changes the ranking through syncWorkerListing.
      tx.update(workerRef, changeTotals(worker, { remove, add }));
    }
    if (add !== null && remove === null) {
      context.notify({
        uid: workerId,
        type: "review_received",
        target: { kind: "own_reviews", id },
        state: context.requestId,
      });
    }
    return { status: review.status };
  },
};

export const submitReview = secureCallable(submitReviewOptions);
