import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { keySecrets, paymentServices } from "./buy_plan.js";
import { checkRefunds } from "./refunds.js";
import { finishCheck, paymentIdInput, type PaymentServices } from "./purchase.js";

const checkInput = z.strictObject({ paymentId: paymentIdInput });

/** Asks Razorpay again, for example when a worker says that money is gone. */
export const checkPaymentOptions = (services: PaymentServices): StaffCallOptions<typeof checkInput> => ({
  name: "checkPayment",
  access: "staff",
  permission: "payments.reconcile",
  input: checkInput,
  handler: async ({ input, db, tx, audit }) => {
    if (!(await tx.get(db.doc(`payments/${input.paymentId}`))).data()) {
      throw new AppError("not-found");
    }
    audit({
      action: "payment.check",
      targetType: "payments",
      targetId: input.paymentId,
      reason: "Asked Razorpay again",
    });
    return { paymentId: input.paymentId };
  },
  finish: async ({ paymentId }, deps) => {
    const result = await finishCheck(services, deps, String(paymentId));
    await checkRefunds({ db: deps.db, razorpay: services.razorpay }, String(paymentId), deps.now());
    return { ...result };
  },
});

export const checkPayment = secureCallable(checkPaymentOptions(paymentServices), keySecrets);
