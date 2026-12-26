/** Must match packages/contracts/operation_rules.json; a test checks this. */
export const OPERATION_RULES = {
  blockReasons: ["false_enquiries", "abuse", "no_show", "fraud", "other"],
  moderatorBlockDays: 7,
  disputeOutcomes: ["completed", "cancelled", "worker_fault"],
  /** Staff call somebody when an enquiry waits longer than this. */
  minutesToFollowUp: 30,
  broadcast: { maxTitle: 45, maxBody: 160, fromHour: 8, toHour: 21 },
  maxExportDays: 366,
} as const;
