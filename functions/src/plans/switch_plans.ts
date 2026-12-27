import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { syncAllWorkers } from "../workers/worker_listing.js";
import { PLAN_RULES } from "./plan_rules.js";
import { configRef } from "./rights.js";

const DAY = 24 * 60 * 60 * 1000;

const switchInput = z.discriminatedUnion("isOn", [
  z.strictObject({
    isOn: z.literal(true),
    /** Workers who joined before today keep the pilot limits for this time. */
    trialDays: z.int().min(0).max(PLAN_RULES.maxTrialDays),
    reason: z.string().trim().min(3).max(200),
  }),
  z.strictObject({ isOn: z.literal(false), reason: z.string().trim().min(3).max(200) }),
]);

/** Ends the free pilot, or goes back to it. Nothing that workers entered is lost. */
export const switchPlansOptions: StaffCallOptions<typeof switchInput> = {
  name: "switchPlans",
  access: "staff",
  permission: "plans.edit",
  input: switchInput,
  handler: async (context) => {
    const { input, db, tx, now, audit } = context;
    const saved = ((await tx.get(configRef(db))).data()?.["plans"] ?? {}) as Record<string, unknown>;
    if ((saved["isOn"] === true) === input.isOn) {
      return { isOn: input.isOn };
    }
    if (input.isOn) {
      const { docs } = await tx.get(
        db.collection("plans").where("tier", "==", "free").where("status", "==", "active").limit(1),
      );
      if (docs.length === 0) {
        // Somebody has to decide first what remains without a payment.
        throw new AppError("not-allowed-now", { fields: ["free"] });
      }
    }
    const plans = input.isOn
      ? { isOn: true, startedAt: now, trialUntil: new Date(now.getTime() + input.trialDays * DAY), trialDone: false }
      : { isOn: false };
    tx.set(configRef(db), { plans, updatedAt: now }, { merge: true });
    audit({
      action: input.isOn ? "plans.switch_on" : "plans.switch_off",
      targetType: "app_config",
      targetId: "public",
      reason: input.reason,
      before: { isOn: saved["isOn"] === true },
      after: { isOn: input.isOn, ...(input.isOn && { trialDays: input.trialDays }) },
    });
    context.afterCommit(async () => void (await syncAllWorkers(db, now)), { isRequired: true });
    return { isOn: input.isOn };
  },
};

export const switchPlans = secureCallable(switchPlansOptions, { timeoutSeconds: 300 });
