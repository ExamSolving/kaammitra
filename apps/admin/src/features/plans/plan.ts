import rules from "@shared/contracts/plan_rules.json";

export const RULES = rules;

export interface Limits {
  services: number;
  portfolio: number;
  radiusKm: number;
  rankBoost: number;
  featuredDays: number;
  analytics: string;
}

export interface Plan {
  id: string;
  tier: string;
  name: { en: string; hi: string };
  durationDays: number;
  pricePaise: number;
  limits: Limits;
  status: "draft" | "active" | "retired";
  sortOrder: number;
}

export interface PlanSwitch {
  isOn: boolean;
  startedAt: Date | null;
  trialUntil: Date | null;
  freeLimits: Limits | null;
}

export interface Entitlement {
  planId: string;
  tier: string;
  limits: Limits;
  validUntil: Date | null;
  graceUntil: Date | null;
  source: string;
}

/** One period of a worker's plans. */
export interface PlanPeriod {
  id: string;
  tier: string;
  kind: string;
  source: string;
  status: string;
  creditDays: number;
  startsAt: Date | null;
  endsAt: Date | null;
}

export const versionOf = (planId: string): number => Number(planId.slice(planId.lastIndexOf("_v") + 2));

/** The largest value means that there is no limit. */
export const isUnlimited = (field: "services" | "radiusKm", value: number): boolean => value >= RULES.maxLimits[field];

/** On sale first inside each plan, then the newest version. */
export function sortPlans(plans: Plan[]): Plan[] {
  const order = { active: 0, draft: 1, retired: 2 };
  return [...plans].sort(
    (a, b) => a.sortOrder - b.sortOrder || order[a.status] - order[b.status] || versionOf(b.id) - versionOf(a.id),
  );
}

export interface PlanForm {
  tier: string;
  durationDays: number;
  price: string;
  nameEn: string;
  nameHi: string;
  services: string;
  portfolio: string;
  radiusKm: string;
  rankBoost: string;
  featuredDays: string;
  analytics: string;
}

export const toForm = ({ tier, durationDays, pricePaise, name, limits }: Omit<Plan, "id" | "status" | "sortOrder">): PlanForm => ({
  tier,
  durationDays,
  price: String(pricePaise / 100),
  nameEn: name.en,
  nameHi: name.hi,
  services: String(limits.services),
  portfolio: String(limits.portfolio),
  radiusKm: String(limits.radiusKm),
  rankBoost: String(limits.rankBoost),
  featuredDays: String(limits.featuredDays),
  analytics: limits.analytics,
});

export const NUMBER_FIELDS = ["services", "portfolio", "radiusKm", "rankBoost", "featuredDays"] as const;
type NumberField = (typeof NUMBER_FIELDS)[number];
const SMALLEST: Record<NumberField, number> = { services: 1, portfolio: 0, radiusKm: 1, rankBoost: 0, featuredDays: 0 };

export const isInRange = (field: NumberField, value: string): boolean =>
  /^\d{1,3}$/.test(value) && Number(value) >= SMALLEST[field] && Number(value) <= RULES.maxLimits[field];

/** Null while something is missing. The backend checks everything again. */
export function toPayload(form: PlanForm, planId: string | null): Record<string, unknown> | null {
  const isFree = form.tier === "free";
  const isComplete =
    form.nameEn.trim().length >= 2 &&
    form.nameHi.trim().length >= 2 &&
    /^\d{1,5}$/.test(form.price) &&
    (isFree ? form.price === "0" : Number(form.price) >= 1 && Number(form.price) <= 10_000) &&
    NUMBER_FIELDS.every((field) => isInRange(field, form[field]));
  if (!isComplete) return null;
  return {
    action: "save",
    planId,
    tier: form.tier,
    durationDays: isFree ? 0 : form.durationDays,
    pricePaise: Number(form.price) * 100,
    name: { en: form.nameEn.trim(), hi: form.nameHi.trim() },
    limits: {
      ...Object.fromEntries(NUMBER_FIELDS.map((field) => [field, Number(form[field])])),
      analytics: form.analytics,
    },
  };
}

export type PlanState = "pilot" | "trial" | "free" | "active" | "grace";

/** For showing only. functions/src/plans/rights.ts decides. */
export function planState(
  plans: PlanSwitch,
  worker: { createdAt: Date | null },
  entitlement: Entitlement | null,
  now = new Date(),
): { state: PlanState; until: Date | null } {
  if (!plans.isOn) return { state: "pilot", until: null };
  if (entitlement?.validUntil && now < entitlement.validUntil) return { state: "active", until: entitlement.validUntil };
  if (entitlement?.graceUntil && now < entitlement.graceUntil) return { state: "grace", until: entitlement.graceUntil };
  const isPilotWorker = !!worker.createdAt && !!plans.startedAt && worker.createdAt < plans.startedAt;
  return isPilotWorker && plans.trialUntil && now < plans.trialUntil
    ? { state: "trial", until: plans.trialUntil }
    : { state: "free", until: null };
}
