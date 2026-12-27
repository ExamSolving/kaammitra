export interface Payment {
  id: string;
  workerId: string;
  workerName: string;
  planId: string;
  tier: string;
  durationDays: number;
  amountPaise: number;
  status: string;
  needsReview: boolean;
  reviewReason: string | null;
  receiptNumber: string | null;
  method: string | null;
  razorpayOrderId: string | null;
  razorpayPaymentId: string | null;
  /** Second payments for the same order. */
  duplicatePaymentIds: string[];
  /** What arrived at Razorpay for each payment. */
  capturedPaise: number;
  /** Returned or on its way, by Razorpay payment. */
  refunds: Record<string, number>;
  refundedPaise: number;
  refundStatus: string | null;
  dispute: { state: string; respondBy: Date | null } | null;
  isByLink: boolean;
  createdAt: Date | null;
  fulfilledAt: Date | null;
}

export interface Refund {
  id: string;
  razorpayRefundId: string | null;
  amountPaise: number;
  reasonCode: string;
  note: string | null;
  status: string;
  failure: string | null;
  planEnded: boolean;
  by: string | null;
  createdAt: Date | null;
}

export interface RunIssue {
  code: string;
  paymentId?: string;
  razorpayPaymentId?: string;
  workerId?: string;
}

/** One day of Razorpay, compared with our records. */
export interface Run {
  date: string;
  fixed: number;
  issues: RunIssue[];
  issueCount: number;
  razorpayPaise: number;
  ownPaise: number;
  finishedAt: Date | null;
}

/** The night job compares yesterday. After a day and a half it is overdue. */
export const isMissing = (runs: Run[], now = new Date()): boolean =>
  !runs.some(({ finishedAt }) => finishedAt && now.getTime() - finishedAt.getTime() < 36 * 60 * 60 * 1000);

export const TAB_NAMES = ["paid", "review", "refunds", "all"] as const;
export type PaymentTab = (typeof TAB_NAMES)[number];

/** A secret for one pay link: 32 random bytes that only the link contains. */
export async function newLinkToken(): Promise<{ token: string; tokenHash: string }> {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  const token = btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  const tokenHash = [...new Uint8Array(hash)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
  return { token, tokenHash };
}
