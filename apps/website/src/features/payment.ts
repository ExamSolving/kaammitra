import { callBackend } from "@/lib/backend";
import type { Order, Proof } from "@/lib/checkout";

export interface PaymentResult {
  /** `pending` is never shown as a failure. */
  state: "paid" | "pending" | "failed" | "review";
  receiptNumber: string | null;
  /** Later than now when a smaller plan waits for its turn. */
  startsAt: string | null;
  validUntil: string | null;
}

/** What a purchase does right now. The backend works it out again when paid. */
export interface Quote {
  kind: "new" | "renewal" | "upgrade" | "later";
  startsAt: string;
  endsAt: string;
  creditDays: number;
}

export const loadQuote = (planId: string) => callBackend<Quote>("previewPurchase", { planId });

/** The same steps with a login and with a pay link. */
export interface Payer {
  order(): Promise<Order>;
  confirm(paymentId: string, proof: Proof): Promise<PaymentResult>;
  check(paymentId: string): Promise<PaymentResult>;
}

export const signedInPayer = (planId: string): Payer => ({
  order: () => callBackend("createPurchaseOrder", { planId }),
  confirm: (paymentId, proof) => callBackend("confirmPayment", { action: "confirm", paymentId, ...proof }),
  check: (paymentId) => callBackend("confirmPayment", { action: "check", paymentId }),
});

export const linkPayer = (token: string): Payer => ({
  order: () => callBackend("payWithLink", { action: "order", token }),
  confirm: (paymentId, proof) => callBackend("payWithLink", { action: "confirm", token, paymentId, ...proof }),
  check: (paymentId) => callBackend("payWithLink", { action: "check", token, paymentId }),
});

const NAME = "payment";

/** The number stays in the address, so a reload shows the result again. */
export const paymentInAddress = (): string | null => new URLSearchParams(window.location.search).get(NAME);

export function putPaymentInAddress(paymentId: string | null): void {
  const url = new URL(window.location.href);
  if (paymentId) url.searchParams.set(NAME, paymentId);
  else url.searchParams.delete(NAME);
  window.history.replaceState(null, "", url);
}
