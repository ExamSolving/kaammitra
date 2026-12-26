/** Must match packages/contracts/booking_rules.json; a test checks this. */
export const BOOKING_RULES = {
  /** After this time without an answer the work counts as completed. */
  daysToConfirm: 3,
  /** How long phone numbers and address stay visible after the end. */
  contactDays: 7,
  /** Suggestions for another time, by both people together. */
  maxProposals: 6,
  maxAmountPaise: 10_000_000,
  disputeReasons: ["not_finished", "bad_work", "price", "other"],
  customerCancelReasons: ["found_other", "not_needed", "other", "no_show_worker"],
  workerCancelReasons: ["emergency", "busy", "other", "no_show_customer"],
} as const;

export type BookingStatus =
  | "confirmed"
  | "in_progress"
  | "awaiting_confirmation"
  | "completed"
  | "cancelled"
  | "disputed";

export type Role = "customer" | "worker";

export type BookingAction = "start" | "done" | "confirm" | "dispute" | "propose" | "accept_time" | "refuse_time" | "cancel";

/**
 * Who may do what, and when. The only list of allowed changes; everything
 * else is refused. Staff decide complaints in module M15.
 */
export const ALLOWED: Record<BookingAction, { roles: Role[]; from: BookingStatus[]; to: BookingStatus | null }> = {
  start: { roles: ["worker"], from: ["confirmed"], to: "in_progress" },
  done: { roles: ["worker"], from: ["in_progress"], to: "awaiting_confirmation" },
  // A customer can also say that a complaint is settled.
  confirm: { roles: ["customer"], from: ["awaiting_confirmation", "disputed"], to: "completed" },
  dispute: { roles: ["customer"], from: ["in_progress", "awaiting_confirmation"], to: "disputed" },
  propose: { roles: ["customer", "worker"], from: ["confirmed"], to: null },
  accept_time: { roles: ["customer", "worker"], from: ["confirmed"], to: null },
  refuse_time: { roles: ["customer", "worker"], from: ["confirmed"], to: null },
  cancel: { roles: ["customer", "worker"], from: ["confirmed"], to: "cancelled" },
};
