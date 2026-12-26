import rules from "@shared/contracts/review_rules.json";

export const REMOVE_REASONS = rules.removeReasons;

export type ReviewStatus = "held" | "published" | "removed";

export interface Review {
  id: string;
  workerId: string;
  workerName: string;
  customerName: string;
  zoneId: string | null;
  rating: number;
  tags: string[];
  comment: string | null;
  reply: string | null;
  status: ReviewStatus;
  /** Why it waits: "words" or "repeat". */
  heldFor: string | null;
  removeReason: string | null;
  isEdited: boolean;
  createdAt: Date | null;
}

export type ReviewDecision = "publish" | "remove" | "remove_reply";

/** What can be done with a review now. The backend checks it again. */
export function possibleReviewDecisions({ status, reply }: Pick<Review, "status" | "reply">): ReviewDecision[] {
  return [
    ...(status === "published" ? [] : (["publish"] as const)),
    ...(status === "removed" ? [] : (["remove"] as const)),
    ...(status === "published" && reply ? (["remove_reply"] as const) : []),
  ];
}
