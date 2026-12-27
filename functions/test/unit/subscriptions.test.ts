import { createHmac } from "node:crypto";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import refundRules from "../../../packages/contracts/refund_rules.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { confirmPaymentOptions, createPurchaseOrderOptions, previewPurchaseOptions } from "../../src/payments/buy_plan.js";
import { reconcileDay, runReconciliationOptions } from "../../src/payments/reconcile.js";
import { REFUND_RULES } from "../../src/payments/refund_rules.js";
import { closePaymentReviewOptions, refundPaymentOptions } from "../../src/payments/refunds.js";
import { checkOpenRefunds, handleEvent, receiveEvent } from "../../src/payments/webhook.js";
import { endPlans, isDaytime } from "../../src/plans/plan_jobs.js";
import { rightsOf } from "../../src/plans/rights.js";
import { dueReminder, remindWorkers, startScheduled } from "../../src/subscriptions/lifecycle.js";
import { newWorker, newWorkerStatus } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";
import { FakeRazorpay } from "../helpers/fake_razorpay.js";

const START = new Date("2027-05-01T06:30:00.000Z");
const DAY = 24 * 60 * 60 * 1000;
const SECRET = "webhook-secret-for-tests";
let store: FakeFirestore;
let razorpay: FakeRazorpay;
let now: Date;
let nextId = 0;

const db = () => store.asFirestore();
const get = (path: string) => store.docs.get(path) ?? {};
const own = () => get("workers/w_one/private/entitlement");
const at = (days: number) => new Date(START.getTime() + days * DAY);
const goTo = (day: number) => (now = at(day));
const services = () => ({ razorpay, readKeys: () => ({ id: ["rzp", "test", "Abcdef123456"].join("_"), secret: "secretForTests123456" }) });
const messages = () => store.in("users/w_one/notifications").map(({ type }) => type);

function send<Schema extends z.ZodType>(uid: string, options: SecureCallOptions<Schema>, payload: unknown) {
  return runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: { uid, phone: null, authTime: now.getTime() / 1000 - 60, hasSecondFactor: uid.startsWith("s_") },
      isAppVerified: true,
    },
    { db: db(), loadSettings: async () => readSettings(undefined), now: () => now, isEmulator: false, warn: () => undefined },
  );
}
const refusal = (promise: Promise<unknown>) =>
  promise.then(
    () => "none",
    (error: unknown) => (error instanceof AppError ? [error.code, ...(error.details?.fields ?? [])].join(" ") : String(error)),
  );
const order = (planId: string) =>
  send("w_one", createPurchaseOrderOptions(services()), { planId }) as Promise<{ paymentId: string; orderId: string }>;
const check = (paymentId: string) => send("w_one", confirmPaymentOptions(services()), { action: "check", paymentId });
const preview = (planId: string) => send("w_one", previewPurchaseOptions, { planId });
async function buy(planId: string) {
  const { paymentId, orderId } = await order(planId);
  const paid = razorpay.pay(orderId);
  const result = await check(paymentId);
  return { paymentId, orderId, payId: paid.id, sub: `subscriptions/sub_${paymentId}`, result };
}
type Bought = Awaited<ReturnType<typeof buy>>;
const refund = ({ paymentId, payId }: Pick<Bought, "paymentId" | "payId">, changes: object = {}, uid = "s_admin") =>
  send(uid, refundPaymentOptions(services()), {
    paymentId, razorpayPaymentId: payId, amountPaise: 9900, reasonCode: "change_of_mind", endPlan: true, reason: "Test", ...changes,
  });
async function hear(event: string, { orderId }: Pick<Bought, "orderId">, extra: object = {}) {
  const body = Buffer.from(JSON.stringify({ event, payload: { payment: { entity: { id: "pay_x", order_id: orderId } }, ...extra } }));
  const signature = createHmac("sha256", SECRET).update(body).digest("hex");
  const eventId = `event_${nextId++}`;
  expect(await receiveEvent(db(), { method: "POST", body, signature, eventId }, SECRET, now)).toBe(200);
  await handleEvent({ db: db(), razorpay }, eventId, now);
}
const compare = (date = "2027-05-01") => reconcileDay({ db: db(), razorpay }, date, now);
const codes = async (date?: string) => ((await compare(date))["issues"] as { code: string }[]).map(({ code }) => code);

function addPlan(id: string, pricePaise: number, services: number) {
  const [tier, days] = id.split("_");
  store.docs.set(`plans/${id}`, {
    tier, name: { en: tier, hi: tier }, durationDays: Number(days), pricePaise, status: "active",
    limits: { services, portfolio: 10, radiusKm: 10, rankBoost: 1, featuredDays: 0, analytics: "none" },
  });
}

beforeEach(() => {
  store = new FakeFirestore();
  razorpay = new FakeRazorpay();
  now = START;
  store.docs.set("app_config/public", { plans: { isOn: true, startedAt: at(-60), trialUntil: null, trialDone: true } });
  store.docs.set("service_areas/up_test_town", {
    level: "locality", parentId: "up_test", ancestorIds: ["up_test"], isActive: true, isServed: true,
    name: { en: "Town", hi: "नगर" }, centroid: { latitude: 26.9, longitude: 84 },
  });
  store.docs.set("users/w_one", { accountStatus: "active", displayName: "Ramesh", createdAt: START });
  store.docs.set("workers/w_one", {
    ...newWorker(START), displayName: "Ramesh Kumar", serviceIds: ["plumber"], primaryServiceId: "plumber",
    homeAreaId: "up_test_town", verificationStatus: "approved", isListed: true,
  });
  store.docs.set("workers/w_one/private/status", newWorkerStatus(START));
  addPlan("starter_30_v1", 9900, 2);
  addPlan("professional_30_v1", 19900, 3);
  store.docs.set("admin_users/s_mod", { role: "moderator", status: "active", zoneIds: [], displayName: "Mo" });
  store.docs.set("admin_users/s_admin", { role: "admin", status: "active", zoneIds: [], displayName: "Ad" });
  store.docs.set("admin_users/s_boss", { role: "super_admin", status: "active", zoneIds: [], displayName: "Bo" });
});

it("has the same rules as the portal", () => expect(refundRules).toEqual(REFUND_RULES));

describe("changing a plan", () => {
  it("upgrade: the example of the product requirements gives 7 days more", async () => {
    const small = await buy("starter_30_v1");
    goTo(15);
    expect(await preview("professional_30_v1")).toEqual({
      kind: "upgrade", startsAt: at(15).toISOString(), endsAt: at(15 + 37).toISOString(), creditDays: 7, amountPaise: 19900,
    });
    const large = await buy("professional_30_v1");
    expect(own()).toMatchObject({ tier: "professional", validUntil: at(52) });
    expect(get(small.sub)).toMatchObject({ status: "replaced", replacedBy: `sub_${large.paymentId}` });
    expect(get(large.sub)).toMatchObject({ kind: "upgrade", creditDays: 7, valuePaise: 19900 + 4950 });
  });

  it("never counts more money than was paid, however often somebody changes", async () => {
    let paid = 0;
    for (const [day, planId, price] of [[0, "starter_30_v1", 9900], [1, "starter_30_v1", 9900], [2, "professional_30_v1", 19900]] as const) {
      goTo(day);
      const { sub } = await buy(planId);
      paid += price;
      expect(Number(get(sub)["valuePaise"])).toBeLessThanOrEqual(paid);
    }
    // 99 for 60 days, of which 2 are used: 30 + floor(credit) days.
    expect(own()["validUntil"]).toEqual(at(2 + 30 + 28));
  });

  it("knows the value of a plan that was bought with M18", async () => {
    const { sub } = await buy("starter_30_v1");
    const { valuePaise: _, valueFrom: __, ...old } = get(sub);
    store.docs.set(sub, old);
    goTo(15);
    expect(await preview("professional_30_v1")).toMatchObject({ creditDays: 7 });
  });

  it("a gift has no money value, and the days of grace neither", async () => {
    await buy("starter_30_v1");
    goTo(31);
    expect(await preview("professional_30_v1")).toMatchObject({ kind: "new", creditDays: 0, endsAt: at(61).toISOString() });
  });

  it("smaller plan: waits for its turn, moves with a renewal and starts by itself", async () => {
    await buy("professional_30_v1");
    goTo(10);
    const small = await buy("starter_30_v1");
    expect(small.result).toMatchObject({ state: "paid", startsAt: at(30).toISOString(), validUntil: at(60).toISOString() });
    expect(get(small.sub)["status"]).toBe("scheduled");
    expect(own()).toMatchObject({ tier: "professional", validUntil: at(30) });
    expect(messages()).toContain("plan_next");
    // Only one can wait.
    expect(await refusal(order("starter_30_v1"))).toBe("not-allowed-now laterPlan");

    await buy("professional_30_v1");
    expect(get(small.sub)).toMatchObject({ startsAt: at(60), endsAt: at(90), graceEndsAt: at(93) });
    goTo(59);
    expect(await startScheduled(db(), now)).toBe(0);
    goTo(60);
    expect(await startScheduled(db(), now)).toBe(1);
    expect(own()).toMatchObject({ tier: "starter", validUntil: at(90) });
    expect(await startScheduled(db(), now)).toBe(0);
    // The plan before it is closed, so the worker is not told that it ended.
    goTo(64);
    expect(await endPlans(db(), now)).toMatchObject({ plans: 0 });
    expect(messages()).not.toContain("plan_ended");
  });

  it("a job that failed for a week costs no paid days", async () => {
    await buy("professional_30_v1");
    await buy("starter_30_v1");
    goTo(37);
    await startScheduled(db(), now);
    expect(own()).toMatchObject({ tier: "starter", validUntil: at(67) });
  });
});

describe("reminders", () => {
  it("come 7, 3 and 1 days before and at the end, once each", async () => {
    await buy("starter_30_v1");
    const counts: Record<number, number> = {};
    for (let day = 20; day <= 34; day += 1) {
      goTo(day);
      for (let hour = 0; hour < 2; hour += 1) {
        counts[day] = (counts[day] ?? 0) + (await remindWorkers(db(), now));
      }
    }
    expect(Object.entries(counts).filter(([, count]) => count > 0)).toEqual([["23", 1], ["27", 1], ["29", 1], ["30", 1]]);
    expect(messages().sort()).toEqual(["plan_ending", "plan_ending", "plan_ending_tomorrow", "plan_grace", "plan_started"]);
    expect(await endPlans(db(), now)).toMatchObject({ plans: 1 });
  });

  it("after a break only the most urgent, and none when a plan follows", async () => {
    expect(dueReminder(at(1), [], at(0.5))).toBe(1);
    expect(dueReminder(at(1), [1], at(0.5))).toBeNull();
    expect(dueReminder(at(8), [], at(0))).toBeNull();
    await buy("professional_30_v1");
    await buy("starter_30_v1");
    goTo(29);
    expect(await remindWorkers(db(), now)).toBe(0);
  });

  it("never at night", () => {
    expect(["03:29", "03:30", "14:29", "14:30", "20:00"].map((time) => isDaytime(new Date(`2027-05-01T${time}:00Z`)))).toEqual([
      false, true, true, false, false,
    ]);
  });
});

describe("refunds", () => {
  it("in full: the plan ends, the money is counted when Razorpay is done", async () => {
    store.attempts = 2;
    const bought = await buy("starter_30_v1");
    goTo(1);
    expect(await refund(bought)).toEqual({ status: "pending", failure: null });
    expect(own()).toMatchObject({ validUntil: at(1), graceUntil: at(1) });
    expect(rightsOf(get("app_config/public"), get("workers/w_one"), own(), at(1)).state).toBe("free");
    expect(get(bought.sub)["status"]).toBe("cancelled");
    expect(get(`payments/${bought.paymentId}`)).toMatchObject({ refundStatus: "pending", refundedPaise: 0 });
    expect(messages()).toContain("refund_started");

    razorpay.refunds[0]!.status = "processed";
    await hear("refund.processed", bought);
    await hear("refund.processed", bought);
    expect(get(`payments/${bought.paymentId}`)).toMatchObject({ refundStatus: "done", refundedPaise: 9900, openRefundId: null, needsReview: false });
    expect(store.in("audit_logs").map(({ action }) => action)).toEqual(["payment.captured", "payment.refund"]);
    expect(await refusal(refund(bought, { amountPaise: 100, endPlan: false }))).toBe("not-allowed-now refundAmount");
  });

  it("of an upgrade or renewal brings the plan from before back", async () => {
    const small = await buy("starter_30_v1");
    goTo(5);
    const renewed = await buy("starter_30_v1");
    goTo(6);
    const large = await buy("professional_30_v1");
    // The days of the first are inside the others.
    expect(await refusal(refund(small))).toBe("not-allowed-now newerPlan");
    await refund(large, { amountPaise: 19900 });
    expect(own()).toMatchObject({ tier: "starter", subscriptionId: `sub_${renewed.paymentId}`, validUntil: at(60), limits: { services: 2 } });
    await refund(renewed);
    expect(own()).toMatchObject({ subscriptionId: `sub_${small.paymentId}`, validUntil: at(30) });
    expect(get(small.sub)).toMatchObject({ status: "active", replacedBy: null });
  });

  it("of a waiting plan only cancels that one, and a waiting plan moves up", async () => {
    const large = await buy("professional_30_v1");
    const small = await buy("starter_30_v1");
    goTo(2);
    await refund(large, { amountPaise: 19900 });
    expect(get(small.sub)).toMatchObject({ status: "scheduled", startsAt: at(2), endsAt: at(32) });
    await refund(small);
    expect(get(small.sub)["status"]).toBe("cancelled");
    expect(await startScheduled(db(), now)).toBe(0);
  });

  it("in parts leaves the plan alone, and the sum never exceeds the payment", async () => {
    razorpay.refundStatus = "processed";
    const bought = await buy("starter_30_v1");
    await refund(bought, { amountPaise: 5000, endPlan: false, reasonCode: "goodwill" });
    expect(own()["validUntil"]).toEqual(at(30));
    expect(await refusal(refund(bought, { amountPaise: 5000, endPlan: false }))).toBe("not-allowed-now refundAmount");
    await refund(bought, { amountPaise: 4900, endPlan: false });
    expect(get(`payments/${bought.paymentId}`)).toMatchObject({ refundedPaise: 9900 });
  });

  it("respects the roles", async () => {
    addPlan("business_30_v1", 79900, 5);
    const bought = await buy("business_30_v1");
    expect(await refusal(refund(bought, { amountPaise: 50000 }, "s_mod"))).toBe("permission-denied");
    expect(await refusal(refund(bought, { amountPaise: 50001 }))).toBe("permission-denied refundLimit");
    razorpay.refundStatus = "processed";
    await refund(bought, { amountPaise: 30000, endPlan: false });
    // The limit is for all refunds of one payment.
    expect(await refusal(refund(bought, { amountPaise: 20001, endPlan: false }))).toBe("permission-denied refundLimit");
    expect(await refund(bought, { amountPaise: 49900 }, "s_boss")).toMatchObject({ status: "processed" });
  });

  it("a lost answer never sends the money twice", async () => {
    const bought = await buy("starter_30_v1");
    razorpay.losesAnswer = true;
    expect(await refund(bought)).toEqual({ status: "requested", failure: null });
    // Not certain yet, so the plan stays and no second refund is possible.
    expect(own()["validUntil"]).toEqual(at(30));
    expect(await refusal(refund(bought))).toBe("not-allowed-now refundOpen");
    expect(await checkOpenRefunds({ db: db(), razorpay }, now)).toBe(1);
    expect(razorpay.refunds).toHaveLength(1);
    expect(own()["validUntil"]).toEqual(START);
  });

  it("is sent again by the hourly job with the same key when Razorpay was down", async () => {
    const bought = await buy("starter_30_v1");
    razorpay.isDown = true;
    await refund(bought);
    await checkOpenRefunds({ db: db(), razorpay }, now);
    razorpay.isDown = false;
    await checkOpenRefunds({ db: db(), razorpay }, now);
    await checkOpenRefunds({ db: db(), razorpay }, now);
    expect(razorpay.refunds).toHaveLength(1);
    expect(new Set(razorpay.keys).size).toBe(1);
  });

  it("refused by Razorpay: the plan stays, staff see why and can try again", async () => {
    const bought = await buy("starter_30_v1");
    razorpay.refusal = "Your account does not have enough balance";
    expect(await refund(bought)).toEqual({ status: "failed", failure: razorpay.refusal });
    expect(own()["validUntil"]).toEqual(at(30));
    expect(messages()).not.toContain("refund_started");
    razorpay.refusal = "";
    expect(await refund(bought)).toMatchObject({ status: "pending" });
  });

  it("that fails days later goes to staff", async () => {
    const bought = await buy("starter_30_v1");
    await refund(bought);
    razorpay.refunds[0]!.status = "failed";
    await hear("refund.failed", bought);
    expect(get(`payments/${bought.paymentId}`)).toMatchObject({
      needsReview: true, reviewReason: "refund_failed", refundStatus: "failed", refunds: { [bought.payId]: 0 },
    });
  });

  it("of a double payment keeps the plan and closes the case", async () => {
    const bought = await buy("starter_30_v1");
    const second = razorpay.pay(bought.orderId);
    await check(bought.paymentId);
    expect(await refusal(refund({ ...bought, payId: second.id }))).toBe("not-allowed-now refundPlan");
    razorpay.refundStatus = "processed";
    await refund({ ...bought, payId: second.id }, { endPlan: false, reasonCode: "duplicate" });
    expect(own()["validUntil"]).toEqual(at(30));
    expect(get(`payments/${bought.paymentId}`)).toMatchObject({ needsReview: false, refundedPaise: 9900 });
  });

  it("made in Razorpay's dashboard are found and shown to staff", async () => {
    const bought = await buy("starter_30_v1");
    razorpay.refundStatus = "processed";
    razorpay.giveBack(bought.payId, 9900);
    await hear("refund.processed", bought);
    await hear("refund.processed", bought);
    expect(get(`payments/${bought.paymentId}`)).toMatchObject({ refundedPaise: 9900, needsReview: true, reviewReason: "refund_elsewhere" });
    const close = () => send("s_admin", closePaymentReviewOptions, { paymentId: bought.paymentId, reason: "Seen" });
    await close();
    expect(await refusal(close())).toBe("not-found");
  });
});

it("a dispute goes to staff with its last day, and the plan stays", async () => {
  const bought = await buy("starter_30_v1");
  await hear("payment.dispute.created", bought, { dispute: { entity: { respond_by: at(7).getTime() / 1000 } } });
  expect(get(`payments/${bought.paymentId}`)).toMatchObject({
    needsReview: true, reviewReason: "dispute", dispute: { state: "created", respondBy: at(7) },
  });
  expect(own()["validUntil"]).toEqual(at(30));
});

describe("the daily comparison", () => {
  it("finds nothing after an ordinary day, and saves the result", async () => {
    const bought = await buy("starter_30_v1");
    razorpay.refundStatus = "processed";
    await refund(bought, { amountPaise: 1000, endPlan: false });
    goTo(1);
    expect(await codes()).toEqual([]);
    expect(get("reconciliation_runs/payments_2027-05-01")).toMatchObject({ checked: 2, fixed: 0, issueCount: 0, razorpayPaise: 9900, ownPaise: 9900 });
  });

  it("repairs a payment that nobody told us about", async () => {
    const { paymentId, orderId } = await order("starter_30_v1");
    razorpay.pay(orderId);
    goTo(1);
    expect(await compare()).toMatchObject({ fixed: 1, issueCount: 0 });
    expect(get(`payments/${paymentId}`)["fulfilledAt"]).toEqual(at(1));
  });

  it("lists every difference that needs a person", async () => {
    const bought = await buy("starter_30_v1");
    razorpay.orders.push({ id: "order_foreign", amount: 500, currency: "INR", receipt: "x" });
    razorpay.pay("order_foreign");
    const cheap = await order("professional_30_v1");
    razorpay.pay(cheap.orderId, { amount: 100 });
    goTo(1);
    expect((await codes()).sort()).toEqual(["not_activated", "unknown_payment"]);

    // Our record claims a payment that Razorpay does not have.
    razorpay.payments = [];
    razorpay.payment = async () => null as never;
    expect(await codes()).toEqual(["not_at_razorpay"]);

    // Somebody has rights that no payment explains.
    store.docs.set(`payments/${bought.paymentId}`, { ...get(`payments/${bought.paymentId}`), fulfilledAt: null });
    expect(await codes("2027-05-03")).toEqual(["plan_without_payment"]);
    store.docs.delete("workers/w_one/private/entitlement");
    expect(await codes("2027-05-03")).toEqual(["plan_not_used"]);
  });

  it("finds refunds of the dashboard and goes on after a broken record", async () => {
    const bought = await buy("starter_30_v1");
    razorpay.refundStatus = "processed";
    razorpay.giveBack(bought.payId, 9900);
    expect(await compare()).toMatchObject({ fixed: 1, issueCount: 0 });
    expect(get(`payments/${bought.paymentId}`)["reviewReason"]).toBe("refund_elsewhere");
    store.docs.set(`payments/${bought.paymentId}`, { razorpayOrderId: bought.orderId });
    razorpay.paymentsOf = async () => Promise.reject(new Error("broken"));
    expect(await codes()).toContain("check_failed");
  });

  it("can be started by admins for today and earlier", async () => {
    const run = (date: string, uid = "s_admin") => send(uid, runReconciliationOptions(services()), { date });
    expect(await run("2027-05-01")).toEqual({ date: "2027-05-01", issueCount: 0 });
    expect(await refusal(run("2027-05-02"))).toBe("invalid-input date");
    expect(await refusal(run("2027-05-01", "s_mod"))).toBe("permission-denied");
  });
});
