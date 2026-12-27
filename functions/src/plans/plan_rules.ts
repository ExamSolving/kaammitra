/** Must match packages/contracts/plan_rules.json; a test checks this. */
export const PLAN_RULES = {
  tiers: ["free", "starter", "professional", "business"],
  durations: [30, 90],
  /** Full benefits after the end, so that a late payment costs nobody work. */
  graceDays: 3,
  maxTrialDays: 180,
  /** No plan can ever give more. The search keys of a worker stay small. */
  maxLimits: { services: 5, portfolio: 40, radiusKm: 35, rankBoost: 10, featuredDays: 5 },
  /** What everybody has until plans are switched on, and during the trial. */
  pilotLimits: { services: 3, portfolio: 20, radiusKm: 20, rankBoost: 0, featuredDays: 0, analytics: "none" },
  /** Used until a version of the free plan is active. */
  freeLimits: { services: 1, portfolio: 3, radiusKm: 5, rankBoost: 0, featuredDays: 0, analytics: "none" },
  analytics: ["none", "summary", "detailed"],
} as const;

export type Tier = (typeof PLAN_RULES.tiers)[number];
export type Analytics = (typeof PLAN_RULES.analytics)[number];
export type NumberLimit = keyof typeof PLAN_RULES.maxLimits;
export type Limits = Record<NumberLimit, number> & { analytics: Analytics };

export const NUMBER_LIMITS = Object.keys(PLAN_RULES.maxLimits) as NumberLimit[];

/** The prices of the product requirements, section 9.3. Business is on hold. */
export const RECOMMENDED = [
  { tier: "free", prices: { 0: 0 }, name: { en: "Free", hi: "मुफ़्त" }, limits: PLAN_RULES.freeLimits },
  {
    tier: "starter",
    prices: { 30: 9900, 90: 26900 },
    name: { en: "Starter", hi: "स्टार्टर" },
    limits: { services: 2, portfolio: 8, radiusKm: 10, rankBoost: 4, featuredDays: 0, analytics: "summary" },
  },
  {
    tier: "professional",
    prices: { 30: 19900, 90: 53900 },
    name: { en: "Professional", hi: "प्रोफेशनल" },
    limits: { services: 3, portfolio: 20, radiusKm: 20, rankBoost: 8, featuredDays: 2, analytics: "detailed" },
  },
] as const satisfies {
  tier: Tier;
  prices: Record<number, number>;
  name: { en: string; hi: string };
  limits: Limits;
}[];
