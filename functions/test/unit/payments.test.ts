import { createHmac } from "node:crypto";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import { AppError } from "../../src/core/errors.js";
import { hashToken, runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { confirmPaymentOptions, createPurchaseOrderOptions } from "../../src/payments/buy_plan.js";
import { checkKeys } from "../../src/payments/keys.js";
import { issuePayLinkOptions, payWithLinkOptions, shortName } from "../../src/payments/pay_links.js";
import { razorpayClient, RazorpayError, type RazorpayPayment } from "../../src/payments/razorpay.js";
import { financialYear } from "../../src/payments/settle_payment.js";
import { checkPaymentOptions } from "../../src/payments/staff_check.js";
import { checkOpenPayments, handleEvent, receiveEvent } from "../../src/payments/webhook.js";
import { newWorker, newWorkerStatus } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const START = new Date("2027-05-01T06:30:00.000Z");
const DAY = 24 * 60 * 60 * 1000;
const KEYS = { id: "rzp_test_Abcdef123456", secret: "secretForTests123456" };
const WEBHOOK_SECRET = "webhook-secret-for-tests";
const TOKEN = "T".repeat(43);

/** Razorpay as its documentation describes it, with switches for bad days. */
class FakeRazorpay {
  orders: { id: string; amount: number; currency: string; receipt: string }[] = [];
  payments: RazorpayPayment[] = [];
  isDown = false;
  /** The order is created, but the answer gets lost. */
  losesAnswer = false;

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
  /** Somebody pays in the window of Razorpay. */
  pay(orderId: string, changes: Partial<RazorpayPayment> = {}) {
    const payment: RazorpayPayment = {
      id: `pay_number${this.payments.length + 1}`,
      order_id: orderId,
      status: "captured",
      amount: this.orders.find(({ id }) => id === orderId)?.amount ?? 1,
      currency: "INR",
      method: "upi",
      error_code: null,
      error_reason: null,
      ...changes,
    };
    this.payments.push(payment);
    return payment;
  }
}

let store: FakeFirestore;
let razorpay: FakeRazorpay;
let now: Date;
let nextId = 0;

const db = () => store.asFirestore();
const get = (path: string) => store.docs.get(path) ?? {};
const entitlement = () => get("workers/w_one/private/entitlement");
const services = () => ({ razorpay, readKeys: () => KEYS });
const later = (ms: number) => (now = new Date(now.getTime() + ms));
const sign = (orderId: string, paymentId: string, secret = KEYS.secret) =>
  createHmac("sha256", secret).update(`${orderId}|${paymentId}`).digest("hex");

function send<Schema extends z.ZodType>(
  uid: string | null,
  options: SecureCallOptions<Schema>,
  payload: unknown,
  requestId = `request-id-number-${nextId++}`,
) {
  return runSecureCall(
    options,
    {
      data: { requestId, payload },
      caller: uid ? { uid, phone: null, authTime: now.getTime() / 1000 - 60, hasSecondFactor: uid.startsWith("s_") } : null,
      isAppVerified: true,
    },
    { db: db(), loadSettings: async () => readSettings(undefined), now: () => now, isEmulator: false, warn: () => undefined },
  );
}
const refusal = (promise: Promise<unknown>) =>
  promise.then(
    () => "none",
    (error: unknown) => (error instanceof AppError ? [error.code, ...(error.details?.fields ?? [])].join(" ") : "crash"),
  );

const order = (planId = "starter_30_v1", uid = "w_one", requestId?: string) =>
  send(uid, createPurchaseOrderOptions(services()), { planId }, requestId) as Promise<{
    paymentId: string;
    orderId: string;
    keyId: string;
    amountPaise: number;
  }>;
const check = (paymentId: string, uid = "w_one") =>
  send(uid, confirmPaymentOptions(services()), { action: "check", paymentId });
const confirm = (paymentId: string, razorpayPaymentId: string, signature: string, uid = "w_one") =>
  send(uid, confirmPaymentOptions(services()), { action: "confirm", paymentId, razorpayPaymentId, signature });

/** Like Razorpay: signs the message and sends it. */
function deliver(event: string, orderId: string, eventId: string, secret = WEBHOOK_SECRET) {
  const body = Buffer.from(
    JSON.stringify({ event, payload: { payment: { entity: { id: "pay_x", order_id: orderId, email: "a@b.c", contact: "+91" } } } }),
  );
  const signature = createHmac("sha256", secret).update(body).digest("hex");
  return receiveEvent(db(), { method: "POST", body, signature, eventId }, WEBHOOK_SECRET, now);
}
const work = (eventId: string) => handleEvent({ db: db(), razorpay }, eventId, now);

function addWorker(uid: string, changes: object = {}) {
  store.docs.set(`users/${uid}`, { accountStatus: "active", displayName: "Ramesh", createdAt: START });
  store.docs.set(`workers/${uid}`, {
    ...newWorker(START),
    displayName: "Ramesh Kumar",
    serviceIds: ["plumber"],
    primaryServiceId: "plumber",
    homeAreaId: "up_test_town",
    verificationStatus: "approved",
    isListed: true,
    ...changes,
  });
  store.docs.set(`workers/${uid}/private/status`, newWorkerStatus(START));
}
function addPlan(id: string, changes: object = {}) {
  const [tier, days] = id.split("_");
  store.docs.set(`plans/${id}`, {
    tier,
    name: { en: tier, hi: tier },
    durationDays: Number(days),
    pricePaise: 9900,
    limits: { services: 3, portfolio: 10, radiusKm: 10, rankBoost: 1, featuredDays: 0, analytics: "none" },
    status: "active",
    version: 1,
    ...changes,
  });
}
const activations = () => store.in("subscriptions").length;
const days = (from: Date, count: number) => new Date(from.getTime() + count * DAY);

beforeEach(() => {
  store = new FakeFirestore();
  razorpay = new FakeRazorpay();
  now = START;
  store.docs.set("app_config/public", { plans: { isOn: true, startedAt: days(START, -60), trialUntil: null, trialDone: true } });
  store.docs.set("service_areas/up_test_town", {
    level: "locality", parentId: "up_test", ancestorIds: ["up_test"], isActive: true, isServed: true,
    name: { en: "Town", hi: "नगर" }, centroid: { latitude: 26.9, longitude: 84 },
  });
  addWorker("w_one");
  addWorker("w_two");
  addPlan("starter_30_v1");
  addPlan("starter_90_v1", { pricePaise: 24900 });
  addPlan("business_30_v1", { pricePaise: 49900 });
  addPlan("starter_30_v2", { status: "inactive" });
  store.docs.set("admin_users/s_mod", { role: "moderator", status: "active", zoneIds: [] });
  store.docs.set("admin_users/s_admin", { role: "admin", status: "active", zoneIds: [] });
});

describe("a payment that works", () => {
  it("starts the plan with a receipt, a message and an entry in the log", async () => {
    const { paymentId, orderId, keyId, amountPaise } = await order();
    expect({ keyId, amountPaise }).toEqual({ keyId: KEYS.id, amountPaise: 9900 });
    expect(razorpay.orders).toEqual([{ id: orderId, amount: 9900, currency: "INR", receipt: paymentId }]);
    const paid = razorpay.pay(orderId);
    expect(entitlement()).toEqual({});

    expect(await confirm(paymentId, paid.id, sign(orderId, paid.id))).toEqual({
      state: "paid",
      receiptNumber: "KM/2027-28/000001",
      validUntil: days(START, 30).toISOString(),
    });
    expect(get(`payments/${paymentId}`)).toMatchObject({
      status: "captured", isOpen: false, method: "upi", razorpayPaymentId: paid.id, fulfilledAt: START,
      subscriptionId: `sub_${paymentId}`, isTest: true,
    });
    expect(entitlement()).toMatchObject({ planId: "starter_30_v1", tier: "starter", source: "payment", validUntil: days(START, 30) });
    expect(get(`subscriptions/sub_${paymentId}`)).toMatchObject({ status: "active", paymentId, source: "payment" });
    expect([...store.docs.values()].filter((item) => item["type"] === "plan_started")).toHaveLength(1);
    expect(store.in("audit_logs")).toMatchObject([{ action: "payment.captured", actorRole: "system" }]);
    // No secret and nothing about the payer.
    expect(JSON.stringify([...store.docs])).not.toContain(KEYS.secret);
  });

  it("takes a payment that Razorpay only approved", async () => {
    const { paymentId, orderId } = await order();
    razorpay.pay(orderId, { status: "authorized" });
    expect(await check(paymentId)).toMatchObject({ state: "paid" });
    expect(razorpay.payments[0]!.status).toBe("captured");
  });

  it("counts receipts one after another, also for another worker", async () => {
    for (const [uid, number] of [["w_one", 1], ["w_two", 2]] as const) {
      const { paymentId, orderId } = await order("starter_30_v1", uid);
      razorpay.pay(orderId);
      expect(await check(paymentId, uid)).toMatchObject({ receiptNumber: `KM/2027-28/00000${number}` });
    }
  });
});

describe("exactly one activation", () => {
  it("when the browser and five equal messages arrive in any order", async () => {
    store.attempts = 2;
    const { paymentId, orderId } = await order();
    const paid = razorpay.pay(orderId);
    expect(await deliver("payment.captured", orderId, "event_1")).toBe(200);
    await work("event_1");
    expect(activations()).toBe(1);
    for (let time = 0; time < 5; time += 1) {
      expect(await deliver("payment.captured", orderId, "event_1")).toBe(200);
      await work("event_1");
    }
    await deliver("order.paid", orderId, "event_2");
    await work("event_2");
    await confirm(paymentId, paid.id, sign(orderId, paid.id));
    await checkOpenPayments({ db: db(), razorpay }, days(now, 1));
    expect(activations()).toBe(1);
    expect(get("counters/receipt_2027_28")).toEqual({ value: 1 });
    expect(entitlement()["validUntil"]).toEqual(days(START, 30));
  });

  it("when a late message about a failure comes after the success", async () => {
    const { paymentId, orderId } = await order();
    razorpay.pay(orderId, { status: "failed", error_code: "BAD_REQUEST_ERROR", error_reason: "payment_failed" });
    expect(await check(paymentId)).toMatchObject({ state: "failed" });
    expect(entitlement()).toEqual({});
    razorpay.pay(orderId);
    expect(await check(paymentId)).toMatchObject({ state: "paid" });
    await deliver("payment.failed", orderId, "event_late");
    await work("event_late");
    expect(get(`payments/${paymentId}`)).toMatchObject({ status: "captured", failure: null });
  });

  it("when the window was closed: the hourly job finds the payment", async () => {
    const { orderId } = await order();
    razorpay.pay(orderId);
    later(5 * 60_000);
    expect(await checkOpenPayments({ db: db(), razorpay }, now)).toBe(0);
    later(10 * 60_000);
    expect(await checkOpenPayments({ db: db(), razorpay }, now)).toBe(1);
    expect(activations()).toBe(1);
  });

  it("when the money comes after the order got old", async () => {
    const { paymentId, orderId } = await order();
    later(2 * DAY);
    await checkOpenPayments({ db: db(), razorpay }, now);
    expect(get(`payments/${paymentId}`)).toMatchObject({ status: "expired", isOpen: false });
    razorpay.pay(orderId);
    await deliver("payment.captured", orderId, "event_1");
    await work("event_1");
    expect(entitlement()["validUntil"]).toEqual(days(now, 30));
  });

  it("when two payments arrive for one order: staff look at the second", async () => {
    const { paymentId, orderId } = await order();
    razorpay.pay(orderId);
    razorpay.pay(orderId);
    expect(await check(paymentId)).toMatchObject({ state: "paid" });
    await check(paymentId);
    expect(activations()).toBe(1);
    expect(get(`payments/${paymentId}`)).toMatchObject({ needsReview: true, reviewReason: "paid_twice" });
    expect(get(`payments/${paymentId}`)["duplicatePaymentIds"]).toHaveLength(1);
  });
});

describe("orders", () => {
  it("are used again after a double tap, in a second tab and after a lost answer", async () => {
    const first = await order("starter_30_v1", "w_one", "request-id-same-tap");
    expect(await order("starter_30_v1", "w_one", "request-id-same-tap")).toEqual(first);
    expect(await order()).toEqual(first);
    expect(razorpay.orders).toHaveLength(1);
    later(31 * 60_000);
    expect((await order()).paymentId).not.toBe(first.paymentId);

    razorpay.losesAnswer = true;
    expect(await refusal(order("starter_90_v1"))).toBe("crash");
    const again = await order("starter_90_v1");
    expect(razorpay.orders.filter(({ receipt }) => receipt === again.paymentId)).toHaveLength(1);
  });

  it("are refused for wrong plans and workers", async () => {
    expect(await refusal(order("starter_30_v2"))).toBe("not-found");
    expect(await refusal(order("starter_30_v9"))).toBe("not-found");
    expect(await refusal(send("w_one", createPurchaseOrderOptions(services()), { planId: "starter_30_v1", amountPaise: 1 }))).toBe(
      "invalid-input amountPaise",
    );
    addWorker("w_new", { verificationStatus: "pending" });
    expect(await refusal(order("starter_30_v1", "w_new"))).toBe("not-allowed-now notApproved");
    store.docs.set("app_config/public", { plans: { isOn: false } });
    expect(await refusal(order())).toBe("not-allowed-now plans");
    expect(razorpay.orders).toEqual([]);
  });

  it("are limited to ten in an hour", async () => {
    for (let time = 0; time < 10; time += 1) {
      await order();
      // Sold plans are used again, so each needs a new one.
      for (const path of store.docs.keys()) if (path.startsWith("payments/")) store.docs.delete(path);
    }
    expect(await refusal(order())).toBe("too-many-requests");
  });
});

describe("cheating", () => {
  it("with a wrong signature, another person's payment or a cheaper one", async () => {
    const mine = await order("business_30_v1");
    const cheap = await order("starter_30_v1", "w_two");
    const paid = razorpay.pay(cheap.orderId);

    expect(await refusal(confirm(mine.paymentId, paid.id, "0".repeat(64)))).toBe("invalid-input signature");
    // A real signature, but of the cheap order.
    expect(await refusal(confirm(mine.paymentId, paid.id, sign(cheap.orderId, paid.id)))).toBe("invalid-input signature");
    expect(await refusal(check(cheap.paymentId))).toBe("not-found");
    // Even a correct signature proves nothing without Razorpay.
    expect(await confirm(mine.paymentId, paid.id, sign(mine.orderId, paid.id))).toMatchObject({ state: "pending" });
    expect(activations()).toBe(0);
  });

  it("with another amount goes to staff and starts no plan", async () => {
    const { paymentId, orderId } = await order();
    razorpay.pay(orderId, { amount: 100 });
    expect(await check(paymentId)).toMatchObject({ state: "review" });
    expect(get(`payments/${paymentId}`)).toMatchObject({ status: "needs_review", needsReview: true, reviewReason: "wrong_amount" });
    expect(activations()).toBe(0);
  });

  it("with a message that is not from Razorpay", async () => {
    const { orderId } = await order();
    expect(await deliver("payment.captured", orderId, "event_1", "another-secret-for-tests")).toBe(400);
    const body = Buffer.from("{}");
    const signature = createHmac("sha256", "").update(body).digest("hex");
    // Without a secret on our side, nothing is accepted.
    expect(await receiveEvent(db(), { method: "POST", body, signature, eventId: "event_1" }, "", now)).toBe(400);
    expect(await receiveEvent(db(), { method: "GET", body, signature, eventId: "event_1" }, WEBHOOK_SECRET, now)).toBe(405);
    expect(store.in("payment_events")).toEqual([]);
    // A true signature, but nothing was paid.
    await deliver("payment.captured", orderId, "event_2");
    await work("event_2");
    expect(activations()).toBe(0);
    expect(JSON.stringify(store.in("payment_events"))).not.toContain("a@b.c");
  });
});

it("tries a message again and gives up after five times", async () => {
  const { orderId } = await order();
  razorpay.pay(orderId);
  await deliver("payment.captured", orderId, "event_1");
  razorpay.isDown = true;
  for (let time = 1; time < 5; time += 1) {
    await expect(work("event_1")).rejects.toThrow("503");
    expect(get("payment_events/event_1")).toMatchObject({ attempts: time, processedAt: null });
  }
  await work("event_1");
  expect(get("payment_events/event_1")).toMatchObject({ attempts: 5, result: "failed" });
  // Nothing is lost: the hourly job repairs it.
  razorpay.isDown = false;
  later(DAY / 24);
  expect(await checkOpenPayments({ db: db(), razorpay }, now)).toBe(1);
});

describe("the length of a plan", () => {
  const buy = async (planId: string) => {
    const { paymentId, orderId } = await order(planId);
    razorpay.pay(orderId);
    return check(paymentId);
  };

  it("grows with an early renewal and counts from the old end in the days of grace", async () => {
    await buy("starter_30_v1");
    later(20 * DAY);
    await buy("starter_90_v1");
    expect(entitlement()["validUntil"]).toEqual(days(START, 120));
    expect(store.in("subscriptions").map(({ status }) => status)).toEqual(["replaced", "active"]);
    now = days(START, 121);
    await buy("starter_30_v1");
    expect(entitlement()["validUntil"]).toEqual(days(START, 150));
    now = days(START, 170);
    await buy("starter_30_v1");
    expect(entitlement()["validUntil"]).toEqual(days(now, 30));
  });

  it("starts after the free trial, so buying early costs no days", async () => {
    store.docs.set("app_config/public", {
      plans: { isOn: true, startedAt: days(START, 1), trialUntil: days(START, 60), trialDone: false },
    });
    await buy("starter_30_v1");
    expect(entitlement()["validUntil"]).toEqual(days(START, 90));
  });

  it("is not mixed with another paid plan until M19", async () => {
    const late = await order("business_30_v1");
    await buy("starter_30_v1");
    expect(await refusal(order("business_30_v1"))).toBe("not-allowed-now otherPlan");
    // Ordered before, paid afterwards: nobody loses a plan unseen.
    razorpay.pay(late.orderId);
    expect(await check(late.paymentId)).toMatchObject({ state: "review" });
    expect(entitlement()["tier"]).toBe("starter");
  });
});

describe("a pay link", () => {
  const issue = (changes: object = {}, uid = "s_mod") =>
    send(uid, issuePayLinkOptions, {
      action: "create", workerId: "w_one", planId: "starter_30_v1", tokenHash: hashToken(TOKEN), ...changes,
    });
  const use = (payload: object) => send(null, payWithLinkOptions(services()), { token: TOKEN, ...payload });

  it("pays one plan of one worker without a login, and only once", async () => {
    await issue();
    expect(JSON.stringify([...store.docs])).not.toContain(TOKEN);
    const page = await use({ action: "open" });
    expect(page).toMatchObject({ name: "Ramesh K.", amountPaise: 9900, endsAt: days(START, 30).toISOString() });
    expect(JSON.stringify(page)).not.toContain("w_one");

    const { paymentId, orderId } = (await use({ action: "order" })) as { paymentId: string; orderId: string };
    const paid = razorpay.pay(orderId);
    const proof = { action: "confirm", paymentId, razorpayPaymentId: paid.id, signature: sign(orderId, paid.id) };
    expect(await use(proof)).toMatchObject({ state: "paid" });
    expect(get(`payments/${paymentId}`)).toMatchObject({ workerId: "w_one", initiatedVia: "pay_link" });
    expect(await use({ action: "check", paymentId })).toMatchObject({ state: "paid" });
    expect(await refusal(use({ action: "open" }))).toBe("not-allowed-now linkUsed");
    expect(await refusal(use({ action: "order" }))).toBe("not-allowed-now linkUsed");
  });

  it("shows nothing about other payments", async () => {
    await issue();
    const other = await order("starter_30_v1", "w_two");
    expect(await refusal(use({ action: "check", paymentId: other.paymentId }))).toBe("not-found");
  });

  it("ends after a day, when staff stop it, and never works when invented", async () => {
    expect(await refusal(use({ action: "open" }))).toBe("not-found");
    await issue();
    later(DAY);
    expect(await refusal(use({ action: "open" }))).toBe("not-found");
    now = START;
    await send("s_mod", issuePayLinkOptions, { action: "revoke", linkId: hashToken(TOKEN) });
    expect(await refusal(use({ action: "order" }))).toBe("not-found");
    expect(store.in("audit_logs").map(({ action }) => action)).toEqual(["pay_link.create", "pay_link.revoke"]);
  });

  it("needs a plan on sale and a worker of the own zones", async () => {
    expect(await refusal(issue({ planId: "starter_30_v2" }))).toBe("not-found");
    store.docs.set("admin_users/s_mod", { role: "moderator", status: "active", zoneIds: ["up_other"] });
    expect(await refusal(issue())).toBe("permission-denied zoneId");
    expect(await refusal(issue({}, "w_one"))).toBe("second-factor-required");
  });
});

it("lets admins ask Razorpay again, with an entry in the log", async () => {
  const { paymentId, orderId } = await order();
  razorpay.pay(orderId);
  const ask = (uid: string) => send(uid, checkPaymentOptions(services()), { paymentId });
  expect(await refusal(ask("s_mod"))).toBe("permission-denied");
  expect(await ask("s_admin")).toMatchObject({ state: "paid" });
  expect(store.in("audit_logs").map(({ action }) => action)).toContain("payment.check");
});

describe("small rules", () => {
  it("accept only test keys, and only on this computer", () => {
    expect(checkKeys(KEYS.id, KEYS.secret, true)).toEqual(KEYS);
    for (const [id, secret, isLocal] of [
      ["rzp_live_Abcdef123456", KEYS.secret, true],
      [KEYS.id, KEYS.secret, false],
      ["not_set", "not_set", true],
      ["", "", true],
    ] as const) {
      expect(() => checkKeys(id, secret, isLocal)).toThrow(AppError);
    }
  });

  it("know India's financial year and short names", () => {
    expect(financialYear(new Date("2027-03-31T18:29:00Z"))).toBe("2026-27");
    expect(financialYear(new Date("2027-03-31T18:31:00Z"))).toBe("2027-28");
    expect(["Ramesh Kumar", "Ramesh", "रमेश कुमार यादव", ""].map(shortName)).toEqual(["Ramesh K.", "Ramesh", "रमेश य.", ""]);
  });

  it("talk to Razorpay in its own format and keep the key out of errors", async () => {
    const sent: [string, RequestInit][] = [];
    const answer = (status: number, body: object) =>
      razorpayClient(() => KEYS, (async (url: string, init: RequestInit) => {
        sent.push([url, init]);
        return new Response(JSON.stringify(body), { status });
      }) as typeof fetch);
    await answer(200, { id: "order_1" }).createOrder({ amountPaise: 9900, receipt: "abc", notes: { planId: "x" } });
    expect(sent[0]![0]).toBe("https://api.razorpay.com/v1/orders");
    expect(JSON.parse(String(sent[0]![1].body))).toEqual({ amount: 9900, currency: "INR", receipt: "abc", notes: { planId: "x" } });
    expect((sent[0]![1].headers as Record<string, string>)["Authorization"]).toBe(`Basic ${btoa(`${KEYS.id}:${KEYS.secret}`)}`);
    const error = await answer(401, { error: { code: "BAD_REQUEST_ERROR", description: "wrong" } }).payment("pay_1").catch(String);
    expect(error).toBe("RazorpayError: Razorpay answered 401 BAD_REQUEST_ERROR");
  });
});
