import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { z } from "zod";
import { firestore, secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions, UserCallOptions } from "../core/secure_call.js";
import { userId } from "../support/blocks.js";
import { isListable } from "../workers/worker_record.js";
import { firebaseAccountServices, type AccountServices } from "./account_services.js";
import { eraseAccount } from "./erase_account.js";

const DAY = 24 * 60 * 60 * 1000;
/** Time to change one's mind, or to notice that it was somebody else. */
export const WAIT_DAYS = 7;

const deletionInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("request"), source: z.enum(["app", "website"]) }),
  z.strictObject({ action: z.literal("cancel") }),
]);

export const requestAccountDeletionOptions: UserCallOptions<typeof deletionInput> = {
  name: "requestAccountDeletion",
  access: "user",
  input: deletionInput,
  handler: async (context) => {
    const { input, db, tx, uid, now, user, requestId } = context;
    const ref = db.doc(`deletion_requests/${uid}`);
    const workerRef = db.doc(`workers/${uid}`);
    const saved = (await tx.get(ref)).data();
    const worker = (await tx.get(workerRef)).data();
    const isPending = saved?.["status"] === "pending";

    if (input.action === "cancel") {
      if (!isPending) {
        // Cancelled already, or too late: then the account is blocked anyway.
        return { status: "cancelled" };
      }
      tx.update(ref, { status: "cancelled", blockedReason: null, updatedAt: now });
      if (saved["pausedWorker"] === true && worker?.["accountStatus"] === "paused") {
        const accountStatus = "active";
        tx.update(workerRef, {
          accountStatus,
          isListed: isListable({ ...worker, accountStatus }),
          updatedAt: now,
        });
      }
      return { status: "cancelled" };
    }

    if (isPending) {
      return { status: "pending" };
    }
    // New customers would only wait for somebody who is leaving.
    const pausedWorker = worker?.["accountStatus"] === "active";
    if (pausedWorker) {
      tx.update(workerRef, { accountStatus: "paused", isListed: false, updatedAt: now });
    }
    tx.set(ref, {
      status: "pending",
      requestedAt: now,
      requestedVia: input.source,
      scheduledFor: new Date(now.getTime() + WAIT_DAYS * DAY),
      blockedReason: null,
      skipsWait: false,
      pausedWorker,
      /** For staff who get a call about it. Removed at the end. */
      userName: user?.["displayName"] ?? "",
      phone: user?.["phone"] ?? null,
      completedAt: null,
      updatedAt: now,
      schemaVersion: 1,
    });
    context.notify({
      uid,
      type: "deletion_requested",
      target: { kind: "account_deletion", id: uid },
      state: requestId,
    });
    return { status: "pending" };
  },
};

const finishInput = z.strictObject({ uid: userId, note: z.string().trim().min(3).max(500) });

/** For a person who does not want to wait. Open jobs still come first. */
export const finishAccountDeletionOptions = (
  services: AccountServices,
): StaffCallOptions<typeof finishInput> => ({
  name: "finishAccountDeletion",
  access: "staff",
  permission: "accounts.delete",
  input: finishInput,
  handler: async (context) => {
    const { input, db, tx, now } = context;
    const ref = db.doc(`deletion_requests/${input.uid}`);
    const request = (await tx.get(ref)).data();
    if (!request) {
      throw new AppError("not-found");
    }
    if (request["status"] !== "pending" && request["status"] !== "processing") {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    tx.update(ref, { skipsWait: true, updatedAt: now });
    context.audit({
      action: "account.delete_now",
      targetType: "deletion_requests",
      targetId: input.uid,
      reason: input.note,
    });
    context.afterCommit(async () => void (await eraseAccount(db, services, input.uid, now)), {
      isRequired: true,
    });
    return { status: "started" };
  },
});

const AT_ONCE = 50;

/** Every night: what is due, and what was interrupted. */
export async function eraseDueAccounts(db: Firestore, services: AccountServices, now: Date) {
  const requests = db.collection("deletion_requests");
  const [due, started] = await Promise.all([
    requests
      .where("status", "==", "pending")
      .where("scheduledFor", "<=", now)
      .orderBy("scheduledFor")
      .limit(AT_ONCE)
      .get(),
    requests.where("status", "==", "processing").limit(AT_ONCE).get(),
  ]);
  const count = { completed: 0, waiting: 0, skipped: 0, failed: 0 };
  for (const { id } of [...started.docs, ...due.docs]) {
    // One by one, so a single broken record cannot stop the others.
    try {
      count[await eraseAccount(db, services, id, now)] += 1;
    } catch (error) {
      count.failed += 1;
      logger.error("Account could not be erased", { uid: id, error });
    }
  }
  return count;
}

export const requestAccountDeletion = secureCallable(requestAccountDeletionOptions);
export const finishAccountDeletion = secureCallable(
  finishAccountDeletionOptions(firebaseAccountServices),
  { timeoutSeconds: 300 },
);
export const processAccountDeletions = onSchedule(
  { schedule: "20 4 * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 540, maxInstances: 1 },
  async () => {
    logger.info("Accounts erased", await eraseDueAccounts(firestore(), firebaseAccountServices, new Date()));
  },
);
