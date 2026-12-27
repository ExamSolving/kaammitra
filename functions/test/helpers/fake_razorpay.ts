import { RazorpayError, type RazorpayPayment, type RazorpayRefund } from "../../src/payments/razorpay.js";

/** Razorpay as its documentation describes it, with switches for bad days. */
export class FakeRazorpay {
  orders: { id: string; amount: number; currency: string; receipt: string }[] = [];
  payments: RazorpayPayment[] = [];
  isDown = false;
  /** The order is created, but the answer gets lost. */
  losesAnswer = false;

  refunds: RazorpayRefund[] = [];
  /** What Razorpay answers to a new refund. */
  refundStatus: RazorpayRefund["status"] = "pending";
  refusal = "";
  /** Every key that was sent, also repeated ones. */
  keys: string[] = [];

  private check() {
    if (this.isDown) throw new RazorpayError(503, "SERVER_ERROR");
  }
  createOrder = async ({ amountPaise, receipt }: { amountPaise: number; receipt: string }) => {
    this.check();
    const order = { id: `order_${this.orders.length + 1}`, amount: amountPaise, currency: "INR", receipt };
    this.orders.push(order);
    if (this.losesAnswer) {
      this.losesAnswer = false;
      throw new Error("Timeout");
    }
    return order;
  };
  findOrder = async (receipt: string) => this.orders.find((order) => order.receipt === receipt) ?? null;
  payment = async (id: string) => this.payments.find((item) => item.id === id)!;
  paymentsOf = async (orderId: string) => {
    this.check();
    return structuredClone(this.payments.filter(({ order_id }) => order_id === orderId).reverse());
  };
  capture = async (id: string) => {
    const payment = this.payments.find((item) => item.id === id)!;
    if (payment.status !== "authorized") throw new RazorpayError(400, "BAD_REQUEST_ERROR");
    payment.status = "captured";
    return structuredClone(payment);
  };
  refund = async (paymentId: string, { amountPaise, key }: { amountPaise: number; key: string }) => {
    this.check();
    this.keys.push(key);
    if (this.refusal) throw new RazorpayError(400, "BAD_REQUEST_ERROR", this.refusal);
    const known = this.refunds.find(({ receipt }) => receipt === key);
    const refund = known ?? this.giveBack(paymentId, amountPaise, key);
    if (this.losesAnswer) {
      this.losesAnswer = false;
      throw new Error("Timeout");
    }
    return structuredClone(refund);
  };
  refundsOf = async (paymentId: string) => {
    this.check();
    return structuredClone(this.refunds.filter(({ payment_id }) => payment_id === paymentId));
  };
  paymentsBetween = async (_from: Date, _to: Date, count: number, skip: number) => {
    this.check();
    return structuredClone(this.payments.slice(skip, skip + count));
  };
  /** Also what happens when somebody clicks "refund" in the dashboard. */
  giveBack(paymentId: string, amount: number, receipt: string | null = null) {
    const refund: RazorpayRefund = {
      id: `rfnd_${this.refunds.length + 1}`, payment_id: paymentId, amount, status: this.refundStatus, receipt,
    };
    this.refunds.push(refund);
    this.payments.find(({ id }) => id === paymentId)!.amount_refunded += amount;
    return refund;
  }
  /** Somebody pays in the window of Razorpay. */
  pay(orderId: string, changes: Partial<RazorpayPayment> = {}) {
    const payment: RazorpayPayment = {
      id: `pay_number${this.payments.length + 1}`,
      order_id: orderId,
      status: "captured",
      amount: this.orders.find(({ id }) => id === orderId)?.amount ?? 1,
      currency: "INR",
      amount_refunded: 0,
      method: "upi",
      error_code: null,
      error_reason: null,
      ...changes,
    };
    this.payments.push(payment);
    return payment;
  }
}
