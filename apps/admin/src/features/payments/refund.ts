import rules from "@shared/contracts/refund_rules.json";
import type { Role } from "@/lib/permissions";
import type { Payment } from "./payment";

export const REFUND_RULES = rules;

/** One payment at Razorpay, and what can still go back. */
export interface Returnable {
  razorpayPaymentId: string;
  isExtra: boolean;
  leftPaise: number;
}

export const returnable = (payment: Payment): Returnable[] =>
  [payment.razorpayPaymentId, ...payment.duplicatePaymentIds].flatMap((id, index) => {
    const leftPaise = id ? payment.capturedPaise - (payment.refunds[id] ?? 0) : 0;
    return id && leftPaise >= rules.minPaise ? [{ razorpayPaymentId: id, isExtra: index > 0, leftPaise }] : [];
  });

/** What this role may still return. The backend decides again. */
export function limitFor(role: Role, payment: Payment): number {
  const used = Object.values(payment.refunds).reduce((sum, amount) => sum + amount, 0);
  return role === "super_admin" ? Infinity : Math.max(0, rules.adminMaxPaise - used);
}

/** "49.50" becomes 4950. Null when it is no amount in rupees. */
export function toPaise(text: string): number | null {
  const match = /^(\d{1,5})(?:\.(\d{1,2}))?$/.exec(text.trim());
  return match ? Number(match[1]) * 100 + Number((match[2] ?? "").padEnd(2, "0")) : null;
}

/** Inside this time a worker may simply change their mind. */
export const isEarly = (paidAt: Date | null, now = new Date()): boolean =>
  paidAt !== null && now.getTime() - paidAt.getTime() <= rules.changeOfMindHours * 60 * 60 * 1000;
