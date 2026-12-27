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
  isByLink: boolean;
  createdAt: Date | null;
  fulfilledAt: Date | null;
}

export const TAB_NAMES = ["paid", "review", "all"] as const;
export type PaymentTab = (typeof TAB_NAMES)[number];

/** A secret for one pay link: 32 random bytes that only the link contains. */
export async function newLinkToken(): Promise<{ token: string; tokenHash: string }> {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  const token = btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  const tokenHash = [...new Uint8Array(hash)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
  return { token, tokenHash };
}
