import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { readEntryLimits } from "../plans/rights.js";
import { firebasePhotoFiles, makePhotos, type PhotoFiles } from "./photo_files.js";
import { prepareQueue } from "./review_queue.js";
import { readOwnWorker, workerRef, type WorkerData } from "./worker_record.js";

/** 3 MB as base64. The app sends about 200 KB. */
const image = z.base64().min(100).max(4_200_000);

const photoInput = z.discriminatedUnion("purpose", [
  z.strictObject({ purpose: z.literal("profile"), image }),
  z.strictObject({
    purpose: z.literal("portfolio"),
    image,
    /** One of the worker's own services. */
    serviceId: z.string().max(41),
  }),
]);

export const saveWorkerPhotoOptions = (files: PhotoFiles): UserCallOptions<typeof photoInput> => ({
  name: "saveWorkerPhoto",
  access: "user",
  input: photoInput,
  rateLimit: "uploadImage",
  handler: async (context) => {
    const { input, tx, db, uid, now, requestId } = context;
    const worker = await readOwnWorker(context);
    const status = worker["verificationStatus"];
    const count = typeof worker["photoCount"] === "number" ? worker["photoCount"] : 0;

    if (input.purpose === "profile" && status === "submitted") {
      throw new AppError("not-allowed-now", { fields: ["photoPath"] });
    }
    if (input.purpose === "portfolio") {
      const limits = await readEntryLimits(context, uid, worker, now);
      if (count >= limits.portfolio) {
        throw new AppError("not-allowed-now", { fields: ["photos"] });
      }
      if (!(worker["serviceIds"] as string[]).includes(input.serviceId)) {
        throw new AppError("invalid-input", { fields: ["serviceId"] });
      }
    }

    const statusRef = db.doc(`workers/${uid}/private/status`);
    const needsReview = input.purpose === "profile" && status === "approved";
    const review = needsReview ? ((await tx.get(statusRef)).data() ?? {}) : {};
    const saveQueue = needsReview ? await prepareQueue(context, uid, worker["homeAreaId"]) : null;

    const { full, thumb } = await makePhotos(Buffer.from(input.image, "base64"), input.purpose);
    // The same request always writes the same files, so running this block
    // again leaves nothing behind. Nobody can guess the request ID.
    const photoId = requestId;
    const folder = `workers/${uid}/${input.purpose}`;
    const photo = { path: `${folder}/${photoId}.jpg`, thumbPath: `${folder}/${photoId}_thumb.jpg` };
    await Promise.all([files.save(photo.path, full), files.save(photo.thumbPath, thumb)]);

    if (input.purpose === "portfolio") {
      tx.create(db.doc(`workers/${uid}/portfolio/${photoId}`), {
        ...photo,
        serviceId: input.serviceId,
        status: "visible",
        sortOrder: now.getTime(),
        createdAt: now,
        schemaVersion: 1,
      });
      tx.update(workerRef(context), { photoCount: count + 1, updatedAt: now });
      return { photoId, isPending: false };
    }

    const profilePhoto = { photoPath: photo.path, thumbPath: photo.thumbPath };
    if (saveQueue) {
      const waiting = (review["pendingChanges"] ?? {}) as WorkerData;
      const pendingChanges = { ...waiting, ...profilePhoto };
      tx.update(statusRef, {
        pendingChanges,
        statusReasonCode: null,
        messageToWorker: null,
        updatedAt: now,
      });
      saveQueue(worker, { ...review, pendingChanges }, now);
      // An earlier picture that nobody has looked at yet.
      context.afterCommit(() => removeAll(files, [waiting["photoPath"], waiting["thumbPath"]]));
      return { photoId, isPending: true };
    }
    tx.update(workerRef(context), { ...profilePhoto, updatedAt: now });
    context.afterCommit(() => removeAll(files, [worker["photoPath"], worker["thumbPath"]]));
    return { photoId, isPending: false };
  },
});

const deleteInput = z.strictObject({ photoId: z.string().regex(/^[A-Za-z0-9-]{16,64}$/) });

export const deleteWorkerPhotoOptions = (
  files: PhotoFiles,
): UserCallOptions<typeof deleteInput> => ({
  name: "deleteWorkerPhoto",
  access: "user",
  input: deleteInput,
  handler: async (context) => {
    const { input, tx, db, uid, now } = context;
    const worker = await readOwnWorker(context);
    const ref = db.doc(`workers/${uid}/portfolio/${input.photoId}`);
    const photo = (await tx.get(ref)).data();
    if (!photo) {
      throw new AppError("not-found");
    }
    tx.delete(ref);
    tx.update(workerRef(context), {
      photoCount: Math.max(0, Number(worker["photoCount"]) - 1),
      updatedAt: now,
    });
    context.afterCommit(() => removeAll(files, [photo["path"], photo["thumbPath"]]));
    return { deleted: true };
  },
});

export async function removeAll(files: PhotoFiles, paths: unknown[]): Promise<void> {
  await Promise.all(
    paths.filter((path): path is string => typeof path === "string").map((path) => files.remove(path)),
  );
}

/** A slow connection may need a minute to send a picture. */
const RUNTIME = { memory: "512MiB", timeoutSeconds: 120, concurrency: 8 } as const;

export const saveWorkerPhoto = secureCallable(saveWorkerPhotoOptions(firebasePhotoFiles), RUNTIME);
export const deleteWorkerPhoto = secureCallable(deleteWorkerPhotoOptions(firebasePhotoFiles));
