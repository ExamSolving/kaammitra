/**
 * What the live project does with payments.
 *
 * - `off`: it has no payment functions and needs no Razorpay secrets.
 * - `test`: Razorpay test keys, and only for the phones in TEST_PAYERS. No money
 *   moves, so nobody else may get a plan this way.
 * - `live`: real money. Only after docs/GO_LIVE_CHECKLIST.md section 7: an
 *   account that Razorpay has verified, and every test payment refunded.
 */
export type PaymentMode = "off" | "test" | "live";

export const PAYMENT_MODE = "test" as PaymentMode;

/** The two test numbers of closed testing, see "Phone numbers for testing" in Firebase. */
export const TEST_PAYERS = ["+916301995727", "+916306937005"];

/** Null is a pay link. Only staff can make one. */
export const mayPay = (phone: string | null, mode: PaymentMode, isEmulator: boolean): boolean =>
  isEmulator || mode !== "test" || phone === null || TEST_PAYERS.includes(phone);
