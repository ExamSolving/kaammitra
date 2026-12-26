/** Must match packages/contracts/support_rules.json; a test checks this. */
export const SUPPORT_RULES = {
  categories: ["account", "worker_profile", "job", "app", "privacy", "other"],
  minText: 10,
  maxText: 1000,
  maxOpen: 3,
  /** By then somebody of the team should have answered. */
  daysToAnswer: 2,
} as const;
