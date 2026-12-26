/** Must match packages/contracts/review_rules.json; a test checks this. */
export const REVIEW_RULES = {
  daysToReview: 30,
  /** One change is possible in this time. */
  hoursToEdit: 48,
  maxComment: 500,
  maxReply: 300,
  /** For 4 and 5 stars. */
  goodTags: ["on_time", "good_work", "fair_price", "friendly"],
  /** For 1 to 3 stars. */
  badTags: ["late", "poor_work", "high_price", "unfriendly"],
  /** A bad opinion is not a reason. */
  removeReasons: ["abusive", "private_details", "not_genuine", "not_about_work", "other"],
} as const;

/** More reviews than this by one customer for one worker wait for staff. */
export const USUAL_REVIEWS_PER_PAIR = 2;

/**
 * Insults that make a comment wait for staff. The list is short on purpose:
 * a wrong hold is worse than a rude word that somebody reports.
 */
const INSULTS = [
  "fuck",
  "shit",
  "bitch",
  "bastard",
  "asshole",
  "chutiya",
  "madarchod",
  "behenchod",
  "bhenchod",
  "harami",
  "gandu",
  "randi",
  "चूतिया",
  "मादरचोद",
  "बहनचोद",
  "हरामी",
  "गांडू",
  "रंडी",
];

/** Whole words only, so that a name such as Shital is no problem. */
export const hasInsult = (text: string): boolean =>
  (text.toLowerCase().match(/[\p{L}\p{M}]+/gu) ?? []).some((word) =>
    INSULTS.includes(word.replace(/(?<=[a-z]{4})(s|es|ed|er|ers|ing)$/, "")) || INSULTS.includes(word),
  );
