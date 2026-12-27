import type { Keys } from "./keys.js";

/** Only the fields that we use. Contact and card details are never read. */
export interface RazorpayPayment {
  id: string;
  order_id: string | null;
  status: "created" | "authorized" | "captured" | "refunded" | "failed";
  amount: number;
  currency: string;
  amount_refunded: number;
  method: string | null;
  error_code: string | null;
  error_reason: string | null;
}

export interface RazorpayOrder {
  id: string;
  amount: number;
  currency: string;
  receipt: string | null;
}

export interface RazorpayRefund {
  id: string;
  payment_id: string;
  amount: number;
  status: "pending" | "processed" | "failed";
  /** The ID of our own record. Empty for refunds made in the dashboard. */
  receipt: string | null;
}

export interface Razorpay {
  createOrder(order: { amountPaise: number; receipt: string; notes: Record<string, string> }): Promise<RazorpayOrder>;
  /** After a lost answer: did the first try work? */
  findOrder(receipt: string): Promise<RazorpayOrder | null>;
  payment(id: string): Promise<RazorpayPayment>;
  paymentsOf(orderId: string): Promise<RazorpayPayment[]>;
  capture(id: string, amountPaise: number): Promise<RazorpayPayment>;
  /** The same key again returns the same refund. */
  refund(paymentId: string, refund: { amountPaise: number; key: string }): Promise<RazorpayRefund>;
  refundsOf(paymentId: string): Promise<RazorpayRefund[]>;
  /** One page of all payments that were started in this time. */
  paymentsBetween(from: Date, to: Date, count: number, skip: number): Promise<RazorpayPayment[]>;
}

/** An answer from Razorpay that is not a success. Never contains a key. */
export class RazorpayError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    /** Razorpay's own words for staff, for example "insufficient balance". */
    readonly description = "",
  ) {
    super(`Razorpay answered ${status} ${code}`);
    this.name = "RazorpayError";
  }
}

const API = "https://api.razorpay.com/v1";
const TIMEOUT_MS = 10_000;

const pickPayment = (item: RazorpayPayment): RazorpayPayment => ({
  id: item.id,
  order_id: item.order_id ?? null,
  status: item.status,
  amount: item.amount,
  currency: item.currency,
  amount_refunded: item.amount_refunded ?? 0,
  method: item.method ?? null,
  error_code: item.error_code ?? null,
  error_reason: item.error_reason ?? null,
});

const pickRefund = (item: RazorpayRefund): RazorpayRefund => ({
  id: item.id,
  payment_id: item.payment_id,
  amount: item.amount,
  status: item.status,
  receipt: item.receipt ?? null,
});

/** A few calls do not need a package of their own. */
export function razorpayClient(readKeys: () => Keys, send: typeof fetch = fetch): Razorpay {
  async function call<Result>(method: "GET" | "POST", path: string, body?: object, headers: object = {}): Promise<Result> {
    const { id, secret } = readKeys();
    const response = await send(`${API}${path}`, {
      method,
      headers: {
        Authorization: `Basic ${Buffer.from(`${id}:${secret}`).toString("base64")}`,
        ...(body && { "Content-Type": "application/json" }),
        ...headers,
      },
      ...(body && { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    const answer = (await response.json().catch(() => ({}))) as { error?: { code?: string; description?: string } };
    if (!response.ok) {
      throw new RazorpayError(response.status, answer.error?.code ?? "UNKNOWN", answer.error?.description?.slice(0, 300));
    }
    return answer as Result;
  }

  return {
    createOrder: ({ amountPaise, receipt, notes }) =>
      call("POST", "/orders", { amount: amountPaise, currency: "INR", receipt, notes }),
    async findOrder(receipt) {
      const { items } = await call<{ items: RazorpayOrder[] }>(
        "GET",
        `/orders?receipt=${encodeURIComponent(receipt)}&count=5`,
      );
      return items.find((order) => order.receipt === receipt) ?? null;
    },
    payment: async (id) => pickPayment(await call("GET", `/payments/${encodeURIComponent(id)}`)),
    async paymentsOf(orderId) {
      const { items } = await call<{ items: RazorpayPayment[] }>(
        "GET",
        `/orders/${encodeURIComponent(orderId)}/payments`,
      );
      return items.map(pickPayment);
    },
    capture: async (id, amountPaise) =>
      pickPayment(
        await call("POST", `/payments/${encodeURIComponent(id)}/capture`, { amount: amountPaise, currency: "INR" }),
      ),
    refund: async (paymentId, { amountPaise, key }) =>
      pickRefund(
        await call(
          "POST",
          `/payments/${encodeURIComponent(paymentId)}/refund`,
          { amount: amountPaise, speed: "normal", receipt: key },
          { "X-Refund-Idempotency": key },
        ),
      ),
    async refundsOf(paymentId) {
      const { items } = await call<{ items: RazorpayRefund[] }>(
        "GET",
        `/payments/${encodeURIComponent(paymentId)}/refunds?count=100`,
      );
      return items.map(pickRefund);
    },
    async paymentsBetween(from, to, count, skip) {
      const seconds = (time: Date) => Math.floor(time.getTime() / 1000);
      const { items } = await call<{ items: RazorpayPayment[] }>(
        "GET",
        // The end counts too, so the next day starts one second later.
        `/payments?from=${seconds(from)}&to=${seconds(to) - 1}&count=${count}&skip=${skip}`,
      );
      return items.map(pickPayment);
    },
  };
}
