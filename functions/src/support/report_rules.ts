/** Must match packages/contracts/report_rules.json; a test checks this. */
export const REPORT_RULES = {
  maxDetails: 1000,
  /** "Something else" needs an explanation. */
  minDetailsForOther: 10,
  maxPhotos: 3,
  /** What can be reported, and why. */
  reasons: {
    user: ["safety", "fraud", "fake_profile", "abuse", "other"],
    job: ["safety", "fraud", "abuse", "no_show", "other"],
    review: ["abuse", "private_details", "fake_review", "other"],
  },
  outcomes: ["account_action", "content_removed", "warned", "settled", "no_violation"],
} as const;

export type ReportTarget = keyof typeof REPORT_RULES.reasons;

/** Somebody may be in danger, so staff see it first. */
export const isHighPriority = (reasonCode: string): boolean => reasonCode === "safety";
