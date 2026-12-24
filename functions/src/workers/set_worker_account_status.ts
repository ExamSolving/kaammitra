import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions, StaffContext } from "../core/secure_call.js";
import { hasPermission, STAFF_ROLES, type StaffRole } from "../core/staff.js";
import { firebasePhotoFiles, type PhotoFiles } from "./photo_files.js";
import { openWorker } from "./staff_worker.js";
import { isExplained, messageToWorker, WORKER_REASONS } from "./worker_reasons.js";
import { isListable, type WorkerData } from "./worker_record.js";

const MODERATOR_MAX_DAYS = 7;
const DAY = 24 * 60 * 60 * 1000;

const common = {
  uid: z.string().regex(/^[A-Za-z0-9_-]{3,128}$/),
  message: messageToWorker,
  /** What happened and how it is known. For staff only. */
  note: z.string().trim().min(3).max(500),
};
const reasonCode = z.enum(WORKER_REASONS.account);

const accountInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("suspend"),
    ...common,
    reasonCode,
    /** Null means until staff decide again. */
    days: z.int().min(1).max(365).nullable(),
  }),
  z.strictObject({ action: z.literal("ban"), ...common, reasonCode }),
  z.strictObject({ action: z.literal("reinstate"), ...common }),
  z.strictObject({ action: z.literal("refuse_appeal"), ...common }),
]);

const rank = (role: unknown) => STAFF_ROLES.indexOf(role as StaffRole);

export const setWorkerAccountStatusOptions = (
  files: PhotoFiles,
): StaffCallOptions<typeof accountInput> => ({
  name: "setWorkerAccountStatus",
  access: "staff",
  permission: "workers.suspend",
  input: accountInput,
  handler: async (context) => {
    const { input, now, staff } = context;
    if ("reasonCode" in input && !isExplained(input)) {
      throw new AppError("invalid-input", { fields: ["message"] });
    }
    const { worker, status, verification, save } = await openWorker(context, input.uid);
    const accountStatus = worker["accountStatus"];
    const isStopped = accountStatus === "suspended" || accountStatus === "banned";
    const message = input.message || null;

    if ((accountStatus === "banned" || input.action === "ban") && !hasPermission(staff.role, "workers.ban")) {
      throw new AppError("permission-denied", { fields: ["ban"] });
    }
    // A moderator cannot soften what an admin has decided.
    if (isStopped && rank(staff.role) < rank(verification["suspendedByRole"])) {
      throw new AppError("permission-denied", { fields: ["suspendedBy"] });
    }

    switch (input.action) {
      case "suspend":
      case "ban": {
        const days = input.action === "suspend" ? input.days : null;
        if (accountStatus === "banned") {
          throw new AppError("not-allowed-now", { fields: ["accountStatus"] });
        }
        if (staff.role === "moderator" && (days === null || days > MODERATOR_MAX_DAYS)) {
          throw new AppError("permission-denied", { fields: ["days"] });
        }
        const next = input.action === "ban" ? "banned" : "suspended";
        // Repeating it is allowed: it corrects the reason or the time.
        context.afterCommit(() => files.hide(input.uid), { isRequired: true });
        save({
          action: next,
          worker: { accountStatus: next, isListed: false },
          status: {
            statusReasonCode: input.reasonCode,
            messageToWorker: message,
            suspendedUntil: days === null ? null : new Date(now.getTime() + days * DAY),
            wasPaused: isStopped ? status["wasPaused"] === true : accountStatus === "paused",
            appealNote: null,
            appealStatus: null,
            appealDecidedAt: null,
          },
          verification: { suspendedBy: staff.uid, suspendedByRole: staff.role, suspendedAt: now },
          reason: `${input.reasonCode}: ${input.note}`,
          details: { days },
        });
        return { accountStatus: next };
      }
      case "reinstate": {
        if (!isStopped) {
          throw new AppError("not-allowed-now", { fields: ["accountStatus"] });
        }
        if (status["appealStatus"] === "open") {
          await requireSecondPerson(context, verification);
        }
        // Before saving, so that a listed worker never has missing pictures.
        await files.show(input.uid);
        const next = status["wasPaused"] === true ? "paused" : "active";
        save({
          action: "reinstated",
          worker: {
            accountStatus: next,
            isListed: isListable({ ...worker, accountStatus: next }),
          },
          status: {
            statusReasonCode: null,
            messageToWorker: message,
            suspendedUntil: null,
            wasPaused: false,
            appealNote: null,
            appealStatus: null,
            appealDecidedAt: null,
          },
          verification: { suspendedBy: null, suspendedByRole: null, suspendedAt: null },
          reason: input.note,
        });
        return { accountStatus: next };
      }
      case "refuse_appeal": {
        if (!isStopped || status["appealStatus"] !== "open") {
          throw new AppError("not-allowed-now", { fields: ["appealStatus"] });
        }
        await requireSecondPerson(context, verification);
        save({
          action: "appeal_refused",
          status: { appealStatus: "refused", appealDecidedAt: now, messageToWorker: message },
          reason: input.note,
        });
        return { accountStatus };
      }
    }
  },
});

/** Nobody decides about an appeal against the own decision, if others can. */
async function requireSecondPerson(
  { db, tx, staff }: StaffContext<unknown>,
  verification: WorkerData,
): Promise<void> {
  if (verification["suspendedBy"] !== staff.uid) {
    return;
  }
  const team = await tx.get(db.collection("admin_users").where("status", "==", "active").limit(50));
  const needed = rank(verification["suspendedByRole"]);
  if (team.docs.some((member) => member.id !== staff.uid && rank(member.data()["role"]) >= needed)) {
    throw new AppError("not-allowed-now", { fields: ["secondPerson"] });
  }
}

export const setWorkerAccountStatus = secureCallable(
  setWorkerAccountStatusOptions(firebasePhotoFiles),
  { timeoutSeconds: 120 },
);
