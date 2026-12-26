import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { z } from "zod";
import { firestore, secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { coversZone, STAFF_ROLES, type StaffRole } from "../core/staff.js";
import { closePendingEnquiries } from "../jobs/close_enquiries.js";
import { userId } from "../support/blocks.js";
import { zoneOf } from "../workers/review_queue.js";
import { toMillis } from "../workers/worker_record.js";
import { OPERATION_RULES } from "./operation_rules.js";

const DAY = 24 * 60 * 60 * 1000;
const rank = (role: unknown) => STAFF_ROLES.indexOf(role as StaffRole);

const common = { uid: userId, note: z.string().trim().min(3).max(500) };
const statusInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("block"),
    ...common,
    /** The person sees it in the app. */
    reasonCode: z.enum(OPERATION_RULES.blockReasons),
    /** Null means until staff decide again. */
    days: z.int().min(1).max(365).nullable(),
  }),
  z.strictObject({ action: z.literal("unblock"), ...common }),
]);

/**
 * Stops the account of a customer. A worker is suspended on the page of the
 * worker first, with its own reasons and the right to appeal.
 */
export const setUserAccountStatusOptions: StaffCallOptions<typeof statusInput> = {
  name: "setUserAccountStatus",
  access: "staff",
  permission: "customers.block",
  input: statusInput,
  handler: async (context) => {
    const { input, db, tx, now, staff } = context;
    const { uid } = input;
    const ref = db.doc(`users/${uid}`);
    const user = (await tx.get(ref)).data();
    if (!user || user["accountStatus"] === "deleted") {
      throw new AppError("not-found");
    }
    const worker = (await tx.get(db.doc(`workers/${uid}`))).data();
    if (staff.zoneIds.length > 0) {
      const zoneId = await zoneOf(context, user["homeAreaId"]);
      if (zoneId === null || !coversZone(staff, zoneId)) {
        throw new AppError("permission-denied", { fields: ["zoneId"] });
      }
    }
    const isBlocked = user["accountStatus"] !== "active";
    const block = user["block"] as { byRole?: string } | null | undefined;
    // A moderator cannot soften what an admin has decided.
    if (isBlocked && rank(staff.role) < rank(block?.byRole)) {
      throw new AppError("permission-denied", { fields: ["suspendedBy"] });
    }

    if (input.action === "unblock") {
      if (!isBlocked) {
        throw new AppError("not-allowed-now", { fields: ["accountStatus"] });
      }
      tx.update(ref, { accountStatus: "active", block: null, updatedAt: now });
    } else {
      if (staff.role === "moderator" && (input.days === null || input.days > OPERATION_RULES.moderatorBlockDays)) {
        throw new AppError("permission-denied", { fields: ["days"] });
      }
      if (worker?.["isListed"] === true) {
        throw new AppError("not-allowed-now", { fields: ["isListed"] });
      }
      // Repeating it is allowed: it corrects the reason or the time.
      tx.update(ref, {
        accountStatus: "suspended",
        block: {
          reasonCode: input.reasonCode,
          until: input.days === null ? null : new Date(now.getTime() + input.days * DAY),
          byRole: staff.role,
          at: now,
        },
        updatedAt: now,
      });
      context.afterCommit(() => closePendingEnquiries(db, uid, "customerId", now), { isRequired: true });
    }
    const accountStatus = input.action === "block" ? "suspended" : "active";
    context.audit({
      action: `customer.${input.action}`,
      targetType: "users",
      targetId: uid,
      reason: input.action === "block" ? `${input.reasonCode}: ${input.note}` : input.note,
      before: { accountStatus: user["accountStatus"] },
      after: { accountStatus, ...(input.action === "block" && { days: input.days }) },
    });
    return { accountStatus };
  },
};

/** Ends blocks whose time is over. */
export async function liftEndedBlocks(db: Firestore, now: Date): Promise<number> {
  // Few people are blocked at a time, so the end is compared here.
  const { docs } = await db.collection("users").where("accountStatus", "==", "suspended").limit(500).get();
  let count = 0;
  for (const { id } of docs) {
    count += await db.runTransaction(async (tx) => {
      const ref = db.doc(`users/${id}`);
      const user = (await tx.get(ref)).data();
      const until = toMillis((user?.["block"] as { until?: unknown } | null)?.until);
      if (user?.["accountStatus"] !== "suspended" || until === 0 || until > now.getTime()) {
        return 0;
      }
      tx.update(ref, { accountStatus: "active", block: null, updatedAt: now });
      return 1;
    });
  }
  return count;
}

export const setUserAccountStatus = secureCallable(setUserAccountStatusOptions);
export const liftBlocks = onSchedule(
  { schedule: "25 * * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 300, maxInstances: 1 },
  async () => {
    logger.info("Blocks ended", { count: await liftEndedBlocks(firestore(), new Date()) });
  },
);
