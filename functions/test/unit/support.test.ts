import { readFileSync } from "node:fs";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import reportRules from "../../../packages/contracts/report_rules.json" with { type: "json" };
import supportRules from "../../../packages/contracts/support_rules.json" with { type: "json" };
import type { AccountServices } from "../../src/accounts/account_services.js";
import {
  eraseDueAccounts,
  finishAccountDeletionOptions,
  requestAccountDeletionOptions,
} from "../../src/accounts/account_deletion.js";
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { respondToEnquiryOptions } from "../../src/jobs/answer_enquiry.js";
import { newBooking, newBookingContact } from "../../src/jobs/booking_record.js";
import { createEnquiryOptions } from "../../src/jobs/create_enquiry.js";
import { blockUserOptions } from "../../src/support/blocks.js";
import { createReportOptions } from "../../src/support/create_report.js";
import { REPORT_RULES } from "../../src/support/report_rules.js";
import { resolveReportOptions } from "../../src/support/resolve_report.js";
import { SUPPORT_RULES } from "../../src/support/support_rules.js";
import { answerSupportTicketOptions, saveSupportTicketOptions } from "../../src/support/support_tickets.js";
import { bootstrapUserOptions } from "../../src/users/profile.js";
import { getWorkerContactOptions } from "../../src/workers/get_worker_contact.js";
import { saveWorkerProfileOptions } from "../../src/workers/save_worker_profile.js";
import { newWorker, newWorkerStatus } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const DAY = 24 * 60 * 60 * 1000;
const START = new Date("2027-01-15T06:30:00.000Z");
const ID = "e_sample";
const PHONES: Record<string, string> = { c_anita: "+919800000001", w_ramesh: "+919800000002" };
let now: Date;
let store: FakeFirestore;
let nextId = 0;
let logins: string[];
let folders: string[];
let brokenStep = "";

const services: AccountServices = {
  deleteLogin: async (uid) => void logins.push(uid),
  deleteFolder: async (path) => {
    if (path === brokenStep) throw new Error("Storage is away");
    folders.push(path);
  },
};

function send<Schema extends z.ZodType>(options: SecureCallOptions<Schema>, payload: unknown, uid: string) {
  return runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: {
        uid,
        phone: PHONES[uid] ?? null,
        authTime: now.getTime() / 1000 - 60,
        hasSecondFactor: uid.startsWith("s_"),
      },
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

const job = {
  customerId: "c_anita",
  workerId: "w_ramesh",
  participants: ["c_anita", "w_ramesh"],
  customerFirstName: "Anita",
  workerName: "Ramesh Kumar",
  serviceId: "plumber",
  areaId: "town",
  zoneId: "zone",
  description: "The tap in the Gupta house leaks",
  photoPaths: ["enquiries/c_anita/one.jpg"],
  preferredDate: "2027-01-16",
  timeSlot: "morning",
  status: "accepted",
};
const address = { line1: "House 4", landmark: "Temple", areaId: "town", pincode: "274304", geo: null };

beforeEach(() => {
  now = START;
  store = new FakeFirestore();
  logins = [];
  folders = [];
  brokenStep = "";
  const user = { accountStatus: "active", createdAt: new Date(START.getTime() - 30 * DAY) };
  store.docs.set("users/c_anita", { ...user, displayName: "Anita Gupta", phone: PHONES["c_anita"] });
  store.docs.set("users/w_ramesh", { ...user, displayName: "Ramesh Kumar", phone: PHONES["w_ramesh"] });
  store.docs.set("users/c_other", { ...user, displayName: "Sunita Devi", phone: "+919800000003" });
  store.docs.set("users/c_anita/addresses/1", address);
  store.docs.set("workers/w_ramesh", {
    ...newWorker(START),
    displayName: "Ramesh Kumar",
    verificationStatus: "approved",
    isListed: true,
    homeAreaId: "town",
    serviceIds: ["plumber"],
    shownServiceIds: ["plumber"],
    searchKeys: ["plumber|town"],
  });
  store.docs.set("workers/w_ramesh/private/contact", { phone: PHONES["w_ramesh"], whatsappPhone: null });
  store.docs.set("workers/w_ramesh/private/status", newWorkerStatus(START));
  store.docs.set("service_areas/town", { zoneId: "zone" });
  store.docs.set(`enquiries/${ID}`, { ...job, bookingStatus: "confirmed" });
  store.docs.set(`bookings/${ID}`, newBooking(ID, job, START));
  store.docs.set(
    `bookings/${ID}/contact/details`,
    newBookingContact(job, get("users/c_anita"), get("users/w_ramesh"), address, START),
  );
  store.docs.set("reviews/review1", {
    customerId: "c_anita",
    workerId: "w_ramesh",
    customerFirstName: "Anita",
    workerName: "Ramesh Kumar",
    zoneId: "zone",
    status: "published",
    comment: "Came late",
    reply: null,
  });
  const staff = { displayName: "Staff", status: "active", zoneIds: [] };
  store.docs.set("admin_users/s_mod", { ...staff, role: "moderator" });
  store.docs.set("admin_users/s_away", { ...staff, role: "moderator", zoneIds: ["another"] });
  store.docs.set("admin_users/s_super", { ...staff, role: "super_admin" });
});

it("has the same rules as the apps", () => {
  expect(reportRules).toEqual(REPORT_RULES);
  expect(supportRules).toEqual(SUPPORT_RULES);
});

describe("reports", () => {
  const report = (changes: object = {}, uid = "c_anita") =>
    send(createReportOptions, { ...sample("create_report"), alsoBlock: false, ...changes }, uid);
  const close = (reportId: unknown, by = "s_mod") =>
    send(resolveReportOptions, { ...sample("close_report"), reportId }, by);
  const all = () => store.in("reports");

  it("work in both directions of a job", async () => {
    await report();
    await report({}, "w_ramesh");
    expect(all().map((item) => [item["reporterName"], item["reportedName"], item["reportedRole"]])).toEqual([
      ["Anita", "Ramesh Kumar", "worker"],
      ["Ramesh Kumar", "Anita", "customer"],
    ]);
    expect(all()[0]!["photoPaths"]).toEqual([`enquiries/c_anita/${sample("create_report").photoIds[0]}.jpg`]);
    expect(all()[0]!["zoneId"]).toBe("zone");
  });

  it("put danger first", async () => {
    await report({ reasonCode: "safety" });
    expect(all()[0]!["priority"]).toBe("high");
    await report({ targetType: "user", targetId: "w_ramesh", reasonCode: "fraud" });
    expect(all()[1]!["priority"]).toBe("normal");
  });

  it("keep the words of a reported review", async () => {
    await report({ targetType: "review", targetId: "review1", reasonCode: "fake_review" }, "w_ramesh");
    expect(all()[0]).toMatchObject({ quote: "Came late", reportedUserId: "c_anita" });
  });

  it("are refused for strangers, oneself and wrong reasons", async () => {
    expect(await refusal(report({}, "c_other"))).toBe("not-found");
    expect(await refusal(report({ targetType: "review", targetId: "review1", reasonCode: "abuse" }))).toBe(
      "not-allowed-now targetId",
    );
    expect(await refusal(report({ reasonCode: "fake_review" }))).toBe("invalid-input reasonCode");
    expect(await refusal(report({ reasonCode: "other", details: "Bad" }))).toBe("invalid-input details");
    change("reviews/review1", { status: "removed" });
    expect(await refusal(report({ targetType: "review", targetId: "review1", reasonCode: "abuse" }, "c_other"))).toBe(
      "not-found",
    );
    expect(all()).toEqual([]);
  });

  it("exist once while open, and count only when new", async () => {
    const first = await report();
    expect(await report()).toEqual({ reportId: first["reportId"], isExisting: true });
    await close(first["reportId"]);
    expect(await report()).toMatchObject({ isExisting: false });
    expect(all()).toHaveLength(2);
  });

  it("can block at the same time", async () => {
    await report({ alsoBlock: true });
    expect(get("users/c_anita/blocks/w_ramesh")).toMatchObject({ name: "Ramesh Kumar", source: "report" });
  });

  it("are closed by staff, and only the reporter hears about it", async () => {
    const { reportId } = await report();
    await send(resolveReportOptions, { action: "take", reportId }, "s_mod");
    expect(all()[0]).toMatchObject({ status: "in_review", assignedTo: { uid: "s_mod" }, isClosed: false });
    expect(await refusal(close(reportId, "s_away"))).toBe("permission-denied zoneId");
    await close(reportId);
    expect(all()[0]).toMatchObject({ status: "resolved", outcome: "warned", isClosed: true });
    expect(messages("c_anita")).toEqual(["report_closed"]);
    expect(messages("w_ramesh")).toEqual([]);
    expect(store.in("audit_logs").map(({ action }) => action)).toEqual(["report.take", "report.close"]);
    expect(await refusal(close(reportId))).toBe("not-allowed-now status");
  });
});

describe("blocks", () => {
  const block = (uid: string, userId: string, isBlocked = true) =>
    send(blockUserOptions, { ...sample("block_user"), userId, isBlocked }, uid);
  const contact = () => send(getWorkerContactOptions, { workerId: "w_ramesh", channel: "call" }, "c_anita");
  const enquire = () =>
    send(
      createEnquiryOptions,
      { ...sample("create_enquiry"), workerId: "w_ramesh", serviceId: "plumber", addressId: "1", preferredDate: "2027-01-17" },
      "c_anita",
    );

  it("stop new contact in both directions, without telling the blocked person", async () => {
    await block("c_anita", "w_ramesh");
    expect(await refusal(contact())).toBe("not-allowed-now blocked");
    expect(await refusal(enquire())).toBe("not-allowed-now blocked");
    await block("c_anita", "w_ramesh", false);
    expect(await refusal(contact())).toBe("none");

    await block("w_ramesh", "c_anita");
    // The same answer as for a worker who is not listed any more.
    expect(await refusal(contact())).toBe("not-found");
    expect(await refusal(enquire())).toBe("not-found");
    await block("w_ramesh", "c_anita", false);
    expect(await refusal(enquire())).toBe("none");
  });

  it("stop accepting an enquiry that was sent before", async () => {
    change(`enquiries/${ID}`, { status: "pending", expiresAt: new Date(START.getTime() + DAY) });
    store.docs.delete(`bookings/${ID}`);
    await block("c_anita", "w_ramesh");
    const answer = send(respondToEnquiryOptions, { action: "accept", enquiryId: ID }, "w_ramesh");
    expect(await refusal(answer)).toBe("not-allowed-now status");
  });

  it("are refused for oneself and unknown people", async () => {
    expect(await refusal(block("c_anita", "c_anita"))).toBe("not-allowed-now userId");
    expect(await refusal(block("c_anita", "nobody"))).toBe("not-found");
  });
});

describe("support", () => {
  const ask = (uid = "w_ramesh") => send(saveSupportTicketOptions, sample("create_support_ticket"), uid);
  const reply = (ticketId: unknown, uid = "w_ramesh") =>
    send(saveSupportTicketOptions, { ...sample("reply_support_ticket"), ticketId }, uid);
  const answer = (action: string, ticketId: unknown) =>
    send(answerSupportTicketOptions, { ...sample("answer_support_ticket"), action, ticketId }, "s_mod");
  const ticket = (id: unknown) => get(`support_tickets/${String(id)}`);
  const words = (id: unknown) =>
    store.in(`support_tickets/${String(id)}/messages`).map((item) => [item["senderRole"], item["isInternal"]]);

  it("numbers questions and limits the open ones", async () => {
    const numbers = [];
    for (let i = 0; i < 3; i += 1) numbers.push((await ask())["number"]);
    expect(numbers).toEqual(["KM-1001", "KM-1002", "KM-1003"]);
    expect(await refusal(ask())).toBe("not-allowed-now openTickets");
    expect(await refusal(ask("c_anita"))).toBe("none");
  });

  it("goes back and forth", async () => {
    const { ticketId } = await ask();
    expect(ticket(ticketId)["dueAt"]).toEqual(new Date(START.getTime() + 2 * DAY));
    await answer("note", ticketId);
    expect(messages("w_ramesh")).toEqual([]);
    expect(ticket(ticketId)["status"]).toBe("open");
    await answer("reply", ticketId);
    expect(messages("w_ramesh")).toEqual(["support_answered"]);
    expect(ticket(ticketId)["status"]).toBe("waiting_user");
    later(1);
    await reply(ticketId);
    expect(ticket(ticketId)).toMatchObject({ status: "open", dueAt: new Date(START.getTime() + 3 * DAY) });
    await answer("close", ticketId);
    expect(await refusal(reply(ticketId))).toBe("not-allowed-now status");
    expect(words(ticketId)).toEqual([
      ["user", false],
      ["staff", true],
      ["staff", false],
      ["user", false],
      ["staff", false],
    ]);
  });

  it("is private", async () => {
    const { ticketId } = await ask();
    expect(await refusal(reply(ticketId, "c_anita"))).toBe("not-found");
    // The words stay out of the audit log, which outlives the account.
    await answer("reply", ticketId);
    expect(JSON.stringify(store.in("audit_logs"))).not.toContain("open the app");
  });
});

describe("account deletion", () => {
  const ask = (uid: string, action = "request") =>
    send(
      requestAccountDeletionOptions,
      action === "cancel" ? { action } : sample("request_account_deletion"),
      uid,
    );
  const run = () => eraseDueAccounts(store.asFirestore(), services, now);
  const request = (uid: string) => get(`deletion_requests/${uid}`);
  const finishJobs = () => {
    change(`bookings/${ID}`, { status: "completed" });
    change(`enquiries/${ID}`, { bookingStatus: "completed" });
  };

  /** Everything that a person can leave behind. */
  function fill() {
    const { c_anita: anita, w_ramesh: ramesh } = PHONES;
    store.docs.set("users/c_anita/favourites/w_ramesh", { workerName: "Ramesh Kumar" });
    store.docs.set("users/c_other/favourites/w_ramesh", { workerName: "Ramesh Kumar" });
    // Somebody else with the same name stays saved.
    store.docs.set("users/c_other/favourites/w_twin", { workerName: "Ramesh Kumar" });
    store.docs.set("users/c_other/blocks/w_ramesh", { otherUid: "w_ramesh", name: "Ramesh Kumar" });
    store.docs.set("users/w_ramesh/blocks/c_anita", { otherUid: "c_anita", name: "Anita" });
    for (const uid of ["c_anita", "w_ramesh"]) {
      store.docs.set(`users/${uid}/devices/d1`, { token: "secret" });
      store.docs.set(`users/${uid}/consents/terms_1`, { version: 1 });
      store.docs.set(`support_tickets/t_${uid}`, { userId: uid, phone: PHONES[uid] });
      store.docs.set(`support_tickets/t_${uid}/messages/001`, { userId: uid, text: `I am ${uid === "c_anita" ? "Gupta" : "Kumar"}` });
    }
    store.docs.set(`enquiries/${ID}/customer_only/address`, address);
    store.docs.set(`bookings/${ID}/events/x`, { actorId: "c_anita", note: "Gupta complains" });
    store.docs.set("worker_contacts/one", { customerId: "c_anita", workerId: "w_ramesh" });
    store.docs.set("workers/w_ramesh/portfolio/p1", { path: "x" });
    store.docs.set("workers/w_ramesh/private/verification", { notes: "Kumar was checked" });
    store.docs.set("worker_reviews/w_ramesh", { displayName: "Ramesh Kumar" });
    store.docs.set(`assisted_drafts/${ramesh}`, { displayName: "Ramesh Kumar" });
    store.docs.set("reports/one", {
      reporterId: "c_anita",
      reporterName: "Anita",
      reporterPhone: anita,
      reportedUserId: "w_ramesh",
      reportedName: "Ramesh Kumar",
      reportedPhone: ramesh,
      photoPaths: ["enquiries/c_anita/two.jpg"],
      isClosed: true,
    });
  }
  /** What is left with one of these words in it. */
  const left = (words: RegExp) =>
    [...store.docs]
      .filter(([path, data]) => !/^(request_keys|rate_limits)\//.test(path) && words.test(path + JSON.stringify(data)))
      .map(([path]) => path);

  it("waits seven days and can be cancelled", async () => {
    finishJobs();
    await ask("w_ramesh");
    expect(messages("w_ramesh")).toEqual(["deletion_requested"]);
    expect(get("workers/w_ramesh")).toMatchObject({ accountStatus: "paused", isListed: false });
    later(6);
    expect(await run()).toMatchObject({ completed: 0 });
    await ask("w_ramesh", "cancel");
    expect(get("workers/w_ramesh")).toMatchObject({ accountStatus: "active", isListed: true });
    later(2);
    expect(await run()).toMatchObject({ completed: 0 });
    expect(logins).toEqual([]);
  });

  it("does not show a worker again who was hidden before", async () => {
    change("workers/w_ramesh", { accountStatus: "paused", isListed: false });
    await ask("w_ramesh");
    await ask("w_ramesh", "cancel");
    expect(get("workers/w_ramesh")).toMatchObject({ accountStatus: "paused", isListed: false });
  });

  it("clears every place for a customer", async () => {
    fill();
    finishJobs();
    await ask("c_anita");
    later(8);
    expect(await run()).toMatchObject({ completed: 1, failed: 0 });
    expect(left(/Anita|Gupta|House 4|Temple|9800000001|one\.jpg|two\.jpg/)).toEqual([]);
    expect(left(/^users\/c_anita/)).toEqual([]);
    expect(logins).toEqual(["c_anita"]);
    expect(folders).toContain("enquiries/c_anita/");
    // The review stays, without a name.
    expect(get("reviews/review1")).toMatchObject({ comment: "Came late", customerFirstName: "" });
    expect(get(`enquiries/${ID}`)).toMatchObject({ workerName: "Ramesh Kumar", serviceId: "plumber" });
    expect(Object.keys(request("c_anita")).sort()).toEqual(
      ["completedAt", "requestedAt", "requestedVia", "schemaVersion", "status"],
    );
  });

  it("clears every place for a worker", async () => {
    fill();
    finishJobs();
    await ask("w_ramesh");
    later(8);
    expect(await run()).toMatchObject({ completed: 1, failed: 0 });
    expect(left(/Ramesh|Kumar|9800000002/)).toEqual(["users/c_other/favourites/w_twin"]);
    expect(left(/^(users|workers)\/w_ramesh/)).toEqual([]);
    expect(folders).toEqual(["workers/w_ramesh/", "held/w_ramesh/", "enquiries/w_ramesh/"]);
  });

  it("waits for open jobs, but not for ever", async () => {
    await ask("w_ramesh");
    later(8);
    expect(await run()).toMatchObject({ waiting: 1 });
    expect(await run()).toMatchObject({ waiting: 1 });
    expect(request("w_ramesh")).toMatchObject({ status: "pending", blockedReason: "open_jobs" });
    expect(messages("w_ramesh")).toEqual(["deletion_requested", "deletion_waiting"]);
    later(30);
    expect(await run()).toMatchObject({ completed: 1 });
    expect(get(`bookings/${ID}`)["status"]).toBe("cancelled");
    expect(messages("c_anita")).toEqual(["booking_cancelled"]);
  });

  it("waits for an open report about the person", async () => {
    finishJobs();
    store.docs.set("reports/one", { reportedUserId: "w_ramesh", isClosed: false });
    await ask("w_ramesh");
    later(8);
    await run();
    expect(request("w_ramesh")["blockedReason"]).toBe("open_report");
    // Nobody is told about a report.
    expect(messages("w_ramesh")).toEqual(["deletion_requested"]);
    change("reports/one", { isClosed: true });
    expect(await run()).toMatchObject({ completed: 1 });
  });

  it("answers enquiries that are still open", async () => {
    change(`enquiries/${ID}`, { status: "pending" });
    store.docs.delete(`bookings/${ID}`);
    await ask("w_ramesh");
    later(8);
    await run();
    expect(get(`enquiries/${ID}`)["status"]).toBe("declined");
    expect(messages("c_anita")).toEqual(["enquiry_declined"]);
  });

  it("goes on after an interruption", async () => {
    finishJobs();
    await ask("c_anita");
    later(8);
    brokenStep = "enquiries/c_anita/";
    expect(await run()).toMatchObject({ failed: 1 });
    expect(request("c_anita")["status"]).toBe("processing");
    // Nobody can come back in the meantime.
    expect(await refusal(ask("c_anita", "cancel"))).toBe("account-blocked");
    brokenStep = "";
    expect(await run()).toMatchObject({ completed: 1 });
    expect(left(/^users\/c_anita/)).toEqual([]);
    const again = send(bootstrapUserOptions, sample("bootstrap_user"), "c_anita");
    expect(await refusal(again)).toBe("account-blocked");
  });

  it("does not lift a ban", async () => {
    finishJobs();
    change("workers/w_ramesh", { accountStatus: "banned", isListed: false });
    await ask("w_ramesh");
    later(8);
    await run();
    expect(left(/9800000002/)).toEqual([]);
    // The same number, a new login.
    PHONES["w_new"] = PHONES["w_ramesh"]!;
    store.docs.set("users/w_new", { accountStatus: "active" });
    const register = () => send(saveWorkerProfileOptions, sample("save_worker_basics"), "w_new");
    expect(await refusal(register())).toBe("account-blocked");
    later(3 * 365 + 1);
    expect(await refusal(register())).toBe("none");
  });

  it("can be done at once by a Super Admin, only when the person asked", async () => {
    finishJobs();
    const finish = (by: string) =>
      send(finishAccountDeletionOptions(services), { uid: "c_anita", note: "Asked on the phone" }, by);
    expect(await refusal(finish("s_super"))).toBe("not-found");
    await ask("c_anita");
    expect(await refusal(finish("s_mod"))).toBe("permission-denied");
    await finish("s_super");
    expect(request("c_anita")["status"]).toBe("completed");
    expect(await refusal(finish("s_super"))).toBe("not-allowed-now status");
  });
});
