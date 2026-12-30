import type { Firestore, Transaction } from "firebase-admin/firestore";
import { AppError } from "../core/errors.js";
import { toMillis, type WorkerData } from "../workers/worker_record.js";
import { NUMBER_LIMITS, PLAN_RULES, type Limits, type Tier } from "./plan_rules.js";

type Data = Record<string, unknown>;

/** What a worker may use at one moment. Never saved, always worked out. */
export interface Rights {
  /**
   * `pilot`: plans are switched off. `trial`: a worker of the pilot keeps
   * everything for some time. `grace`: the plan is over, its benefits not yet.
   */
  state: "pilot" | "trial" | "free" | "active" | "grace";
  /** Null while there is no plan at all. */
  tier: Tier | null;
  limits: Limits;
  /** When this state ends by itself. */
  until: Date | null;
}

const isObject = (value: unknown): value is Data => typeof value === "object" && value !== null;

/** Null for anything damaged, so a mistake can never give endless rights. */
export function readLimits(value: unknown): Limits | null {
  if (!isObject(value)) {
    return null;
  }
  const analytics = PLAN_RULES.analytics.find((level) => level === value["analytics"]);
  const numbers = NUMBER_LIMITS.flatMap((field) => {
    const limit = value[field];
    return typeof limit === "number" && Number.isInteger(limit) && limit >= 0
      ? [[field, Math.min(limit, PLAN_RULES.maxLimits[field])]]
      : [];
  });
  return analytics && numbers.length === NUMBER_LIMITS.length
    ? { ...(Object.fromEntries(numbers) as Limits), analytics }
    : null;
}

/** The better value of each limit, so nobody who pays gets less than others. */
function best(...all: Limits[]): Limits {
  const numbers = NUMBER_LIMITS.map((field) => [field, Math.max(...all.map((limits) => limits[field]))]);
  const level = Math.max(...all.map(({ analytics }) => PLAN_RULES.analytics.indexOf(analytics)));
  return { ...(Object.fromEntries(numbers) as Limits), analytics: PLAN_RULES.analytics[level]! };
}

/**
 * The only place that decides about plan rights. It compares times itself, so
 * a plan can never go on because a job failed. The app does the same; both are
 * tested with packages/contracts/plan_rights.json.
 */
export function rightsOf(
  config: Data | undefined,
  worker: WorkerData | undefined,
  entitlement: Data | undefined,
  now: Date,
): Rights {
  const plans = isObject(config?.["plans"]) ? config["plans"] : {};
  if (plans["isOn"] !== true) {
    return { state: "pilot", tier: null, limits: PLAN_RULES.pilotLimits, until: null };
  }
  const free = readLimits(plans["freeLimits"]) ?? PLAN_RULES.freeLimits;
  const trialUntil = toMillis(plans["trialUntil"]);
  const inTrial =
    now.getTime() < trialUntil && toMillis(worker?.["createdAt"] ?? now) < toMillis(plans["startedAt"]);
  const base = inTrial ? best(free, PLAN_RULES.pilotLimits) : free;

  const tier = PLAN_RULES.tiers.find((item) => item === entitlement?.["tier"]);
  const limits = readLimits(entitlement?.["limits"]);
  if (tier && limits) {
    for (const [state, field] of [["active", "validUntil"], ["grace", "graceUntil"]] as const) {
      const until = toMillis(entitlement?.[field]);
      if (now.getTime() < until) {
        return { state, tier, limits: best(base, limits), until: new Date(until) };
      }
    }
  }
  return inTrial
    ? { state: "trial", tier: null, limits: base, until: new Date(trialUntil) }
    : { state: "free", tier: "free", limits: free, until: null };
}

export const configRef = (db: Firestore) => db.doc("app_config/public");
export const entitlementRef = (db: Firestore, uid: string) => db.doc(`workers/${uid}/private/entitlement`);

/** What is on sale, saved with the public settings so nobody reads it twice. */
export interface Offer {
  id: string;
  tier: Tier;
  name: { en: string; hi: string };
  durationDays: number;
  pricePaise: number;
  limits: Limits;
}

const offersOf = (config: Data | undefined): Data[] => {
  const plans = isObject(config?.["plans"]) ? config["plans"] : {};
  return Array.isArray(plans["offer"]) ? plans["offer"].filter(isObject) : [];
};

export const isOnSale = (config: Data | undefined, tier: string): boolean =>
  offersOf(config).some((offer) => offer["tier"] === tier);

/**
 * What a worker may enter. Somebody who chose a larger plan fills in everything
 * for it before paying. Customers see only what `rightsOf` allows, so this
 * gives nothing away.
 */
export async function readEntryLimits(
  database: { db: Firestore; tx: Transaction },
  uid: string,
  worker: WorkerData | undefined,
  now: Date,
): Promise<Limits> {
  const config = (await database.tx.get(configRef(database.db))).data();
  const entitlement = worker ? (await database.tx.get(entitlementRef(database.db, uid))).data() : undefined;
  const { state, limits } = rightsOf(config, worker, entitlement, now);
  const chosen = offersOf(config).find((offer) => offer["tier"] === worker?.["chosenTier"]);
  const wanted = readLimits(chosen?.["limits"]);
  return wanted && state !== "pilot" ? best(limits, wanted) : limits;
}

/** The main service first; the rest comes back with a larger plan. */
export const shownServices = (worker: WorkerData, limits: Limits): string[] =>
  ((worker["serviceIds"] ?? []) as string[]).slice(0, limits.services);

export const shownRadius = (worker: WorkerData, limits: Limits): number | null =>
  typeof worker["radiusKm"] === "number" ? Math.min(worker["radiusKm"], limits.radiusKm) : null;

const refuse = (field: string): never => {
  throw new AppError("not-allowed-now", { fields: [field] });
};

/**
 * New choices stay within the plan. What was saved with a larger plan may
 * remain or become less, so nobody has to delete anything to change a detail.
 */
export function requireServices(wanted: string[], saved: unknown, limits: Limits): void {
  const earlier = Array.isArray(saved) ? (saved as string[]) : [];
  if (wanted.length > limits.services && !wanted.every((id) => earlier.includes(id))) {
    refuse("serviceIds");
  }
}

export function requireRadius(wanted: number, saved: unknown, limits: Limits): void {
  if (wanted > Math.max(limits.radiusKm, typeof saved === "number" ? saved : 0)) {
    refuse("radiusKm");
  }
}
