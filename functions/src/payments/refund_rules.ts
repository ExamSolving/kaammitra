/** Must match packages/contracts/refund_rules.json; a test checks this. */
export const REFUND_RULES = {
  /** For one payment, all refunds together. A Super Admin has no limit. */
  adminMaxPaise: 50_000,
  /** The least that Razorpay accepts. */
  minPaise: 100,
  changeOfMindHours: 48,
  reasons: ["change_of_mind", "duplicate", "fault", "goodwill"],
  /** Days before the end of a plan. 0 is the first of the days of grace. */
  reminderDays: [7, 3, 1, 0],
} as const;

/** More than this on one day goes to the owner as a warning. */
export const HIGH_REFUNDS_PAISE = 100_000;
