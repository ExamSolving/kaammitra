import { readFileSync } from "node:fs";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import rules from "../../../packages/contracts/booking_rules.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type UserCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { closeForgotten, completeUnanswered, remindWorkers } from "../../src/jobs/booking_jobs.js";
import { newBooking, newBookingContact } from "../../src/jobs/booking_record.js";
import { BOOKING_RULES, type BookingStatus } from "../../src/jobs/booking_rules.js";
import { cancelBookingOptions, updateBookingStatusOptions } from "../../src/jobs/change_booking.js";
import { rankScore } from "../../src/workers/worker_listing.js";
import { newWorker } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

/** A time in India. The work is on 16 January in the morning, 8 to 12. */
const at = (text: string) => new Date(`2027-01-${text}:00+05:30`);
const ID = "e_sample";
const enquiry = {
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
const address = { line1: "House 4", landmark: "", areaId: "town", pincode: "274304", geo: null };
let now: Date;
let store: FakeFirestore;
let nextId = 0;

const send = <Schema extends z.ZodType>(options: UserCallOptions<Schema>, payload: unknown, uid: string) =>
  runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: { uid, phone: null, authTime: 0, hasSecondFactor: false },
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
const refusal = (promise: Promise<unknown>) =>
  promise.then(
    () => "none",
    (error: unknown) =>
      error instanceof AppError ? [error.code, ...(error.details.fields ?? [])].join(" ") : String(error),
  );
const sample = (name: string) =>
  JSON.parse(readFileSync(`../packages/contracts/samples/${name}_request.json`, "utf8")).payload;

const PEOPLE = { customer: "c_anita", worker: "w_ramesh", stranger: "c_other" } as const;
type Person = keyof typeof PEOPLE;
const ACTIONS: Record<string, () => object> = {
  start: () => ({ action: "start", bookingId: ID }),
  done: () => sample("finish_booking"),
  confirm: () => ({ action: "confirm", bookingId: ID }),
  dispute: () => sample("dispute_booking"),
  propose: () => sample("propose_time"),
  accept_time: () => ({ action: "accept_time", bookingId: ID }),
  refuse_time: () => ({ action: "refuse_time", bookingId: ID }),
};
const act = (person: Person, action: string, changes: object = {}) =>
  action === "cancel"
    ? send(cancelBookingOptions, { ...sample("cancel_booking"), ...changes }, PEOPLE[person])
    : send(updateBookingStatusOptions, { ...ACTIONS[action]!(), ...changes }, PEOPLE[person]);

const get = (path: string) => store.docs.get(path) ?? {};
const booking = () => get(`bookings/${ID}`);
const messages = (uid: string) => store.in(`users/${uid}/notifications`).map(({ type }) => type);
const setBooking = (changes: object) => store.docs.set(`bookings/${ID}`, { ...booking(), ...changes });
const contactUntil = () => get(`bookings/${ID}/contact/details`)["visibleUntil"];
const db = () => store.asFirestore();

beforeEach(() => {
  now = at("15T12:00");
  store = new FakeFirestore();
  for (const uid of Object.values(PEOPLE)) {
    store.docs.set(`users/${uid}`, { accountStatus: "active", counters: { openEnquiries: 1, lateCancels: 0 } });
  }
  store.docs.set("workers/w_ramesh", { ...newWorker(now), isListed: true });
  store.docs.set(`enquiries/${ID}`, { ...enquiry, bookingStatus: "confirmed" });
  store.docs.set(`bookings/${ID}`, newBooking(ID, enquiry, now));
  store.docs.set(`bookings/${ID}/contact/details`, newBookingContact(enquiry, {}, {}, address, now));
});

describe("who may do what", () => {
  /** The whole table: state, person, action. Everything else is refused. */
  const allowed = new Set([
    "confirmed worker start",
    "confirmed customer propose",
    "confirmed worker propose",
    "confirmed customer cancel",
    "confirmed worker cancel",
    "in_progress worker done",
    "in_progress customer dispute",
    "awaiting_confirmation customer confirm",
    "awaiting_confirmation customer dispute",
    "disputed customer confirm",
    // A second tap changes nothing and is no error.
    "in_progress worker start",
    "awaiting_confirmation worker done",
    "completed customer confirm",
    "disputed customer dispute",
    "cancelled customer cancel",
    "cancelled worker cancel",
  ]);
  const states: BookingStatus[] = [
    "confirmed",
    "in_progress",
    "awaiting_confirmation",
    "completed",
    "cancelled",
    "disputed",
  ];
  const cases = states.flatMap((status) =>
    (["customer", "worker", "stranger"] as const).flatMap((person) =>
      [...Object.keys(ACTIONS), "cancel"].map((action) => ({ status, person, action })),
    ),
  );

  it.each(cases)("$status: $person, $action", async ({ status, person, action }) => {
    setBooking({ status });
    const before = JSON.stringify(booking());
    const result = await refusal(act(person, action));
    if (allowed.has(`${status} ${person} ${action}`)) {
      expect(result).toBe("none");
    } else {
      expect(result).not.toBe("none");
      expect(JSON.stringify(booking())).toBe(before);
      expect(store.in("users/c_anita/notifications")).toEqual([]);
      expect(store.in("users/w_ramesh/notifications")).toEqual([]);
    }
    if (person === "stranger") expect(result).toBe("not-found");
  });

  it("uses the shared rules", () => expect(rules).toEqual(BOOKING_RULES));
});

describe("the usual way", () => {
  it("goes from start to a confirmed end, and counts once", async () => {
    now = at("16T09:00");
    await act("worker", "start");
    expect(get(`enquiries/${ID}`)).toMatchObject({ bookingStatus: "in_progress" });
    now = at("16T11:00");
    await act("worker", "done");
    expect(booking()).toMatchObject({
      status: "awaiting_confirmation",
      finalAmountPaise: 45000,
      autoCompleteAt: at("19T11:00"),
    });
    now = at("16T13:00");
    await act("customer", "confirm");
    await act("customer", "confirm");
    expect(booking()).toMatchObject({ status: "completed", completionType: "customer", completedAt: now });
    expect(get("workers/w_ramesh")).toMatchObject({ completedJobs: 1, completionRate: null });
    // Seven days after the end.
    expect(contactUntil()).toEqual(at("23T13:00"));
    expect(messages("c_anita")).toEqual(["booking_started", "booking_done"]);
    expect(messages("w_ramesh")).toEqual(["booking_completed"]);
    expect(store.in(`bookings/${ID}/events`)).toHaveLength(3);
  });

  it("accepts work without an amount, but no strange one", async () => {
    setBooking({ status: "in_progress" });
    expect(await refusal(act("worker", "done", { finalAmountPaise: 50 }))).toMatch(/^invalid-input/);
    expect(await refusal(act("worker", "done", { finalAmountPaise: null }))).toBe("none");
  });

  it("completes by itself after 72 hours, not earlier", async () => {
    setBooking({ status: "in_progress" });
    now = at("16T11:00");
    await act("worker", "done");
    expect(await completeUnanswered(db(), at("19T10:59"))).toBe(0);
    expect(await completeUnanswered(db(), at("19T11:00"))).toBe(1);
    expect(await completeUnanswered(db(), at("19T12:00"))).toBe(0);
    expect(booking()).toMatchObject({ status: "completed", completionType: "automatic" });
    expect(get("workers/w_ramesh")["completedJobs"]).toBe(1);
    expect(messages("c_anita")).toContain("booking_completed");
  });

  it("stops the clock for a complaint, which the customer can settle", async () => {
    setBooking({ status: "in_progress" });
    await act("worker", "done");
    await act("customer", "dispute");
    expect(booking()).toMatchObject({ status: "disputed", disputeReason: "not_finished", autoCompleteAt: null });
    // The words are for staff only.
    expect(JSON.stringify(booking())).not.toContain("leaks");
    expect(JSON.stringify(store.in(`bookings/${ID}/events`))).toContain("leaks");
    expect(await completeUnanswered(db(), at("30T11:00"))).toBe(0);
    await act("customer", "confirm");
    expect(booking()).toMatchObject({ status: "completed" });
  });
});

describe("another time", () => {
  it("needs the yes of the other person", async () => {
    await act("customer", "propose");
    expect(booking()).toMatchObject({
      scheduledDate: "2027-01-16",
      rescheduleProposal: { date: "2027-01-17", slot: "morning", proposedBy: "customer" },
    });
    expect(await refusal(act("customer", "accept_time"))).toBe("permission-denied");
    await act("worker", "accept_time");
    expect(booking()).toMatchObject({ scheduledDate: "2027-01-17", rescheduleProposal: null });
    expect(get(`enquiries/${ID}`)).toMatchObject({ preferredDate: "2027-01-17" });
    expect(contactUntil()).toEqual(at("24T12:00"));
    expect(messages("c_anita")).toEqual(["booking_time_accepted"]);
  });

  it("can be refused, taken back or answered with a third one", async () => {
    await act("customer", "propose");
    await act("worker", "refuse_time");
    expect(messages("c_anita")).toEqual(["booking_time_refused"]);
    expect(await refusal(act("worker", "refuse_time"))).toBe("not-allowed-now rescheduleProposal");

    await act("worker", "propose");
    await act("worker", "refuse_time");
    expect(messages("c_anita")).toHaveLength(2);

    await act("customer", "propose");
    await act("worker", "propose", { date: "2027-01-18" });
    await act("customer", "accept_time");
    expect(booking()["scheduledDate"]).toBe("2027-01-18");
  });

  it("must be possible, different, and not endless", async () => {
    expect(await refusal(act("customer", "propose", { date: "2027-01-14" }))).toBe("invalid-input preferredDate");
    expect(await refusal(act("customer", "propose", { date: "2027-01-16" }))).toBe("invalid-input sameTime");
    for (let i = 0; i < 6; i++) await act("customer", "propose");
    expect(await refusal(act("customer", "propose"))).toBe("not-allowed-now rescheduleCount");
    now = at("17T11:30");
    expect(await refusal(act("worker", "accept_time"))).toBe("not-allowed-now preferredDate");
  });
});

describe("cancelling", () => {
  const stats = () => get("workers/w_ramesh/private/stats");

  it("is late from two hours before the time", async () => {
    now = at("16T06:00");
    await act("customer", "cancel");
    expect(booking()).toMatchObject({ status: "cancelled", cancelledBy: "customer", isLateCancel: false });
    expect(get("users/c_anita")).toMatchObject({ counters: { openEnquiries: 1, lateCancels: 0 } });

    setBooking({ status: "confirmed" });
    now = at("16T06:01");
    await act("customer", "cancel");
    expect(get("users/c_anita")).toMatchObject({ counters: { openEnquiries: 1, lateCancels: 1 } });
    expect(stats()).toEqual({});
  });

  it("lowers the ranking of a worker who often does it late", async () => {
    store.docs.set("workers/w_ramesh/private/stats", { answered: 9, missed: 1, completed: 3, lateCancels: 1 });
    now = at("16T07:00");
    await act("worker", "cancel");
    expect(stats()).toMatchObject({ answered: 9, completed: 3, lateCancels: 2 });
    const worker = get("workers/w_ramesh");
    expect(worker["completionRate"]).toBe(0.6);
    expect(rankScore(worker, now)).toBeLessThan(rankScore({ ...worker, completionRate: 1 }, now));
  });

  it("allows 'nobody came' only after the time, and only about the other person", async () => {
    const noShow = { reasonCode: "no_show_worker" };
    now = at("16T11:59");
    expect(await refusal(act("customer", "cancel", noShow))).toBe("not-allowed-now scheduledDate");
    now = at("16T12:00");
    expect(await refusal(act("worker", "cancel", noShow))).toBe("invalid-input reasonCode");
    await act("customer", "cancel", noShow);
    expect(booking()).toMatchObject({ cancelReason: "no_show_worker", isLateCancel: false });
    expect(messages("w_ramesh")).toEqual(["booking_no_show"]);
    // One side of the story does not change the ranking.
    expect(stats()).toMatchObject({ noShowClaims: 1, lateCancels: 0 });
    expect(get("workers/w_ramesh")["completionRate"]).toBeNull();
  });
});

describe("forgotten work", () => {
  it("reminds the worker on the next morning", async () => {
    expect(await remindWorkers(db(), at("16T09:30"))).toBe(0);
    expect(await remindWorkers(db(), at("17T09:30"))).toBe(1);
    await remindWorkers(db(), at("17T09:30"));
    expect(messages("w_ramesh")).toEqual(["booking_reminder"]);
  });

  it("is closed after a week and counts for nobody", async () => {
    expect(await closeForgotten(db(), at("22T09:30"))).toBe(0);
    expect(await closeForgotten(db(), at("23T09:30"))).toBe(1);
    expect(booking()).toMatchObject({ status: "cancelled", cancelledBy: "system", cancelReason: "no_report" });
    expect(get(`enquiries/${ID}`)).toMatchObject({ bookingStatus: "cancelled" });
    expect(get("workers/w_ramesh/private/stats")).toEqual({});
  });

  it("asks the customer when it was started", async () => {
    setBooking({ status: "in_progress" });
    await closeForgotten(db(), at("23T09:30"));
    expect(booking()).toMatchObject({ status: "awaiting_confirmation" });
    expect(messages("c_anita")).toEqual(["booking_done"]);
    expect(await completeUnanswered(db(), at("26T09:30"))).toBe(1);
  });
});
