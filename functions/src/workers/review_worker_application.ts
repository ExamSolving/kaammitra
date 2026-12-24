import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { firebasePhotoFiles, type PhotoFiles } from "./photo_files.js";
import { openWorker } from "./staff_worker.js";
import { removeAll } from "./worker_photos.js";
import { isExplained, messageToWorker, WORKER_REASONS } from "./worker_reasons.js";
import { isListable, missingParts, toMillis, type WorkerData } from "./worker_record.js";

const uid = z.string().regex(/^[A-Za-z0-9_-]{3,128}$/);
/** For staff only. The worker never sees it. */
const note = z.string().trim().max(500);
const refusal = { uid, reasonCode: z.enum(WORKER_REASONS.review), message: messageToWorker, note };
/** Milliseconds of the last change that the staff member has looked at. */
const seenAt = z.int().positive();

const reviewInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("approve"),
    uid,
    /** All checks of the product requirements, section 7. */
    checklist: z.strictObject({
      phoneReached: z.literal(true),
      faceMatches: z.literal(true),
      identitySeen: z.literal(true),
      localityConfirmed: z.literal(true),
      workConfirmed: z.literal(true),
    }),
    /** Only the kind of document is kept, never its number or a picture. */
    idType: z.enum(["aadhaar", "voter_id", "driving_licence", "pan", "passport", "other"]),
    method: z.enum(["in_person", "video"]),
    note,
  }),
  z.strictObject({ action: z.literal("request_changes"), ...refusal }),
  z.strictObject({ action: z.literal("reject"), ...refusal }),
  z.strictObject({ action: z.literal("approve_changes"), uid, seenAt, note }),
  z.strictObject({ action: z.literal("refuse_changes"), ...refusal, seenAt }),
]);

export const reviewWorkerApplicationOptions = (
  files: PhotoFiles,
): StaffCallOptions<typeof reviewInput> => ({
  name: "reviewWorkerApplication",
  access: "staff",
  permission: "workers.review",
  input: reviewInput,
  handler: async (context) => {
    const { input, now, staff } = context;
    if ("reasonCode" in input && !isExplained(input)) {
      throw new AppError("invalid-input", { fields: ["message"] });
    }
    const { worker, status, save } = await openWorker(context, input.uid);
    if (worker["accountStatus"] === "suspended" || worker["accountStatus"] === "banned") {
      throw new AppError("not-allowed-now", { fields: ["accountStatus"] });
    }
    const verificationStatus = worker["verificationStatus"];

    if (input.action === "approve_changes" || input.action === "refuse_changes") {
      const pending = (status["pendingChanges"] ?? {}) as WorkerData;
      if (verificationStatus !== "approved" || Object.keys(pending).length === 0) {
        throw new AppError("not-allowed-now", { fields: ["pendingChanges"] });
      }
      // Never publish something that nobody has looked at.
      if (toMillis(status["updatedAt"]) !== input.seenAt) {
        throw new AppError("not-allowed-now", { fields: ["seenAt"] });
      }
      const isAccepted = input.action === "approve_changes";
      const unused = isAccepted ? worker : pending;
      if ("photoPath" in pending) {
        context.afterCommit(() => removeAll(files, [unused["photoPath"], unused["thumbPath"]]));
      }
      save({
        action: isAccepted ? "changes_approved" : "changes_refused",
        ...(isAccepted && { worker: pending }),
        // A map would be merged, so every handled field is written as well.
        status: {
          pendingChanges: {},
          statusReasonCode: isAccepted ? null : input.reasonCode,
          messageToWorker: isAccepted ? null : input.message || null,
        },
        reason: reasonText(input),
        details: { fields: Object.keys(pending) },
      });
      return { verificationStatus };
    }

    if (verificationStatus !== "submitted") {
      throw new AppError("not-allowed-now", { fields: ["verificationStatus"] });
    }
    const decision = { decidedAt: now, checkedBy: staff.uid, notes: input.note || null };

    if (input.action === "approve") {
      const missing = missingParts(worker);
      if (missing.length > 0) {
        throw new AppError("invalid-input", { fields: missing });
      }
      const approved = { verificationStatus: "approved", badges: ["verified"] };
      save({
        action: "approved",
        worker: { ...approved, isListed: isListable({ ...worker, ...approved }) },
        status: { statusReasonCode: null, messageToWorker: null },
        verification: {
          ...decision,
          rejectionReason: null,
          checklist: input.checklist,
          idType: input.idType,
          idSeenAt: now,
          method: input.method,
        },
        reason: reasonText(input),
        details: { idType: input.idType, method: input.method },
      });
      return approved;
    }

    const next = input.action === "reject" ? "rejected" : "changes_requested";
    save({
      action: next,
      worker: { verificationStatus: next, isListed: false },
      status: { statusReasonCode: input.reasonCode, messageToWorker: input.message || null },
      verification: { ...decision, rejectionReason: input.reasonCode },
      reason: reasonText(input),
    });
    return { verificationStatus: next };
  },
});

/** The audit log needs a reason. The note comes first, because it says most. */
function reasonText(input: { note: string; reasonCode?: string }): string {
  return [input.reasonCode, input.note].filter(Boolean).join(": ") || "All checks passed";
}

export const reviewWorkerApplication = secureCallable(
  reviewWorkerApplicationOptions(firebasePhotoFiles),
);
