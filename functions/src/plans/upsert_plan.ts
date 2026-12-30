import type { Firestore, Transaction } from "firebase-admin/firestore";
import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { syncAllWorkers } from "../workers/worker_listing.js";
import { PLAN_RULES, RECOMMENDED, type Limits, type Tier } from "./plan_rules.js";
import { configRef, type Offer } from "./rights.js";

type Data = Record<string, unknown>;

const max = PLAN_RULES.maxLimits;
const planId = z.string().regex(/^(free_0|(starter|professional|business)_(30|90))_v[1-9][0-9]{0,3}$/);
const reason = z.string().trim().min(3).max(200);
const planName = z.string().trim().min(2).max(40);

const planInput = z.discriminatedUnion("action", [
  /** Puts the recommended plans on sale in one step. */
  z.strictObject({ action: z.literal("use_recommended"), reason }),
  z
    .strictObject({
      action: z.literal("save"),
      /** Null makes a new version. Otherwise a draft is changed. */
      planId: planId.nullable(),
      tier: z.enum(PLAN_RULES.tiers),
      /** 0 only for the free plan, which has no end. */
      durationDays: z.union([z.literal(0), ...PLAN_RULES.durations.map((days) => z.literal(days))]),
      /** Whole rupees, for the complete period. */
      pricePaise: z.int().min(0).max(1_000_000).multipleOf(100),
      name: z.strictObject({ en: planName, hi: planName }),
      limits: z.strictObject({
        services: z.int().min(1).max(max.services),
        portfolio: z.int().min(0).max(max.portfolio),
        radiusKm: z.int().min(1).max(max.radiusKm),
        rankBoost: z.int().min(0).max(max.rankBoost),
        featuredDays: z.int().min(0).max(max.featuredDays),
        analytics: z.enum(PLAN_RULES.analytics),
      }),
      reason,
    })
    .refine(({ tier, durationDays }) => (tier === "free") === (durationDays === 0), { path: ["durationDays"] })
    .refine(({ tier, pricePaise }) => (tier === "free") === (pricePaise === 0), { path: ["pricePaise"] })
    // Paid places in the results need a paid plan.
    .refine(({ tier, limits }) => tier !== "free" || (limits.rankBoost === 0 && limits.featuredDays === 0), {
      path: ["limits"],
    }),
  z.strictObject({ action: z.literal("activate"), planId, reason }),
  z.strictObject({ action: z.literal("retire"), planId, reason }),
]);

interface Plan {
  tier: Tier;
  durationDays: number;
  pricePaise: number;
  name: { en: string; hi: string };
  limits: Limits;
}

async function versionsOf({ db, tx }: { db: Firestore; tx: Transaction }, tier: string, days: number) {
  const { docs } = await tx.get(
    db.collection("plans").where("tier", "==", tier).where("durationDays", "==", days),
  );
  return docs.map((doc) => ({ id: doc.id, data: doc.data() as Data }));
}

/**
 * The plans on sale, as apps and the website show them. They read the public
 * settings anyway, so showing plans costs no further read.
 */
async function saveOffer(
  { db, tx, now }: { db: Firestore; tx: Transaction; now: Date },
  active: { id: string; data: Data }[],
  added: { id: string; plan: Plan }[],
  removed: string[],
): Promise<void> {
  const offer: Offer[] = [
    ...active.filter(({ id }) => !removed.includes(id)).map(({ id, data }) => ({ id, plan: data as unknown as Plan })),
    ...added,
  ]
    .map(({ id, plan: { tier, name, durationDays, pricePaise, limits } }) => ({
      id, tier, name, durationDays, pricePaise, limits,
    }))
    .sort((a, b) => sortOrder(a.tier, a.durationDays) - sortOrder(b.tier, b.durationDays));
  const free = offer.find(({ tier }) => tier === "free");
  tx.set(
    configRef(db),
    { plans: { offer, ...(free && { freeLimits: free.limits }) }, updatedAt: now },
    { merge: true },
  );
}

/** Whether two versions give the same for the same price. */
const isSamePlan = (a: Plan, b: Plan): boolean =>
  a.pricePaise === b.pricePaise &&
  a.name.en === b.name.en &&
  a.name.hi === b.name.hi &&
  Object.entries(b.limits).every(([field, value]) => a.limits[field as keyof Limits] === value);

const activePlans = async ({ db, tx }: { db: Firestore; tx: Transaction }) =>
  (await tx.get(db.collection("plans").where("status", "==", "active"))).docs.map((doc) => ({
    id: doc.id,
    data: doc.data() as Data,
  }));

const versionNumber = (id: string) => Number(id.slice(id.lastIndexOf("_v") + 2));
const sortOrder = (tier: Tier, days: number) => PLAN_RULES.tiers.indexOf(tier) * 100 + days;

/**
 * Prices and limits. A version that was ever active is never changed, so
 * people keep exactly what they bought. A new price is a new version.
 */
export const upsertPlanOptions: StaffCallOptions<typeof planInput> = {
  name: "upsertPlan",
  access: "staff",
  permission: "plans.edit",
  input: planInput,
  handler: async (context) => {
    const { input, db, tx, now, audit } = context;
    const save = (id: string, plan: Plan, createdAt: unknown = now, status = "draft"): void => {
      tx.set(db.doc(`plans/${id}`), {
        ...plan,
        status,
        sortOrder: sortOrder(plan.tier, plan.durationDays),
        createdAt,
        updatedAt: now,
        schemaVersion: 1,
      });
    };
    const record = (action: string, id: string, before: Data, after: Data) =>
      audit({ action: `plan.${action}`, targetType: "plans", targetId: id, reason: input.reason, before, after });

    if (input.action === "use_recommended") {
      const wanted: Plan[] = RECOMMENDED.flatMap(({ prices, ...plan }) =>
        Object.entries(prices).map(([days, pricePaise]) => ({ ...plan, durationDays: Number(days), pricePaise })),
      );
      const versions = await Promise.all(wanted.map((plan) => versionsOf(context, plan.tier, plan.durationDays)));
      const active = await activePlans(context);
      const config = (await tx.get(configRef(db))).data()?.["plans"] as Data | undefined;
      const added: { id: string; plan: Plan }[] = [];
      const removed: string[] = [];
      wanted.forEach((plan, index) => {
        const known = versions[index]!;
        const current = known.find(({ data }) => data["status"] === "active");
        if (current && isSamePlan(current.data as unknown as Plan, plan)) {
          return;
        }
        const id = `${plan.tier}_${plan.durationDays}_v${Math.max(0, ...known.map((item) => versionNumber(item.id))) + 1}`;
        if (current) {
          tx.update(db.doc(`plans/${current.id}`), { status: "retired", updatedAt: now });
          record("retire", current.id, { status: "active" }, { status: "retired" });
          removed.push(current.id);
        }
        save(id, plan, now, "active");
        record("activate", id, {}, { pricePaise: plan.pricePaise, limits: plan.limits });
        added.push({ id, plan });
      });
      if (added.length === 0) {
        record("check", "recommended", {}, {});
      }
      // Also when nothing changed: an older version did not save the offer.
      await saveOffer(context, active, added, removed);
      if (config?.["isOn"] === true && added.some(({ plan }) => plan.tier === "free")) {
        context.afterCommit(async () => void (await syncAllWorkers(db, now)), { isRequired: true });
      }
      return { planIds: added.map(({ id }) => id) };
    }

    if (input.action === "save") {
      const { action: _, planId: savedId, reason: __, ...plan } = input;
      const versions = await versionsOf(context, plan.tier, plan.durationDays);
      if (savedId) {
        const saved = versions.find(({ id }) => id === savedId)?.data;
        if (!saved) {
          throw new AppError("not-found");
        }
        if (saved["status"] !== "draft") {
          throw new AppError("not-allowed-now", { fields: ["status"] });
        }
        save(savedId, plan, saved["createdAt"]);
        record("change_draft", savedId, { pricePaise: saved["pricePaise"], limits: saved["limits"] }, {
          pricePaise: plan.pricePaise,
          limits: plan.limits,
        });
        return { planIds: [savedId] };
      }
      const number = Math.max(0, ...versions.map(({ id }) => versionNumber(id))) + 1;
      const id = `${plan.tier}_${plan.durationDays}_v${number}`;
      save(id, plan);
      record("create", id, {}, { pricePaise: plan.pricePaise, limits: plan.limits });
      return { planIds: [id] };
    }

    const ref = db.doc(`plans/${input.planId}`);
    const plan = (await tx.get(ref)).data() as (Plan & { status: string }) | undefined;
    if (!plan) {
      throw new AppError("not-found");
    }
    if (input.action === "retire") {
      // Everybody without a plan has the free one, so it is only replaced.
      if (plan.status !== "active" || plan.tier === "free") {
        throw new AppError("not-allowed-now", { fields: ["status"] });
      }
      const active = await activePlans(context);
      tx.update(ref, { status: "retired", updatedAt: now });
      await saveOffer(context, active, [], [input.planId]);
      record("retire", input.planId, { status: "active" }, { status: "retired" });
      return { planIds: [input.planId] };
    }

    if (plan.status !== "draft") {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    const versions = await versionsOf(context, plan.tier, plan.durationDays);
    const config = plan.tier === "free" ? ((await tx.get(configRef(db))).data()?.["plans"] as Data | undefined) : null;
    const active = await activePlans(context);
    const removed = versions.filter(({ data }) => data["status"] === "active").map(({ id }) => id);
    // One version of each kind is on sale.
    for (const { id, data } of versions) {
      if (data["status"] === "active") {
        tx.update(db.doc(`plans/${id}`), { status: "retired", updatedAt: now });
        record("retire", id, { status: "active" }, { status: "retired" });
      }
    }
    tx.update(ref, { status: "active", updatedAt: now });
    record("activate", input.planId, { status: "draft" }, { status: "active" });
    await saveOffer(context, active, [{ id: input.planId, plan }], removed);
    if (plan.tier === "free") {
      if (config?.["isOn"] === true) {
        context.afterCommit(async () => void (await syncAllWorkers(db, now)), { isRequired: true });
      }
    }
    return { planIds: [input.planId] };
  },
};

export const upsertPlan = secureCallable(upsertPlanOptions, { timeoutSeconds: 300 });
