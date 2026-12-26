import rules from "@shared/contracts/report_rules.json";

export const OUTCOMES = rules.outcomes;

export interface Report {
  id: string;
  reporterId: string;
  reporterName: string;
  reporterPhone: string | null;
  reportedUserId: string;
  reportedName: string;
  reportedPhone: string | null;
  /** The part in which the person was reported. */
  reportedRole: "customer" | "worker";
  targetType: "user" | "job" | "review";
  targetId: string;
  reasonCode: string;
  details: string;
  /** The words of a reported review. */
  quote: string | null;
  photoPaths: string[];
  isUrgent: boolean;
  zoneId: string | null;
  status: "open" | "in_review" | "resolved" | "dismissed";
  isClosed: boolean;
  assignedTo: string | null;
  outcome: string | null;
  createdAt: Date | null;
}

/** Danger first, then the one that waits longest. */
export const byUrgency = (a: Report, b: Report): number =>
  Number(b.isUrgent) - Number(a.isUrgent) || (a.createdAt?.getTime() ?? 0) - (b.createdAt?.getTime() ?? 0);
