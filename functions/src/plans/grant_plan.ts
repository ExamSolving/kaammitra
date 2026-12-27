import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { loadPlaces, syncWorker } from "../workers/worker_listing.js";
import { toMillis } from "../workers/worker_record.js";
import { PLAN_RULES } from "./plan_rules.js";
import { configRef, entitlementRef } from "./rights.js";

const DAY = 24 * 60 * 60 * 1000;

const workerId = z.string().regex(/^[A-Za-z0-9_-]{3,128}$/);
const reason = z.string().trim().min(3).max(200);

const grantInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("grant"),
    workerId,
    planId: z.string().regex(/^(starter|professional|business)_(30|90)_v[0-9]{1,4}$/),
    days: z.int().min(1).max(365),
    reason,
  }),
  z.strictObject({ action: z.literal("end"), workerId, reason }),
]);

/**
 * A plan as a gift from staff, for tests and as goodwill. It is not a payment
 * and never looks like one: the source is `staff_grant` and there is no
 * payment ID.
 */
export const grantPlanOptions: StaffCallOptions<typeof grantInput> = {
  name: "grantPlan",
  access: "staff",
  permission: "plans.edit",
  input: grantInput,
  handler: async (context) => {
    const { input, db, tx, now, audit, notify, requestId } = context;
    const uid = input.workerId;
    const worker = (await tx.get(db.doc(`workers/${uid}`))).data();
    if (!worker) {
      throw new AppError("not-found");
    }
    const config = (await tx.get(configRef(db))).data()?.["plans"] as Record<string, unknown> | undefined;
    const ref = entitlementRef(db, uid);
    const saved = (await tx.get(ref)).data();
    const isRunning = toMillis(saved?.["graceUntil"]) > now.getTime();
    const target = { kind: "own_plan", id: uid };
    const sync = () =>
      context.afterCommit(
        async () => void (await syncWorker(db, uid, await loadPlaces(db), now)),
        { isRequired: true },
      );

    if (input.action === "end") {
      if (!saved || !isRunning) {
        throw new AppError("not-allowed-now", { fields: ["planId"] });
      }
      if (saved["source"] !== "staff_grant") {
        // Ending a paid plan needs a refund, see payments/refunds.ts.
        throw new AppError("not-allowed-now", { fields: ["source"] });
      }
      tx.update(ref, { validUntil: now, graceUntil: now, updatedAt: now });
      tx.update(db.doc(`subscriptions/${String(saved["subscriptionId"])}`), {
        status: "cancelled",
        endsAt: now,
        graceEndsAt: now,
        updatedAt: now,
      });
      audit({
        action: "plan.grant_end",
        targetType: "workers",
        targetId: uid,
        reason: input.reason,
        before: { planId: saved["planId"] },
      });
      notify({ uid, type: "plan_ended", target, state: requestId });
      sync();
      return { planId: null };
    }

    if (config?.["isOn"] !== true) {
      // Everybody has the pilot limits, so a plan would change nothing.
      throw new AppError("not-allowed-now", { fields: ["plans"] });
    }
    if (worker["verificationStatus"] !== "approved") {
      throw new AppError("not-allowed-now", { fields: ["notApproved"] });
    }
    const plan = (await tx.get(db.doc(`plans/${input.planId}`))).data();
    if (plan?.["status"] !== "active") {
      throw new AppError("not-found");
    }
    if (isRunning && saved?.["source"] !== "staff_grant") {
      // Paid days must never get lost. A gift cannot be combined with them.
      throw new AppError("not-allowed-now", { fields: ["source"] });
    }
    // More days of the same plan are added at the end.
    const from =
      isRunning && saved?.["tier"] === plan["tier"]
        ? Math.max(now.getTime(), toMillis(saved?.["validUntil"]))
        : now.getTime();
    const endsAt = new Date(from + input.days * DAY);
    const graceEndsAt = new Date(endsAt.getTime() + PLAN_RULES.graceDays * DAY);
    const id = `grant_${requestId}`;
    if (isRunning) {
      tx.update(db.doc(`subscriptions/${String(saved?.["subscriptionId"])}`), {
        status: "replaced",
        replacedBy: id,
        updatedAt: now,
      });
    }
    tx.create(db.doc(`subscriptions/${id}`), {
      workerId: uid,
      planId: input.planId,
      tier: plan["tier"],
      limitsSnapshot: plan["limits"],
      status: "active",
      startsAt: now,
      endsAt,
      graceEndsAt,
      paymentId: null,
      source: "staff_grant",
      creditDays: 0,
      replacedBy: null,
      pausedAt: null,
      remindersSent: [],
      createdAt: now,
      updatedAt: now,
      schemaVersion: 1,
    });
    tx.set(ref, {
      planId: input.planId,
      subscriptionId: id,
      tier: plan["tier"],
      name: plan["name"],
      limits: plan["limits"],
      validUntil: endsAt,
      graceUntil: graceEndsAt,
      source: "staff_grant",
      updatedAt: now,
      schemaVersion: 1,
    });
    audit({
      action: "plan.grant",
      targetType: "workers",
      targetId: uid,
      reason: input.reason,
      before: isRunning ? { planId: saved?.["planId"] } : {},
      after: { planId: input.planId, days: input.days },
    });
    notify({ uid, type: "plan_started", target, state: requestId });
    sync();
    return { planId: input.planId };
  },
};

export const grantPlan = secureCallable(grantPlanOptions);
