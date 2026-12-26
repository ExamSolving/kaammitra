import { readFileSync } from "node:fs";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import rules from "../../../packages/contracts/operation_rules.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { newBooking } from "../../src/jobs/booking_record.js";
import { liftEndedBlocks, setUserAccountStatusOptions } from "../../src/operations/account_status.js";
import { deliverBroadcast, sendBroadcastOptions } from "../../src/operations/broadcasts.js";
import { countDay, countRecentDays, exportReportOptions, STAT_FIELDS } from "../../src/operations/daily_stats.js";
import { noteFollowUpOptions } from "../../src/operations/follow_up.js";
import { OPERATION_RULES } from "../../src/operations/operation_rules.js";
import { resolveBookingDisputeOptions } from "../../src/operations/resolve_dispute.js";
import { newWorker } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const DAY = 24 * 60 * 60 * 1000;
/** Friday noon in India. */
const START = new Date("2027-01-15T06:30:00.000Z");
const ID = "e_sample";
let now: Date;
let store: FakeFirestore;
let nextId = 0;

function send<Schema extends z.ZodType>(options: SecureCallOptions<Schema>, payload: unknown, uid = "s_admin") {
  return runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: { uid, phone: null, authTime: now.getTime() / 1000 - 60, hasSecondFactor: true },
      isAppVerified: true,
    },
    {
      db: store.asFirestore(),
      loadSettings: async () => readSettings(undefined),
      now: () => now,
      isEmulator: false,
      warn: () => undefined,
    },
  );
}
const refusal = (promise: Promise<unknown>) =>
  promise.then(
    () => "none",
    (error: unknown) =>
      error instanceof AppError ? [error.code, ...(error.details.fields ?? [])].join(" ") : String(error),
  );
const sample = (name: string) =>
  JSON.parse(readFileSync(`../packages/contracts/samples/${name}_request.json`, "utf8")).payload;
const get = (path: string) => store.docs.get(path) ?? {};
const change = (path: string, changes: object) => store.docs.set(path, { ...get(path), ...changes });
const messages = (uid: string) => store.in(`users/${uid}/notifications`).map(({ type }) => type);
const later = (days: number) => (now = new Date(now.getTime() + days * DAY));
const actions = () => store.in("audit_logs").map(({ action }) => action);

const job = {
  customerId: "c_anita",
  workerId: "w_ramesh",
  participants: ["c_anita", "w_ramesh"],
  customerFirstName: "Anita",
  workerName: "Ramesh Kumar",
  serviceId: "plumber",
  areaId: "town",
  zoneId: "zone",
  preferredDate: "2027-01-16",
  timeSlot: "morning",
  status: "accepted",
};

beforeEach(() => {
  now = START;
  store = new FakeFirestore();
  const user = { accountStatus: "active", homeAreaId: "town", activeMode: "customer" };
  store.docs.set("users/c_anita", { ...user, counters: { openEnquiries: 1 } });
  store.docs.set("users/w_ramesh", { ...user, activeMode: "worker" });
  store.docs.set("workers/w_ramesh", { ...newWorker(START), isListed: true, homeAreaId: "town" });
  store.docs.set("service_areas/town", { type: "locality", zoneId: "zone" });
  store.docs.set("service_areas/village", { type: "locality", zoneId: "other_zone" });
  const staff = { displayName: "Staff", status: "active", zoneIds: [] };
  store.docs.set("admin_users/s_mod", { ...staff, role: "moderator" });
  store.docs.set("admin_users/s_away", { ...staff, role: "admin", zoneIds: ["other_zone"] });
  store.docs.set("admin_users/s_admin", { ...staff, role: "admin" });
});

it("has the same rules as the portal", () => expect(rules).toEqual(OPERATION_RULES));

describe("blocking a customer", () => {
  const block = (changes: object = {}, by = "s_mod") =>
    send(setUserAccountStatusOptions, { ...sample("block_customer"), ...changes }, by);
  const unblock = (by = "s_mod") =>
    send(setUserAccountStatusOptions, { action: "unblock", uid: "c_anita", note: "Talked to her" }, by);
  const status = () => get("users/c_anita")["accountStatus"];

  it("ends open enquiries and says why", async () => {
    store.docs.set(`enquiries/${ID}`, { ...job, status: "pending" });
    await block();
    expect(get("users/c_anita")).toMatchObject({
      accountStatus: "suspended",
      block: { reasonCode: "false_enquiries", until: new Date(START.getTime() + 7 * DAY) },
      counters: { openEnquiries: 0 },
    });
    expect(get(`enquiries/${ID}`)["status"]).toBe("cancelled");
    expect(messages("w_ramesh")).toEqual(["enquiry_cancelled"]);
    await unblock();
    expect(get("users/c_anita")).toMatchObject({ accountStatus: "active", block: null });
    expect(actions()).toEqual(["customer.block", "customer.unblock"]);
  });

  it("follows the roles", async () => {
    expect(await refusal(block({ days: 8 }))).toBe("permission-denied days");
    expect(await refusal(block({ days: null }))).toBe("permission-denied days");
    expect(await refusal(block({}, "s_away"))).toBe("permission-denied zoneId");
    await block({ days: null }, "s_admin");
    // A moderator cannot lift what an admin decided.
    expect(await refusal(unblock())).toBe("permission-denied suspendedBy");
    expect(await refusal(unblock("s_admin"))).toBe("none");
    expect(await refusal(unblock("s_admin"))).toBe("not-allowed-now accountStatus");
  });

  it("is refused while customers still find the person as a worker", async () => {
    expect(await refusal(block({ uid: "w_ramesh" }))).toBe("not-allowed-now isListed");
    change("workers/w_ramesh", { isListed: false });
    expect(await refusal(block({ uid: "w_ramesh" }))).toBe("none");
    expect(await refusal(block({ uid: "nobody" }))).toBe("not-found");
  });

  it("ends by itself", async () => {
    await block();
    later(6);
    expect(await liftEndedBlocks(store.asFirestore(), now)).toBe(0);
    later(2);
    expect(await liftEndedBlocks(store.asFirestore(), now)).toBe(1);
    expect(status()).toBe("active");
    await block({ days: null }, "s_admin");
    later(300);
    expect(await liftEndedBlocks(store.asFirestore(), now)).toBe(0);
  });
});

describe("complaints about jobs", () => {
  const decide = (outcome: string, by = "s_mod") =>
    send(resolveBookingDisputeOptions, { ...sample("resolve_dispute"), outcome }, by);
  const stats = () => get("workers/w_ramesh/private/stats");

  beforeEach(() => {
    store.docs.set(`enquiries/${ID}`, { ...job, bookingStatus: "disputed" });
    store.docs.set(`bookings/${ID}`, { ...newBooking(ID, job, START), status: "disputed", disputeReason: "price" });
    store.docs.set(`bookings/${ID}/contact/details`, {});
  });

  it("can end as completed", async () => {
    await decide("completed");
    expect(get(`bookings/${ID}`)).toMatchObject({ status: "completed", completionType: "staff" });
    expect(get(`enquiries/${ID}`)["bookingStatus"]).toBe("completed");
    expect(stats()).toMatchObject({ completed: 1, lateCancels: 0 });
    expect(messages("c_anita")).toEqual(["booking_decided"]);
    expect(messages("w_ramesh")).toEqual(["booking_decided"]);
    expect(await refusal(decide("cancelled"))).toBe("not-allowed-now status");
  });

  it.each([
    ["cancelled", undefined],
    ["worker_fault", 1],
  ])("can end as %s", async (outcome, lateCancels) => {
    await decide(outcome);
    expect(get(`bookings/${ID}`)).toMatchObject({ status: "cancelled", cancelledBy: "staff" });
    expect(stats()["lateCancels"]).toBe(lateCancels);
  });

  it("are decided by staff of the town, and only when there is one", async () => {
    expect(await refusal(decide("completed", "s_away"))).toBe("permission-denied zoneId");
    change(`bookings/${ID}`, { status: "confirmed" });
    expect(await refusal(decide("completed"))).toBe("not-allowed-now status");
  });
});

it("remembers a call about an enquiry, without words for the two people", async () => {
  store.docs.set(`enquiries/${ID}`, { ...job, status: "pending" });
  await send(noteFollowUpOptions, sample("note_follow_up"), "s_mod");
  expect(get(`enquiries/${ID}`)["followedUpAt"]).toEqual(START);
  expect(JSON.stringify(get(`enquiries/${ID}`))).not.toContain("evening");
  expect(store.in(`enquiries/${ID}/events`)[0]).toMatchObject({ type: "follow_up", actorId: "s_mod" });
});

describe("news", () => {
  const news = (changes: object = {}, by = "s_admin") =>
    send(sendBroadcastOptions(), { ...sample("send_broadcast"), ...changes }, by);
  const deliver = () => deliverBroadcast(store.asFirestore(), "2027-01-15", now);
  const addPeople = (count: number, changes: object) => {
    for (let i = 0; i < count; i += 1) {
      store.docs.set(`users/p${store.docs.size}`, {
        accountStatus: "active",
        marketingOptIn: true,
        activeMode: "customer",
        homeAreaId: "town",
        createdAt: new Date(START.getTime() + store.docs.size),
        ...changes,
      });
    }
  };
  const received = () => [...store.docs.keys()].filter((path) => path.endsWith("/news_2027-01-15")).length;

  it("reach only those who agreed, in the right mode and town", async () => {
    addPeople(450, {});
    addPeople(3, { marketingOptIn: false });
    addPeople(3, { activeMode: "worker" });
    addPeople(3, { homeAreaId: "village" });
    addPeople(3, { accountStatus: "suspended" });
    await news();
    expect(await deliver()).toBe(450);
    expect(received()).toBe(450);
    expect(get("broadcasts/2027-01-15")).toMatchObject({ status: "sent", sentCount: 450 });
    // A repeated start sends nothing again.
    expect(await deliver()).toBe(0);
  });

  it("reach everybody who agreed when nothing is chosen", async () => {
    addPeople(2, {});
    addPeople(1, { activeMode: "worker", homeAreaId: null });
    await news({ mode: "all", zoneIds: [] });
    expect(await deliver()).toBe(3);
    const saved = [...store.docs].find(([path]) => path.endsWith("/news_2027-01-15"))?.[1];
    expect(saved).toMatchObject({ category: "marketing", title: { en: "New workers near you" } });
  });

  it("are possible once a day, by day, for admins", async () => {
    expect(await refusal(news({}, "s_mod"))).toBe("permission-denied");
    expect(await refusal(news({}, "s_away"))).toBe("permission-denied zoneId");
    expect(await refusal(news({ zoneIds: [] }, "s_away"))).toBe("permission-denied zoneId");
    expect(await refusal(news({ body: { en: "Call 98000 00001", hi: "कॉल करें" } }))).toBe("invalid-input body.en");
    expect(await refusal(news({ title: { en: "Hello", hi: "Hello" } }))).toBe("invalid-input title.hi");
    now = new Date("2027-01-15T16:00:00.000Z");
    expect(await refusal(news())).toBe("not-allowed-now hour");
    now = START;
    await news();
    expect(await refusal(news())).toBe("not-allowed-now broadcastToday");
    later(1);
    expect(await refusal(news())).toBe("none");
  });

  it("can be tried on one phone that agreed", async () => {
    const { title, body } = sample("send_broadcast");
    const test = () => send(sendBroadcastOptions(), { action: "test", title, body, phone: "+919800000001" });
    expect(await refusal(test())).toBe("not-found phone");
    change("users/c_anita", { phone: "+919800000001" });
    expect(await refusal(test())).toBe("not-allowed-now marketingOptIn");
    change("users/c_anita", { marketingOptIn: true });
    await test();
    expect(messages("c_anita")).toEqual(["news"]);
    expect(store.in("broadcasts")).toEqual([]);
  });
});

describe("daily totals", () => {
  const stat = (date: string, zoneId: string) => get(`stats/daily_${date}_${zoneId}`);
  const at = (text: string) => new Date(`2027-01-${text}:00+05:30`);

  beforeEach(() => {
    const add = (path: string, data: object) => store.docs.set(path, { zoneId: "zone", ...data });
    add("enquiries/1", { createdAt: at("14T00:00"), status: "accepted" });
    add("enquiries/2", { createdAt: at("14T23:59"), status: "expired" });
    add("enquiries/3", { createdAt: at("14T12:00"), status: "pending", zoneId: "other_zone" });
    add("enquiries/4", { createdAt: at("15T00:00"), status: "declined" });
    add("bookings/1", { completedAt: at("14T10:00"), cancelledAt: null, disputedAt: at("13T10:00"), status: "completed" });
    add("bookings/2", { completedAt: null, cancelledAt: at("14T10:00"), disputedAt: null, status: "cancelled" });
    add("reports/1", { createdAt: at("14T10:00"), zoneId: null });
    store.docs.set("users/new", { createdAt: at("14T10:00"), homeAreaId: "village" });
  });

  it("count one day in India for each town", async () => {
    await countDay(store.asFirestore(), "2027-01-14", now);
    expect(stat("2027-01-14", "all")).toMatchObject({
      newCustomers: 1,
      enquiries: 3,
      accepted: 1,
      declined: 0,
      expired: 1,
      completed: 1,
      cancelled: 1,
      disputed: 0,
      reports: 1,
    });
    expect(stat("2027-01-14", "zone")).toMatchObject({ newCustomers: 0, enquiries: 2, reports: 0 });
    expect(stat("2027-01-14", "other_zone")).toMatchObject({ newCustomers: 1, enquiries: 1 });
  });

  it("keep the number of visible workers of that day", async () => {
    await countRecentDays(store.asFirestore(), now);
    expect(stat("2027-01-15", "zone")["listedWorkers"]).toBe(1);
    expect("listedWorkers" in stat("2027-01-14", "zone")).toBe(false);
    change("workers/w_ramesh", { isListed: false });
    change("enquiries/4", { status: "accepted" });
    later(1);
    await countRecentDays(store.asFirestore(), now);
    // The late answer counts, the number of workers stays.
    expect(stat("2027-01-15", "zone")).toMatchObject({ listedWorkers: 1, accepted: 1, declined: 0 });
  });

  it("are exported with a record in the audit log", async () => {
    await countDay(store.asFirestore(), "2027-01-14", now);
    await countDay(store.asFirestore(), "2027-01-13", now);
    const result = await send(exportReportOptions, sample("export_report"));
    const lines = String(result["csv"]).split("\r\n");
    expect(lines[0]).toBe(["date", ...STAT_FIELDS].join(","));
    expect(lines.slice(1).map((line) => line.split(",")[0])).toEqual(["2027-01-13", "2027-01-14"]);
    expect(actions()).toEqual(["report.export"]);
    expect(await refusal(send(exportReportOptions, sample("export_report"), "s_mod"))).toBe("permission-denied");
    expect(await refusal(send(exportReportOptions, sample("export_report"), "s_away"))).toBe(
      "permission-denied zoneId",
    );
    expect(await refusal(send(exportReportOptions, { from: "2027-01-02", to: "2027-01-01", zoneId: "all" }))).toBe(
      "invalid-input to",
    );
  });
});
