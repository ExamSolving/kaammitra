import type { Firestore, Transaction } from "firebase-admin/firestore";
import { toMillis } from "../core/time.js";
import { PLAN_RULES } from "../plans/plan_rules.js";
import { entitlementRef } from "../plans/rights.js";

type Data = Record<string, unknown>;

export const DAY = 24 * 60 * 60 * 1000;

/**
 * `new`: starts now. `renewal`: added at the end. `upgrade`: starts now, unused
 * money becomes days. `later`: a smaller plan, starts when the current one ends.
 */
export type PurchaseKind = "new" | "renewal" | "upgrade" | "later";

export interface Quote {
  kind: PurchaseKind;
  startsAt: Date;
  endsAt: Date;
  creditDays: number;
  /** Money that the period stands for. Never more than was paid. */
  valuePaise: number;
  /** From when this money is used up, evenly until the end. */
  valueFrom: Date;
}

/** What one purchase needs to know. Read before the first write. */
export interface Periods {
  entitlement: Data | undefined;
  /** The running period, also in its days of grace. */
  current: { id: string; data: Data } | null;
  /** A smaller plan that waits for its turn. */
  scheduled: { id: string; data: Data } | null;
}

export async function readPeriods(
  { db, tx }: { db: Firestore; tx: Transaction },
  uid: string,
  now: Date,
): Promise<Periods> {
  const entitlement = (await tx.get(entitlementRef(db, uid))).data();
  const { docs } = await tx.get(
    db.collection("subscriptions").where("workerId", "==", uid).where("status", "==", "scheduled").limit(1),
  );
  const scheduled = docs[0] ? { id: docs[0].id, data: docs[0].data() } : null;
  if (toMillis(entitlement?.["graceUntil"]) <= now.getTime()) {
    return { entitlement, current: null, scheduled };
  }
  const id = String(entitlement?.["subscriptionId"]);
  const data = (await tx.get(db.doc(`subscriptions/${id}`))).data();
  if (data && data["valuePaise"] === undefined && data["source"] === "payment") {
    // Bought before module M19: the price stands for the whole period.
    const paid = (await tx.get(db.doc(`payments/${String(data["paymentId"])}`))).data();
    Object.assign(data, { valuePaise: Number(paid?.["amountPaise"] ?? 0), valueFrom: data["startsAt"] });
  }
  return { entitlement, current: data ? { id, data } : null, scheduled };
}

/** The money in a period that is not used up yet. */
export function unusedPaise(period: Data | undefined, now: Date): number {
  const value = Number(period?.["valuePaise"] ?? 0);
  const [from, end] = [toMillis(period?.["valueFrom"]), toMillis(period?.["endsAt"])];
  if (value <= 0 || end <= from) {
    return 0;
  }
  const left = Math.min(1, Math.max(0, (end - Math.max(now.getTime(), from)) / (end - from)));
  return Math.floor(value * left);
}

const rank = (tier: unknown): number => PLAN_RULES.tiers.findIndex((item) => item === tier);

/** Null when a smaller plan is already waiting: only one can. */
export function quotePurchase(
  { entitlement, current, scheduled }: Periods,
  plan: { tier: string; durationDays: number; pricePaise: number },
  /** The free trial after the pilot; workers from before the switch have it. */
  { plans, createdAt }: { plans: Data | undefined; createdAt: unknown },
  now: Date,
): Quote | null {
  const { tier, durationDays, pricePaise } = plan;
  const trial =
    plans?.["isOn"] === true && toMillis(createdAt) < toMillis(plans["startedAt"]) ? toMillis(plans["trialUntil"]) : 0;
  const at = (from: number, days = durationDays) => new Date(from + days * DAY);
  const start = Math.max(now.getTime(), trial);
  const validUntil = toMillis(entitlement?.["validUntil"]);
  const unused = unusedPaise(current?.data, now);

  if (current && entitlement?.["tier"] === tier) {
    // In the days of grace this counts from the original end.
    return {
      kind: "renewal",
      startsAt: now,
      endsAt: at(Math.max(validUntil, trial)),
      creditDays: 0,
      valuePaise: unused + pricePaise,
      valueFrom: now,
    };
  }
  if (current && validUntil > now.getTime()) {
    if (rank(tier) > rank(entitlement?.["tier"])) {
      const creditDays = Math.floor((unused * durationDays) / pricePaise);
      return {
        kind: "upgrade",
        startsAt: now,
        endsAt: at(start, durationDays + creditDays),
        creditDays,
        valuePaise: unused + pricePaise,
        valueFrom: new Date(start),
      };
    }
    if (scheduled) {
      return null;
    }
    const startsAt = new Date(Math.max(validUntil, trial));
    return {
      kind: "later",
      startsAt,
      endsAt: at(startsAt.getTime()),
      creditDays: 0,
      valuePaise: pricePaise,
      valueFrom: startsAt,
    };
  }
  return {
    kind: "new",
    startsAt: now,
    endsAt: at(start),
    creditDays: 0,
    valuePaise: pricePaise,
    valueFrom: new Date(start),
  };
}

export const graceEnd = (endsAt: Date): Date => new Date(endsAt.getTime() + PLAN_RULES.graceDays * DAY);

/** The rights that a period gives. Search and app read only this record. */
export const entitlementOf = (id: string, period: Data, name: unknown, now: Date): Data => ({
  planId: period["planId"],
  subscriptionId: id,
  tier: period["tier"],
  name,
  limits: period["limitsSnapshot"],
  validUntil: period["endsAt"],
  graceUntil: period["graceEndsAt"],
  source: period["source"],
  updatedAt: now,
  schemaVersion: 1,
});

/** Moves a waiting plan when the one before it ends earlier or later. */
export function moveScheduled(
  { db, tx }: { db: Firestore; tx: Transaction },
  scheduled: Periods["scheduled"],
  startsAt: Date,
  now: Date,
): void {
  if (!scheduled || toMillis(scheduled.data["startsAt"]) === startsAt.getTime()) {
    return;
  }
  const length = toMillis(scheduled.data["endsAt"]) - toMillis(scheduled.data["startsAt"]);
  const endsAt = new Date(startsAt.getTime() + length);
  tx.update(db.doc(`subscriptions/${scheduled.id}`), {
    startsAt,
    valueFrom: startsAt,
    endsAt,
    graceEndsAt: graceEnd(endsAt),
    updatedAt: now,
  });
}
