/** Must match packages/contracts/enquiry_rules.json; a test checks this. */
export const ENQUIRY_RULES = {
  maxOpen: 5,
  maxPhotos: 3,
  /** The day of the work can be today or up to this many days later. */
  daysAhead: 14,
  minDescription: 10,
  maxDescription: 500,
  /** Counted only between 7 am and 9 pm. */
  workingHoursToAnswer: 12,
  slots: {
    morning: { from: 8, to: 12 },
    afternoon: { from: 12, to: 16 },
    evening: { from: 16, to: 20 },
  },
  declineReasons: ["busy", "too_far", "not_my_work", "other"],
  cancelReasons: ["found_other", "not_needed", "mistake", "other"],
} as const;

export type TimeSlot = keyof typeof ENQUIRY_RULES.slots;
