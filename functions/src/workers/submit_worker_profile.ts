import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { prepareQueue } from "./review_queue.js";
import { missingParts, readOwnWorker, toMillis, workerRef } from "./worker_record.js";

/** Raise it when the text on the last registration step changes its meaning. */
const LISTING_CONSENT_VERSION = 1;
const REAPPLY_AFTER_DAYS = 30;

const submitInput = z.strictObject({
  /** Details are true, and customers who sign in may see the phone number. */
  agrees: z.literal(true),
  language: z.enum(["hi", "en"]),
});

export const submitWorkerProfileOptions: UserCallOptions<typeof submitInput> = {
  name: "submitWorkerProfile",
  access: "user",
  input: submitInput,
  rateLimit: "submitWorkerProfile",
  handler: async (context) => {
    const { db, tx, uid, now, input } = context;
    const worker = await readOwnWorker(context);
    const status = worker["verificationStatus"];
    const verificationRef = db.doc(`workers/${uid}/private/verification`);
    const decidedAt: unknown = (await tx.get(verificationRef)).data()?.["decidedAt"];
    const saveQueue = await prepareQueue(context, uid, worker["homeAreaId"]);

    if (status === "submitted" || status === "approved") {
      throw new AppError("not-allowed-now");
    }
    if (status === "rejected") {
      const readyAt = toMillis(decidedAt) + REAPPLY_AFTER_DAYS * 24 * 60 * 60 * 1000;
      if (now.getTime() < readyAt) {
        throw new AppError("not-allowed-now", {
          retryAfterSeconds: Math.ceil((readyAt - now.getTime()) / 1000),
        });
      }
    }
    const missing = missingParts(worker);
    if (missing.length > 0) {
      throw new AppError("invalid-input", { fields: missing });
    }

    tx.update(workerRef(context), { verificationStatus: "submitted", updatedAt: now });
    saveQueue({ ...worker, verificationStatus: "submitted" }, {}, now);
    tx.set(verificationRef, { submittedAt: now, updatedAt: now, schemaVersion: 1 }, { merge: true });
    tx.set(db.doc(`users/${uid}/consents/worker_listing_${LISTING_CONSENT_VERSION}`), {
      noticeId: "worker_listing",
      version: LISTING_CONSENT_VERSION,
      language: input.language,
      acceptedAt: now,
      withdrawnAt: null,
      isAdult: true,
      schemaVersion: 1,
    });
    return { verificationStatus: "submitted" };
  },
};

export const submitWorkerProfile = secureCallable(submitWorkerProfileOptions);
