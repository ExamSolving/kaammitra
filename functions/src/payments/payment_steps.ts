import type { Step } from "../timers.js";
import { indiaDate } from "../jobs/job_time.js";
import { DAY } from "../subscriptions/periods.js";
import { keySecrets, paymentServices } from "./buy_plan.js";
import { reconcileDay } from "./reconcile.js";
import { checkOpenPayments, checkOpenRefunds } from "./webhook.js";

const { razorpay } = paymentServices;

/** Work of the usual timers. Timers of their own would cost money each month. */
export const paymentSteps = {
  secrets: keySecrets.secrets,
  hour: [
    { name: "Open payments checked", run: (db, now) => checkOpenPayments({ db, razorpay }, now) },
    { name: "Open refunds checked", run: (db, now) => checkOpenRefunds({ db, razorpay }, now) },
  ] satisfies Step[],
  night: [
    {
      name: "Payments compared",
      run: async (db, now) =>
        (await reconcileDay({ db, razorpay }, indiaDate(new Date(now.getTime() - DAY)), now))["issueCount"],
    },
  ] satisfies Step[],
};
