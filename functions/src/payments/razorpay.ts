import type { Keys } from "./keys.js";

/** Only the fields that we use. Contact and card details are never read. */
export interface RazorpayPayment {
  id: string;
  order_id: string | null;
  status: "created" | "authorized" | "captured" | "refunded" | "failed";
  amount: number;
  currency: string;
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

export interface Razorpay {
  createOrder(order: { amountPaise: number; receipt: string; notes: Record<string, string> }): Promise<RazorpayOrder>;
  /** After a lost answer: did the first try work? */
  findOrder(receipt: string): Promise<RazorpayOrder | null>;
  payment(id: string): Promise<RazorpayPayment>;
  paymentsOf(orderId: string): Promise<RazorpayPayment[]>;
  capture(id: string, amountPaise: number): Promise<RazorpayPayment>;
}

/** An answer from Razorpay that is not a success. Never contains a key. */
export class RazorpayError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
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
  method: item.method ?? null,
  error_code: item.error_code ?? null,
  error_reason: item.error_reason ?? null,
});

/** Five calls do not need a package of their own. */
export function razorpayClient(readKeys: () => Keys, send: typeof fetch = fetch): Razorpay {
  async function call<Result>(method: "GET" | "POST", path: string, body?: object): Promise<Result> {
    const { id, secret } = readKeys();
    const response = await send(`${API}${path}`, {
      method,
      headers: {
        Authorization: `Basic ${Buffer.from(`${id}:${secret}`).toString("base64")}`,
        ...(body && { "Content-Type": "application/json" }),
      },
      ...(body && { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    const answer = (await response.json().catch(() => ({}))) as { error?: { code?: string } };
    if (!response.ok) {
      throw new RazorpayError(response.status, answer.error?.code ?? "UNKNOWN");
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
  };
}
