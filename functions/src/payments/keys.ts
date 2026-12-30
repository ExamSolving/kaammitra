import { defineSecret } from "firebase-functions/params";
import { AppError } from "../core/errors.js";
import { isEmulator } from "../core/callable.js";
import { PAYMENT_MODE } from "./mode.js";

/**
 * On this computer they come from functions/.secret.local, written by
 * scripts/razorpay_test_keys.sh. The live project has them in Secret Manager. They are
 * never in Git, in an app or in a log.
 */
export const razorpayKeyId = defineSecret("RAZORPAY_KEY_ID");
export const razorpayKeySecret = defineSecret("RAZORPAY_KEY_SECRET");

export interface Keys {
  id: string;
  secret: string;
}

export type Mode = "local" | "test" | "live" | "off";

const mode: Mode = isEmulator ? "local" : PAYMENT_MODE;

/** Real money is possible in the mode `live` only, and test money never there. */
export function checkKeys(id: string, secret: string, isFor: Mode): Keys {
  const known = isFor === "live" ? /^rzp_live_[A-Za-z0-9]{6,}$/ : /^rzp_test_[A-Za-z0-9]{6,}$/;
  if (isFor === "off" || !known.test(id) || !/^[A-Za-z0-9]{10,}$/.test(secret)) {
    throw new AppError("not-allowed-now", { fields: ["razorpayKeys"] });
  }
  return { id, secret };
}

export const isTestKey = (id: string): boolean => !id.startsWith("rzp_live_");

export const readKeys = (): Keys => checkKeys(razorpayKeyId.value(), razorpayKeySecret.value(), mode);
