/** Exported by ../index.ts on the local emulator and when mode.ts is not "off". */
import { isEmulator } from "../core/callable.js";
import { PAYMENT_MODE } from "./mode.js";

export { confirmPayment, createPurchaseOrder, previewPurchase } from "./buy_plan.js";
export { issuePayLink, payWithLink } from "./pay_links.js";
export { runReconciliation } from "./reconcile.js";
export { closePaymentReview, refundPayment } from "./refunds.js";
export { checkPayment } from "./staff_check.js";

// While testing, the app and the hourly check are enough.
if (isEmulator || PAYMENT_MODE === "live") {
  Object.assign(exports, require("./webhook_functions.js"));
}
