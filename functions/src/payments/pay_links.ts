import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { LinkCallOptions, StaffCallOptions } from "../core/secure_call.js";
import { requireZone } from "../workers/staff_worker.js";
import { toMillis } from "../workers/worker_record.js";
import { keySecrets, paymentServices } from "./buy_plan.js";
import {
  describeQuote,
  finishCheck,
  finishOrder,
  paymentIdInput,
  planIdInput,
  prepareOrder,
  proofInput,
  readOwnPayment,
  readPurchase,
  type PaymentServices,
} from "./purchase.js";

const LINK_HOURS = 24;
const workerId = z.string().regex(/^[A-Za-z0-9_-]{3,128}$/);

const linkInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("create"),
    workerId,
    planId: planIdInput,
    /** SHA-256 of a random token. The token itself never comes to the backend. */
    tokenHash: z.string().regex(/^[a-f0-9]{64}$/),
  }),
  z.strictObject({ action: z.literal("revoke"), linkId: z.string().regex(/^[a-f0-9]{64}$/) }),
]);

/** A link for one worker and one plan, for help on the spot or by WhatsApp. */
export const issuePayLinkOptions: StaffCallOptions<typeof linkInput> = {
  name: "issuePayLink",
  access: "staff",
  permission: "payments.link",
  input: linkInput,
  handler: async (context) => {
    const { input, db, tx, now, staff, audit } = context;
    if (input.action === "revoke") {
      const ref = db.doc(`pay_links/${input.linkId}`);
      const link = (await tx.get(ref)).data();
      if (!link || link["usedAt"] || link["revokedAt"]) {
        throw new AppError("not-found");
      }
      const worker = (await tx.get(db.doc(`workers/${String(link["workerId"])}`))).data();
      await requireZone(context, worker?.["homeAreaId"]);
      tx.update(ref, { revokedAt: now });
      audit({
        action: "pay_link.revoke",
        targetType: "workers",
        targetId: String(link["workerId"]),
        reason: "Link stopped",
      });
      return { revoked: true };
    }

    // The same checks as for the worker, so nobody gets a link that fails.
    const { worker } = await readPurchase({ ...context, uid: input.workerId }, input.planId);
    await requireZone(context, worker["homeAreaId"]);
    const expiresAt = new Date(now.getTime() + LINK_HOURS * 60 * 60 * 1000);
    tx.create(db.doc(`pay_links/${input.tokenHash}`), {
      workerId: input.workerId,
      productType: "plan",
      productRef: { planId: input.planId },
      createdBy: staff.uid,
      expiresAt,
      usedAt: null,
      revokedAt: null,
      createdAt: now,
      schemaVersion: 1,
    });
    audit({
      action: "pay_link.create",
      targetType: "workers",
      targetId: input.workerId,
      reason: `Pay link for ${input.planId}`,
      after: { planId: input.planId },
    });
    return { expiresAt: expiresAt.toISOString() };
  },
};

const token = z.string().regex(/^[A-Za-z0-9_-]{43}$/);
const payInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("open"), token }),
  z.strictObject({ action: z.literal("order"), token }),
  z.strictObject({ action: z.literal("confirm"), token, paymentId: paymentIdInput, ...proofInput }),
  z.strictObject({ action: z.literal("check"), token, paymentId: paymentIdInput }),
]);

/** "Ramesh Kumar" becomes "Ramesh K." for whoever else sees the link. */
export const shortName = (name: unknown): string => {
  const [first = "", ...rest] = String(name ?? "").trim().split(/\s+/);
  const last = rest.at(-1);
  return last ? `${first} ${[...last][0]}.` : first;
};

/**
 * Paying with a link, without a login. The token stands for the worker only
 * here: it opens no account and pays for nothing but the plan of the link.
 */
export const payWithLinkOptions = (services: PaymentServices): LinkCallOptions<typeof payInput> => ({
  name: "payWithLink",
  access: "link",
  input: payInput,
  rateLimit: "confirmPayment",
  handler: async (context) => {
    const { input, link } = context;
    if (input.action === "confirm" || input.action === "check") {
      // Also after the link was used: this payment is what used it.
      const proof = input.action === "confirm" ? input : null;
      return { ...(await readOwnPayment(context, input.paymentId, proof, services.readKeys)), action: "check" };
    }
    if (link.data["usedAt"]) {
      throw new AppError("not-allowed-now", { fields: ["linkUsed"] });
    }
    const { planId } = link.data["productRef"] as { planId: string };
    if (input.action === "order") {
      return { ...(await prepareOrder(context, planId, link)), action: "order" };
    }
    const { worker, plan, pricePaise, quote } = await readPurchase(context, planId);
    return {
      action: "open",
      name: shortName(worker["displayName"]),
      plan: { ...plan, planId },
      amountPaise: pricePaise,
      quote: describeQuote(quote),
      linkExpiresAt: new Date(toMillis(link.data["expiresAt"])).toISOString(),
    };
  },
  finish: async ({ action, ...output }, deps) =>
    action === "order"
      ? finishOrder(services, deps, String(output["paymentId"]))
      : action === "check"
        ? { ...(await finishCheck(services, deps, String(output["paymentId"]))) }
        : output,
});

export const issuePayLink = secureCallable(issuePayLinkOptions);
export const payWithLink = secureCallable(payWithLinkOptions(paymentServices), keySecrets);
