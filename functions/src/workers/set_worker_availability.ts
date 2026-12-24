import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";
import { firebasePhotoFiles, type PhotoFiles } from "./photo_files.js";
import { prepareQueue } from "./review_queue.js";
import { isListable, readOwnWorker, toMillis, workerRef } from "./worker_record.js";

const DAY = 24 * 60 * 60 * 1000;

const availabilityInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.enum(["available", "busy"]) }),
  z.strictObject({
    action: z.literal("off"),
    /** The first working day again, in India. Null means "until I change it". */
    availableFrom: z.iso.date().nullable(),
  }),
  /** Paused workers are hidden from search but keep their profile. */
  z.strictObject({ action: z.enum(["pause", "resume"]) }),
]);

export const setWorkerAvailabilityOptions = (
  files: PhotoFiles,
): UserCallOptions<typeof availabilityInput> => ({
  name: "setWorkerAvailability",
  access: "user",
  input: availabilityInput,
  rateLimit: "setWorkerAvailability",
  handler: async (context) => {
    const { input, tx, now } = context;
    if (input.action === "resume" && (await endServedSuspension(context, files))) {
      return { accountStatus: "active" };
    }
    const worker = await readOwnWorker(context);
    if (input.action === "pause" || input.action === "resume") {
      const accountStatus = input.action === "pause" ? "paused" : "active";
      tx.update(workerRef(context), {
        accountStatus,
        isListed: isListable({ ...worker, accountStatus }),
        updatedAt: now,
      });
      return { accountStatus };
    }
    const from =
      input.action === "off" && input.availableFrom
        ? new Date(`${input.availableFrom}T00:00:00+05:30`)
        : null;
    // Yesterday or in three years is a typing mistake, not a plan.
    const isPlausible =
      from !== null && from.getTime() > now.getTime() && from.getTime() < now.getTime() + 180 * DAY;
    tx.update(workerRef(context), {
      availability: input.action,
      availableFrom: isPlausible ? from : null,
      updatedAt: now,
    });
    return { availability: input.action };
  },
});

/**
 * A suspension with an end date is over when that date has passed. The worker
 * then returns with one tap, so no job has to run every hour.
 */
async function endServedSuspension(
  context: CallContext<unknown>,
  files: PhotoFiles,
): Promise<boolean> {
  const { db, tx, uid, now } = context;
  const worker = (await tx.get(workerRef(context))).data();
  if (worker?.["accountStatus"] !== "suspended") {
    return false;
  }
  const statusRef = db.doc(`workers/${uid}/private/status`);
  const status = (await tx.get(statusRef)).data() ?? {};
  const until = toMillis(status["suspendedUntil"]);
  if (until === 0 || until > now.getTime()) {
    return false;
  }
  const saveQueue = await prepareQueue(context, uid, worker["homeAreaId"]);
  await files.show(uid);
  const active = { ...worker, accountStatus: "active" };
  const cleared = {
    statusReasonCode: null,
    messageToWorker: null,
    suspendedUntil: null,
    wasPaused: false,
    appealNote: null,
    appealStatus: null,
  };
  tx.update(workerRef(context), {
    accountStatus: "active",
    isListed: isListable(active),
    updatedAt: now,
  });
  tx.update(statusRef, { ...cleared, updatedAt: now });
  saveQueue(active, { ...status, ...cleared }, now);
  return true;
}

export const setWorkerAvailability = secureCallable(
  setWorkerAvailabilityOptions(firebasePhotoFiles),
);
