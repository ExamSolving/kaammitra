import { readFileSync } from "node:fs";
import sharp from "sharp";
import { beforeEach, describe, expect, it, vi } from "vitest";
import type { z } from "zod";
import rules from "../../../packages/contracts/enquiry_rules.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type UserCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { cancelEnquiryOptions, respondToEnquiryOptions } from "../../src/jobs/answer_enquiry.js";
import { createEnquiryOptions } from "../../src/jobs/create_enquiry.js";
import { expireOldEnquiries } from "../../src/jobs/enquiry_jobs.js";
import { saveEnquiryPhotoOptions } from "../../src/jobs/enquiry_photos.js";
import { ENQUIRY_RULES } from "../../src/jobs/enquiry_rules.js";
import { addWorkingHours, answerDeadline, indiaDate, isPossibleTime } from "../../src/jobs/job_time.js";
import type { PhotoFiles } from "../../src/workers/photo_files.js";
import { newWorker } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

/** A time in India. */
const at = (text: string) => new Date(`${text}:00+05:30`);
const START = at("2027-01-15T12:00");
const TOWN = "up_kushinagar_padrauna_padrauna_town";
let now = START;
let store: FakeFirestore;
let nextId = 0;

const send = <Schema extends z.ZodType>(
  options: UserCallOptions<Schema>,
  payload: unknown,
  uid: string,
  requestId = `request-id-number-${nextId++}`,
) =>
  runSecureCall(
    options,
    {
      data: { requestId, payload },
      caller: { uid, phone: "+919800000001", authTime: 0, hasSecondFactor: false },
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

const create = (changes: object = {}, requestId?: string) =>
  send(createEnquiryOptions, { ...sample("create_enquiry"), ...changes }, "c_anita", requestId);
const newEnquiry = async (changes: object = {}) => String((await create(changes))["enquiryId"]);
const accept = (enquiryId: string, uid = "w_ramesh") =>
  send(respondToEnquiryOptions, { action: "accept", enquiryId }, uid);
const decline = (enquiryId: string, uid = "w_ramesh") =>
  send(respondToEnquiryOptions, { ...sample("decline_enquiry"), enquiryId }, uid);
const cancel = (enquiryId: string, uid = "c_anita") =>
  send(cancelEnquiryOptions, { ...sample("cancel_enquiry"), enquiryId }, uid);
const get = (path: string) => store.docs.get(path);
const open = () => (get("users/c_anita")?.["counters"] as Record<string, number>)["openEnquiries"];
const messages = (uid: string) => store.in(`users/${uid}/notifications`).map(({ type }) => type);
const count = (prefix: RegExp) => [...store.docs.keys()].filter((path) => prefix.test(path)).length;

function addWorker(uid: string, changes: object = {}) {
  store.docs.set(`users/${uid}`, { accountStatus: "active", displayName: "Ramesh Kumar" });
  store.docs.set(`workers/${uid}`, {
    ...newWorker(START),
    displayName: "Ramesh Kumar",
    serviceIds: ["plumber", "electrician"],
    shownServiceIds: ["plumber", "electrician"],
    searchKeys: [`any|${TOWN}`, `plumber|${TOWN}`, `electrician|${TOWN}`],
    isListed: true,
    ...changes,
  });
  store.docs.set(`workers/${uid}/private/contact`, { phone: "+919800000002" });
}

beforeEach(() => {
  now = START;
  store = new FakeFirestore();
  store.docs.set("users/c_anita", {
    accountStatus: "active",
    displayName: "Anita Gupta",
    phone: "+919800000001",
    createdAt: at("2026-12-01T10:00"),
    counters: { openEnquiries: 0, lateCancels: 2 },
  });
  store.docs.set("users/c_anita/addresses/1", {
    label: "home",
    line1: "House 4, Subhash Chowk",
    landmark: "Near the temple",
    areaId: TOWN,
    pincode: "274304",
    geo: null,
  });
  store.docs.set(`service_areas/${TOWN}`, { zoneId: "up_kushinagar_padrauna" });
  addWorker("w_ramesh");
});

describe("times", () => {
  it("counts only from 7 am to 9 pm in India", () => {
    const after = (text: string, hours = 12) => addWorkingHours(at(text), hours);
    expect(after("2027-01-15T08:00")).toEqual(at("2027-01-15T20:00"));
    // 3 hours today, 9 tomorrow.
    expect(after("2027-01-15T18:00")).toEqual(at("2027-01-16T16:00"));
    expect(after("2027-01-15T23:00")).toEqual(at("2027-01-16T19:00"));
    expect(after("2027-01-15T02:00")).toEqual(at("2027-01-15T19:00"));
    expect(after("2027-01-15T07:00", 14)).toEqual(at("2027-01-15T21:00"));
    expect(indiaDate(at("2027-01-15T00:30"))).toBe("2027-01-15");
  });

  it("never waits longer than the wanted time", () => {
    expect(answerDeadline(START, "2027-01-15", "evening")).toEqual(at("2027-01-15T20:00"));
    expect(answerDeadline(START, "2027-01-20", "evening")).toEqual(at("2027-01-16T10:00"));
  });

  it("offers today until one hour before the end, and two weeks", () => {
    expect(isPossibleTime(START, "2027-01-15", "morning")).toBe(false);
    expect(isPossibleTime(START, "2027-01-15", "afternoon")).toBe(true);
    expect(isPossibleTime(at("2027-01-15T15:01"), "2027-01-15", "afternoon")).toBe(false);
    expect(isPossibleTime(START, "2027-01-29", "morning")).toBe(true);
    expect(isPossibleTime(START, "2027-01-30", "morning")).toBe(false);
  });

  it("uses the shared rules", () => expect(rules).toEqual(ENQUIRY_RULES));
});

describe("sending an enquiry", () => {
  it("saves it, tells the worker, and keeps the address apart", async () => {
    const id = await newEnquiry();
    expect(get(`enquiries/${id}`)).toMatchObject({
      participants: ["c_anita", "w_ramesh"],
      customerFirstName: "Anita",
      zoneId: "up_kushinagar_padrauna",
      photoPaths: ["enquiries/c_anita/photo-id-number-0001.jpg"],
      status: "pending",
      expiresAt: at("2027-01-15T20:00"),
    });
    expect(JSON.stringify(get(`enquiries/${id}`))).not.toMatch(/House 4|9800000001/);
    expect(get(`enquiries/${id}/customer_only/address`)).toMatchObject({ line1: "House 4, Subhash Chowk" });
    expect(messages("w_ramesh")).toEqual(["enquiry_received"]);
    expect(get("users/c_anita")?.["counters"]).toEqual({ openEnquiries: 1, lateCancels: 2 });
  });

  it("happens once for a double tap and for a lost answer", async () => {
    const first = await create({}, "the-same-request-1");
    expect(await create({}, "the-same-request-1")).toEqual(first);
    expect(await create()).toEqual({ enquiryId: first["enquiryId"], isExisting: true });
    expect(count(/^enquiries\/[^/]+$/)).toBe(1);
    expect(open()).toBe(1);
    // Other work for the same worker is a new enquiry.
    expect(await create({ serviceId: "electrician" })).toMatchObject({ isExisting: false });
  });

  it("is limited to 5 open ones", async () => {
    for (let i = 0; i < 5; i++) {
      addWorker(`w_${i}00`);
      await create({ workerId: `w_${i}00` });
    }
    expect(await refusal(create())).toBe("not-allowed-now openEnquiries");
    await cancel(await newEnquiryId());
    expect(await refusal(create())).toBe("none");
  });
  const newEnquiryId = async () =>
    [...store.docs.keys()].find((path) => /^enquiries\/[^/]+$/.test(path))!.split("/")[1]!;

  it("is limited to 5 a day for a new account and 10 for others", async () => {
    const send = async (times: number) => {
      for (let i = 0; i < times; i++) await cancel(await newEnquiry());
    };
    await send(10);
    expect(await refusal(create())).toBe("too-many-requests");
    store.docs.set("users/c_anita", { ...get("users/c_anita"), createdAt: START });
    now = at("2027-01-16T08:00");
    store.docs.set("users/c_anita", { ...get("users/c_anita"), createdAt: now });
    const tomorrow = { preferredDate: "2027-01-16" };
    for (let i = 0; i < 5; i++) await cancel(await newEnquiry(tomorrow));
    expect(await refusal(create(tomorrow))).toBe("too-many-requests");
  });

  it("refuses what cannot work", async () => {
    expect(await refusal(create({ description: "Call 98000 00001 please" }))).toBe("invalid-input description");
    expect(await refusal(create({ description: "Tap" }))).toBe("invalid-input description");
    expect(await refusal(create({ timeSlot: "morning" }))).toBe("invalid-input preferredDate");
    expect(await refusal(create({ addressId: "2" }))).toBe("invalid-input addressId");
    expect(await refusal(create({ serviceId: "painter" }))).toBe("not-found");
    expect(await refusal(create({ workerId: "c_anita" }))).toBe("not-allowed-now workerId");
    addWorker("w_ramesh", { searchKeys: ["plumber|somewhere_else"] });
    expect(await refusal(create())).toBe("not-allowed-now areaId");
    addWorker("w_ramesh", { isListed: false });
    expect(await refusal(create())).toBe("not-found");
    expect(open()).toBe(0);
  });

  it("marks urgent work in the message", async () => {
    await create({ isUrgent: true });
    expect(messages("w_ramesh")).toEqual(["enquiry_urgent"]);
  });
});

describe("the answer", () => {
  it("creates exactly one booking and shares the contact details", async () => {
    const id = await newEnquiry();
    expect(await accept(id)).toEqual({ status: "accepted" });
    expect(await accept(id)).toEqual({ status: "accepted" });
    expect(count(/^bookings\/[^/]+$/)).toBe(1);
    expect(get(`enquiries/${id}`)).toMatchObject({ status: "accepted", bookingId: id, respondedAt: START });
    expect(get(`bookings/${id}`)).toMatchObject({ status: "confirmed", scheduledDate: "2027-01-15" });
    expect(get(`bookings/${id}/contact/details`)).toMatchObject({
      customerPhone: "+919800000001",
      workerPhone: "+919800000002",
      line1: "House 4, Subhash Chowk",
      visibleUntil: at("2027-01-22T20:00"),
    });
    expect(JSON.stringify(get(`bookings/${id}`))).not.toMatch(/House 4|98000000/);
    expect(messages("c_anita")).toEqual(["enquiry_accepted"]);
    expect(open()).toBe(0);
    expect(store.in("enquiry_locks")).toEqual([]);
  });

  it("can be a refusal, and then nothing private is shared", async () => {
    const id = await newEnquiry();
    await decline(id);
    expect(get(`enquiries/${id}`)).toMatchObject({ status: "declined", declineReason: "busy" });
    expect(store.in("bookings")).toEqual([]);
    expect(messages("c_anita")).toEqual(["enquiry_declined"]);
    expect(await refusal(accept(id))).toBe("not-allowed-now status");
  });

  it("belongs to this worker, before the time is over", async () => {
    const id = await newEnquiry();
    addWorker("w_other");
    expect(await refusal(accept(id, "w_other"))).toBe("not-found");
    expect(await refusal(accept(id, "c_anita"))).toBe("not-found");
    now = at("2027-01-15T20:00");
    expect(await refusal(accept(id))).toBe("not-allowed-now expiresAt");
  });

  it("cannot be yes from a suspended worker or for a blocked customer", async () => {
    const id = await newEnquiry();
    addWorker("w_ramesh", { accountStatus: "suspended", isListed: false });
    expect(await refusal(accept(id))).toBe("account-blocked");
    addWorker("w_ramesh");
    store.docs.set("users/c_anita", { ...get("users/c_anita"), accountStatus: "suspended" });
    expect(await refusal(accept(id))).toBe("not-allowed-now status");
    expect(await refusal(decline(id))).toBe("none");
  });

  it("changes how often the worker is said to reply, after five", async () => {
    for (let i = 0; i < 4; i++) await decline(await newEnquiry());
    expect(get("workers/w_ramesh")?.["responseRate"]).toBeNull();
    await newEnquiry();
    now = at("2027-01-15T20:01");
    await expireOldEnquiries(store.asFirestore(), now);
    expect(get("workers/w_ramesh")?.["responseRate"]).toBe(0.8);
  });
});

describe("cancelling and waiting too long", () => {
  it("lets the customer cancel until there is an answer", async () => {
    const id = await newEnquiry();
    expect(await refusal(cancel(id, "w_ramesh"))).toBe("not-found");
    await cancel(id);
    await cancel(id);
    expect(get(`enquiries/${id}`)).toMatchObject({ status: "cancelled", cancelReason: "found_other" });
    expect(messages("w_ramesh").sort()).toEqual(["enquiry_cancelled", "enquiry_received"]);
    expect(open()).toBe(0);
    expect(get("workers/w_ramesh/private/stats")).toBeUndefined();

    const second = await newEnquiry();
    await accept(second);
    expect(await refusal(cancel(second))).toBe("not-allowed-now status");
  });

  it("closes what nobody answered, once", async () => {
    const id = await newEnquiry();
    expect(await expireOldEnquiries(store.asFirestore(), at("2027-01-15T19:59"))).toBe(0);
    expect(await expireOldEnquiries(store.asFirestore(), at("2027-01-15T20:00"))).toBe(1);
    expect(await expireOldEnquiries(store.asFirestore(), at("2027-01-15T20:15"))).toBe(0);
    expect(get(`enquiries/${id}`)).toMatchObject({ status: "expired" });
    expect(messages("c_anita")).toEqual(["enquiry_expired"]);
    expect(messages("w_ramesh")).toContain("enquiry_missed");
    expect(open()).toBe(0);
  });

  it("does not block a new enquiry when the clean-up is late", async () => {
    const old = await newEnquiry();
    now = at("2027-01-16T08:00");
    expect(await create({ preferredDate: "2027-01-16" })).toMatchObject({ isExisting: false });
    expect(get(`enquiries/${old}`)).toMatchObject({ status: "expired" });
    expect(open()).toBe(1);
    expect(store.in("enquiry_locks")).toHaveLength(1);
  });
});

it("saves a picture in the customer's own folder", async () => {
  const save = vi.fn<PhotoFiles["save"]>();
  const files = { save, remove: vi.fn(), hide: vi.fn(), show: vi.fn() };
  const image = sharp({ create: { width: 900, height: 700, channels: 3, background: "#884422" } });
  const result = await send(
    saveEnquiryPhotoOptions(files),
    { image: (await image.jpeg().toBuffer()).toString("base64") },
    "c_anita",
    "picture-request-0001",
  );
  expect(result).toEqual({ photoId: "picture-request-0001" });
  expect(save.mock.calls.map(([path]) => path)).toEqual([
    "enquiries/c_anita/picture-request-0001.jpg",
    "enquiries/c_anita/picture-request-0001_thumb.jpg",
  ]);
});
