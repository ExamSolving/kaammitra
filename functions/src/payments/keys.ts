import { defineSecret } from "firebase-functions/params";
import { AppError } from "../core/errors.js";
import { isEmulator } from "../core/callable.js";

/**
 * On this computer they come from functions/.secret.local, written by
 * scripts/razorpay_test_keys.sh. Live they will be in Secret Manager. They are
 * never in Git, in an app or in a log.
 */
export const razorpayKeyId = defineSecret("RAZORPAY_KEY_ID");
export const razorpayKeySecret = defineSecret("RAZORPAY_KEY_SECRET");
export const razorpayWebhookSecret = defineSecret("RAZORPAY_WEBHOOK_SECRET");

export interface Keys {
  id: string;
  secret: string;
}

/**
 * Module M18 works with test money only. A test payment on the live project
 * would give away plans, and a live key here would take real money. Module M19
 * opens the live mode, after refunds and reconciliation exist.
 */
export function checkKeys(id: string, secret: string, isLocal: boolean): Keys {
  if (!isLocal || !/^rzp_test_[A-Za-z0-9]{6,}$/.test(id) || !/^[A-Za-z0-9]{10,}$/.test(secret)) {
    throw new AppError("not-allowed-now", { fields: ["razorpayKeys"] });
  }
  return { id, secret };
}

export const readKeys = (): Keys => checkKeys(razorpayKeyId.value(), razorpayKeySecret.value(), isEmulator);
