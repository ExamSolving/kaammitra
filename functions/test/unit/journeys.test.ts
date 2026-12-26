import { readFileSync } from "node:fs";
import sharp from "sharp";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import { eraseDueAccounts, requestAccountDeletionOptions } from "../../src/accounts/account_deletion.js";
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { respondToEnquiryOptions } from "../../src/jobs/answer_enquiry.js";
import { completeUnanswered } from "../../src/jobs/booking_jobs.js";
import { cancelBookingOptions, updateBookingStatusOptions } from "../../src/jobs/change_booking.js";
import { createEnquiryOptions } from "../../src/jobs/create_enquiry.js";
import { expireOldEnquiries } from "../../src/jobs/enquiry_jobs.js";
import { resolveBookingDisputeOptions } from "../../src/operations/resolve_dispute.js";
import { repairRatings } from "../../src/reviews/check_ratings.js";
import { moderateReviewOptions } from "../../src/reviews/moderate_review.js";
import { replyToReviewOptions } from "../../src/reviews/reply_to_review.js";
import { submitReviewOptions } from "../../src/reviews/submit_review.js";
import { createReportOptions } from "../../src/support/create_report.js";
import { bootstrapUserOptions } from "../../src/users/profile.js";
import { getWorkerContactOptions } from "../../src/workers/get_worker_contact.js";
import type { PhotoFiles } from "../../src/workers/photo_files.js";
import { requestReinstatementOptions } from "../../src/workers/request_reinstatement.js";
import { reviewWorkerApplicationOptions } from "../../src/workers/review_worker_application.js";
import { saveWorkerProfileOptions } from "../../src/workers/save_worker_profile.js";
import { setWorkerAccountStatusOptions } from "../../src/workers/set_worker_account_status.js";
import { submitWorkerProfileOptions } from "../../src/workers/submit_worker_profile.js";
import { saveWorkerPhotoOptions } from "../../src/workers/worker_photos.js";
import { syncAllWorkers } from "../../src/workers/worker_listing.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

/**
 * The complete ways of docs/planning/TESTING_AND_RELEASE_PLAN.md section 4,
 * from the first login on. Each step uses only what the steps before it saved.
 */
const TOWN = "up_kushinagar_padrauna_padrauna_town";
const HOUR = 60 * 60 * 1000;
const PHONES: Record<string, string> = { c_anita: "+919800000001", w_ramesh: "+919800000002" };
const files: PhotoFiles = {
  save: async () => undefined,
  remove: async () => undefined,
  hide: async () => undefined,
  show: async () => undefined,
};
let store: FakeFirestore;
let now: Date;
let nextId = 0;

function send<Schema extends z.ZodType>(uid: string, options: SecureCallOptions<Schema>, payload: unknown) {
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
    (error: unknown) => (error instanceof AppError ? error.code : String(error)),
  );
const sample = (name: string) =>
  JSON.parse(readFileSync(`../packages/contracts/samples/${name}_request.json`, "utf8")).payload;
const get = (path: string) => store.docs.get(path) ?? {};
const later = (hours: number) => (now = new Date(now.getTime() + hours * HOUR));
const messages = (uid: string) => store.in(`users/${uid}/notifications`).map(({ type }) => type);

/** What the search of the app asks for. */
const found = async (service = "electrician") => {
  // On the live project this happens by itself after each change.
  await syncAllWorkers(store.asFirestore(), now);
  return [...store.docs]
    .filter(([path]) => /^workers\/[^/]+$/.test(path))
    .filter(([, worker]) => worker["isListed"] === true)
    .filter(([, worker]) => (worker["searchKeys"] as string[]).includes(`${service}|${TOWN}`))
    .map(([path]) => path.slice("workers/".length));
};

const signUp = (uid: string, activeMode: string, displayName: string) =>
  send(uid, bootstrapUserOptions, { ...sample("bootstrap_user"), activeMode, displayName });

async function registerWorker() {
  await signUp("w_ramesh", "worker", "रमेश कुमार");
  for (const part of ["basics", "services", "work", "area", "hours"]) {
    await send("w_ramesh", saveWorkerProfileOptions, sample(`save_worker_${part}`));
  }
  const image = await sharp({ create: { width: 800, height: 800, channels: 3, background: "#1d4ed8" } })
    .jpeg()
    .toBuffer();
  await send("w_ramesh", saveWorkerPhotoOptions(files), { purpose: "profile", image: image.toString("base64") });
  await send("w_ramesh", submitWorkerProfileOptions, sample("submit_worker_profile"));
}
const approve = () => send("s_mod", reviewWorkerApplicationOptions(files), sample("approve_worker"));

/** The app writes an address itself; the database rules check it. */
const saveAddress = () =>
  store.docs.set("users/c_anita/addresses/1", {
    label: "home",
    line1: "House 4",
    landmark: "Near the temple",
    areaId: TOWN,
    pincode: "274304",
    geo: null,
  });

const enquire = async (changes: object = {}) =>
  String(
    (
      await send("c_anita", createEnquiryOptions, {
        ...sample("create_enquiry"),
        serviceId: "electrician",
        photoIds: [],
        preferredDate: "2027-01-16",
        ...changes,
      })
    )["enquiryId"],
  );
const answer = (enquiryId: string, changes: object = { action: "accept" }) =>
  send("w_ramesh", respondToEnquiryOptions, { enquiryId, ...changes });
const step = (uid: string, bookingId: string, action: string, changes: object = {}) =>
  send(uid, updateBookingStatusOptions, { action, bookingId, ...changes });

beforeEach(async () => {
  now = new Date("2027-01-15T06:30:00.000Z");
  store = new FakeFirestore();
  store.docs.set("app_config/public", { catalogueVersion: `test ${nextId}` });
  for (const id of ["electrician", "appliance_repair"]) {
    store.docs.set(`services/${id}`, { isActive: true });
  }
  store.docs.set(`service_areas/${TOWN}`, {
    type: "locality",
    isActive: true,
    zoneId: "up_kushinagar_padrauna",
    name: { en: "Padrauna town", hi: "पडरौना शहर" },
    centroid: { latitude: 26.9, longitude: 83.97 },
  });
  store.docs.set("admin_users/s_mod", { role: "moderator", status: "active", zoneIds: [], displayName: "Mod" });
  await registerWorker();
  await signUp("c_anita", "customer", "अनीता गुप्ता");
  saveAddress();
});

it("a worker registers, staff approve, and only then customers find him", async () => {
  expect(await found()).toEqual([]);
  expect(await refusal(enquire())).toBe("not-found");
  await approve();
  expect(await found()).toEqual(["w_ramesh"]);
  // Nothing public contains a phone number.
  expect(JSON.stringify(get("workers/w_ramesh"))).not.toMatch(/98000/);
});

describe("with an approved worker", () => {
  beforeEach(async () => {
    await approve();
    await found();
  });

  it("goes from the enquiry to the review and the reply", async () => {
    const id = await enquire();
    await answer(id);
    expect(get(`bookings/${id}/contact/details`)).toMatchObject({ customerPhone: "+919800000001" });
    later(24);
    await step("w_ramesh", id, "start");
    later(2);
    await step("w_ramesh", id, "done", { finalAmountPaise: 45000 });
    await step("c_anita", id, "confirm");
    await send("c_anita", submitReviewOptions, { ...sample("submit_review"), bookingId: id });
    await send("w_ramesh", replyToReviewOptions, { ...sample("reply_to_review"), reviewId: id });

    expect(get("workers/w_ramesh")).toMatchObject({ completedJobs: 1, ratingCount: 1, ratingAvg: 5 });
    expect(get(`reviews/${id}`)).toMatchObject({ status: "published", reply: { text: "Thank you. Call me any time." } });
    expect(messages("w_ramesh")).toEqual(
      expect.arrayContaining(["enquiry_received", "booking_completed", "review_received"]),
    );
    // Everything agrees with everything.
    expect(await repairRatings(store.asFirestore(), now)).toEqual({ checked: 1, repaired: [] });
  });

  it("closes an enquiry that is declined or gets no answer, and a new one is possible", async () => {
    const first = await enquire();
    await answer(first, { action: "decline", reasonCode: "busy" });
    const second = await enquire();
    expect(second).not.toBe(first);
    later(30);
    expect(await expireOldEnquiries(store.asFirestore(), now)).toBe(1);
    expect(get(`enquiries/${second}`)["status"]).toBe("expired");
    expect(await refusal(answer(second))).toBe("not-allowed-now");
    expect(get("users/c_anita")["counters"]).toMatchObject({ openEnquiries: 0 });
  });

  it("cancels a job, and lets staff decide a complaint", async () => {
    const first = await enquire();
    await answer(first);
    await send("c_anita", cancelBookingOptions, { ...sample("cancel_booking"), bookingId: first });
    expect(get(`bookings/${first}`)["status"]).toBe("cancelled");

    const second = await enquire();
    await answer(second);
    later(24);
    await step("w_ramesh", second, "start");
    await step("c_anita", second, "dispute", { ...sample("dispute_booking"), bookingId: second });
    await send("s_mod", resolveBookingDisputeOptions, { ...sample("resolve_dispute"), bookingId: second });
    expect(get(`bookings/${second}`)["status"]).toBe("completed");
  });

  it("completes a job by itself when the customer never answers", async () => {
    const id = await enquire();
    await answer(id);
    later(24);
    await step("w_ramesh", id, "start");
    await step("w_ramesh", id, "done", { finalAmountPaise: null });
    later(73);
    expect(await completeUnanswered(store.asFirestore(), now)).toBe(1);
    expect(get(`bookings/${id}`)["status"]).toBe("completed");
  });

  it("hides a suspended worker until his appeal is accepted", async () => {
    const account = setWorkerAccountStatusOptions(files);
    const act = (action: string, changes: object = {}) =>
      send("s_mod", account, { action, uid: "w_ramesh", message: "", note: "Two customers called", ...changes });
    await act("suspend", { reasonCode: "complaint", days: 3 });
    expect(await found()).toEqual([]);
    expect(await refusal(send("c_anita", getWorkerContactOptions, sample("get_worker_contact")))).toBe("not-found");
    await send("w_ramesh", requestReinstatementOptions, sample("request_reinstatement"));
    await act("reinstate");
    expect(await found()).toEqual(["w_ramesh"]);
  });

  it("lets one person be both, but never hire himself", async () => {
    store.docs.set("users/w_ramesh/addresses/1", get("users/c_anita/addresses/1"));
    const own = { ...sample("create_enquiry"), serviceId: "electrician", photoIds: [], preferredDate: "2027-01-16" };
    expect(await refusal(send("w_ramesh", createEnquiryOptions, own))).toBe("not-allowed-now");
  });

  it("reports and blocks, then deletes the account after seven days", async () => {
    const id = await enquire();
    await answer(id, { action: "decline", reasonCode: "busy" });
    await send("c_anita", createReportOptions, { ...sample("create_report"), targetId: id, photoIds: [] });
    expect(await refusal(enquire())).toBe("not-allowed-now");

    await send("c_anita", requestAccountDeletionOptions, sample("request_account_deletion"));
    const services = { deleteLogin: async () => undefined, deleteFolder: async () => undefined };
    later(6 * 24);
    await eraseDueAccounts(store.asFirestore(), services, now);
    expect(store.docs.has("users/c_anita")).toBe(true);
    later(2 * 24);
    await eraseDueAccounts(store.asFirestore(), services, now);
    const left = [...store.docs].filter(([path]) => !path.startsWith("request_keys/"));
    expect(left.filter(([path]) => path.startsWith("users/c_anita"))).toEqual([]);
    // No name, number or street stays anywhere.
    expect(JSON.stringify(left)).not.toMatch(/अनीता|9800000001|House 4/);
  });

  it("repairs ratings that do not match the reviews", async () => {
    const id = await enquire();
    await answer(id);
    later(24);
    await step("w_ramesh", id, "start");
    await step("w_ramesh", id, "done", { finalAmountPaise: null });
    await step("c_anita", id, "confirm");
    await send("c_anita", submitReviewOptions, { ...sample("submit_review"), bookingId: id });
    const right = get("workers/w_ramesh");
    store.docs.set("workers/w_ramesh", { ...right, ratingCount: 9, ratingAvg: 1.2 });
    const check = () => repairRatings(store.asFirestore(), now);
    expect((await check()).repaired).toEqual(["w_ramesh"]);
    expect(get("workers/w_ramesh")).toMatchObject({ ratingCount: 1, ratingAvg: 5, ratingBreakdown: { "5": 1 } });

    // A removed review counts no more, and old ones are not read again.
    await send("s_mod", moderateReviewOptions, { ...sample("remove_review"), reviewId: id });
    expect(get("workers/w_ramesh")["ratingCount"]).toBe(0);
    expect((await check()).repaired).toEqual([]);
    later(4 * 24);
    expect(await check()).toEqual({ checked: 0, repaired: [] });
  });
});
