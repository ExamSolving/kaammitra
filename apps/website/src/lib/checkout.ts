/** What the backend sends to open the payment window. Never a secret. */
export interface Order {
  paymentId: string;
  orderId: string;
  keyId: string;
  amountPaise: number;
  currency: string;
  expiresAt: string;
}

/** What Razorpay gives after a payment. The backend checks it. */
export interface Proof {
  razorpayPaymentId: string;
  signature: string;
}

interface RazorpayWindow {
  open(): void;
}
type RazorpayClass = new (options: Record<string, unknown>) => RazorpayWindow;

const SCRIPT = "https://checkout.razorpay.com/v1/checkout.js";
let loading: Promise<RazorpayClass> | undefined;

/** Razorpay asks for its own script from its own server, so it is never copied. */
export function loadCheckout(): Promise<RazorpayClass> {
  loading ??= new Promise<RazorpayClass>((resolve, reject) => {
    const script = document.createElement("script");
    script.src = SCRIPT;
    script.onload = () => resolve((window as unknown as { Razorpay: RazorpayClass }).Razorpay);
    script.onerror = () => {
      script.remove();
      loading = undefined;
      reject(new Error("The payment window could not be loaded."));
    };
    document.head.append(script);
  });
  return loading;
}

/**
 * Opens Razorpay's window. Null means that it was closed, which does not mean
 * that nothing was paid.
 */
export async function pay(order: Order, texts: { description: string; phone: string | null; language: string }) {
  const Razorpay = await loadCheckout();
  const secondsLeft = Math.floor((Date.parse(order.expiresAt) - Date.now()) / 1000);
  return new Promise<Proof | null>((resolve) => {
    new Razorpay({
      key: order.keyId,
      order_id: order.orderId,
      amount: order.amountPaise,
      currency: order.currency,
      name: "KaamMitra",
      description: texts.description,
      ...(texts.phone && { prefill: { contact: texts.phone } }),
      config: { display: { language: texts.language } },
      theme: { color: "#0B4FC4" },
      timeout: Math.min(Math.max(secondsLeft, 180), 900),
      modal: { confirm_close: true, ondismiss: () => resolve(null) },
      handler: (result: { razorpay_payment_id: string; razorpay_signature: string }) =>
        resolve({ razorpayPaymentId: result.razorpay_payment_id, signature: result.razorpay_signature }),
    }).open();
  });
}
