import { readFileSync } from "node:fs";
import { beforeEach, describe, expect, it, vi } from "vitest";
import type { z } from "zod";
import workerReasons from "../../../packages/contracts/worker_reasons.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { claimAssistedDraftOptions, createAssistedDraftOptions } from "../../src/workers/assisted_drafts.js";
import type { PhotoFiles } from "../../src/workers/photo_files.js";
import { requestReinstatementOptions } from "../../src/workers/request_reinstatement.js";
import { reviewWorkerApplicationOptions } from "../../src/workers/review_worker_application.js";
import { saveWorkerProfileOptions } from "../../src/workers/save_worker_profile.js";
import { setWorkerAccountStatusOptions } from "../../src/workers/set_worker_account_status.js";
import { setWorkerAvailabilityOptions } from "../../src/workers/set_worker_availability.js";
import { submitWorkerProfileOptions } from "../../src/workers/submit_worker_profile.js";
import { WORKER_REASONS } from "../../src/workers/worker_reasons.js";
import { newWorker, newWorkerStatus } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const START = new Date("2027-01-15T06:30:00.000Z");
const DAY = 24 * 60 * 60 * 1000;
const TOWN = "up_kushinagar_padrauna_padrauna_town";
const ZONE = "up_kushinagar_padrauna";
const files = {
  save: vi.fn<PhotoFiles["save"]>(),
  remove: vi.fn<PhotoFiles["remove"]>(),
  hide: vi.fn<PhotoFiles["hide"]>(),
  show: vi.fn<PhotoFiles["show"]>(),
};
const review = reviewWorkerApplicationOptions(files);
const account = setWorkerAccountStatusOptions(files);
const availability = setWorkerAvailabilityOptions(files);
let store: FakeFirestore;
let now: Date;
let nextId = 0;

function send<Schema extends z.ZodType>(options: SecureCallOptions<Schema>, payload: unknown, uid: string) {
  const isStaff = uid.startsWith("s_");
  return runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: {
        uid,
        phone: isStaff ? null : "+919800000003",
        authTime: now.getTime() / 1000 - 60,
        hasSecondFactor: isStaff,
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

const worker = () => store.docs.get("workers/w_ramesh") ?? {};
const status = () => store.docs.get("workers/w_ramesh/private/status") ?? {};
const queue = () => store.docs.get("worker_reviews/w_ramesh");
const setWorker = (changes: object) => store.docs.set("workers/w_ramesh", { ...worker(), ...changes });
const later = (days: number) => (now = new Date(now.getTime() + days * DAY));

const approve = (by = "s_mod", changes: object = {}) =>
  send(review, { ...sample("approve_worker"), ...changes }, by);
const decide = (action: string, changes: object = {}, by = "s_mod") =>
  send(review, { action, uid: "w_ramesh", reasonCode: "photo_unclear", message: "", note: "", ...changes }, by);
const act = (action: string, changes: object = {}, by = "s_mod") =>
  send(account, { action, uid: "w_ramesh", message: "", note: "Two customers called", ...changes }, by);
const suspend = (days: number | null = 3, by = "s_mod") => act("suspend", { reasonCode: "complaint", days }, by);
const rename = (displayName: string) =>
  send(saveWorkerProfileOptions, { section: "basics", displayName, languages: ["hi"], whatsappPhone: null }, "w_ramesh");
const appeal = () => send(requestReinstatementOptions, sample("request_reinstatement"), "w_ramesh");
const resume = () => send(availability, { action: "resume" }, "w_ramesh");
const seenAt = () => (status()["updatedAt"] as Date).getTime();

beforeEach(() => {
  vi.resetAllMocks();
  now = START;
  store = new FakeFirestore();
  store.docs.set("users/w_ramesh", { accountStatus: "active", hasWorkerProfile: true, phone: "+919800000009" });
  store.docs.set("services/plumber", { isActive: true });
  store.docs.set(`service_areas/${TOWN}`, {
    type: "locality",
    isActive: true,
    zoneId: ZONE,
    name: { en: "Padrauna town", hi: "पडरौना शहर" },
    centroid: { latitude: 26.9, longitude: 83.97 },
  });
  for (const [id, role, zoneIds] of [
    ["s_mod", "moderator", []],
    ["s_mod2", "moderator", [ZONE]],
    ["s_far", "moderator", ["up_kushinagar_kasya"]],
    ["s_admin", "admin", []],
    ["s_super", "super_admin", []],
  ] as const) {
    store.docs.set(`admin_users/${id}`, { role, status: "active", zoneIds, displayName: id });
  }
  store.docs.set("workers/w_ramesh", {
    ...newWorker(now),
    displayName: "Ramesh Kumar",
    photoPath: "workers/w_ramesh/profile/old.jpg",
    thumbPath: "workers/w_ramesh/profile/old_thumb.jpg",
    serviceIds: ["plumber"],
    primaryServiceId: "plumber",
    experienceYears: 12,
    homeAreaId: TOWN,
  });
  store.docs.set("workers/w_ramesh/private/status", newWorkerStatus(now));
});

it("has the same reasons as the app and the portal", () => {
  expect(WORKER_REASONS).toEqual(workerReasons);
});

describe("the check of a new worker", () => {
  beforeEach(() => send(submitWorkerProfileOptions, sample("submit_worker_profile"), "w_ramesh"));

  it("starts with an entry in the queue, which is not public data", () => {
    expect(queue()).toMatchObject({ kind: "new", displayName: "Ramesh Kumar", zoneId: ZONE, since: START });
    expect(JSON.stringify(queue())).not.toContain("+91");
  });

  it("keeps the place in the queue when the worker corrects a detail", async () => {
    later(1);
    await send(
      saveWorkerProfileOptions,
      { section: "work", experienceYears: 13, visitChargePaise: null, startingPricePaise: null, about: "" },
      "w_ramesh",
    );
    expect(queue()?.["since"]).toEqual(START);
  });

  it("approves: listed, verified, recorded, and the worker is told", async () => {
    await approve();
    expect(worker()).toMatchObject({ verificationStatus: "approved", isListed: true, badges: ["verified"] });
    expect(queue()).toBeUndefined();
    expect(store.docs.get("workers/w_ramesh/private/verification")).toMatchObject({
      checkedBy: "s_mod",
      idType: "voter_id",
      idSeenAt: START,
    });
    expect(store.in("audit_logs")).toMatchObject([
      { action: "worker.approved", actorId: "s_mod", targetId: "w_ramesh", after: { isListed: true } },
    ]);
    expect(store.in("users/w_ramesh/notifications")).toMatchObject([{ type: "worker_approved" }]);
  });

  it("does not list somebody who has paused", async () => {
    setWorker({ accountStatus: "paused" });
    await approve();
    expect(worker()).toMatchObject({ verificationStatus: "approved", isListed: false });
    await resume();
    expect(worker()["isListed"]).toBe(true);
  });

  it.each<[string, object, string]>([
    ["an open check", { checklist: { ...sample("approve_worker").checklist, faceMatches: false } }, "invalid-input checklist.faceMatches"],
    ["the number of the document", { idNumber: "1234" }, "invalid-input idNumber"],
  ])("refuses an approval with %s", async (_, changes, expected) => {
    expect(await refusal(approve("s_mod", changes))).toBe(expected);
  });

  it("refuses staff of another town, workers and an incomplete profile", async () => {
    expect(await refusal(approve("s_far"))).toBe("permission-denied zoneId");
    expect(await refusal(approve("s_mod2", { uid: "nobody" }))).toBe("not-found");
    expect(await refusal(approve("w_ramesh"))).toBe("second-factor-required");
    setWorker({ photoPath: null });
    expect(await refusal(approve())).toBe("invalid-input photoPath");
  });

  it("asks for a correction and gets the profile back", async () => {
    await decide("request_changes", { message: "धूप का चश्मा न हो", note: "called twice" });
    expect(worker()).toMatchObject({ verificationStatus: "changes_requested", isListed: false });
    expect(status()).toMatchObject({ statusReasonCode: "photo_unclear", messageToWorker: "धूप का चश्मा न हो" });
    // The worker can read this record, so internal notes stay out of it.
    expect(JSON.stringify(status())).not.toContain("called twice");
    expect(queue()).toBeUndefined();
    await send(submitWorkerProfileOptions, sample("submit_worker_profile"), "w_ramesh");
    expect(queue()).toMatchObject({ kind: "new" });
  });

  it("rejects for 30 days", async () => {
    await decide("reject", { reasonCode: "identity_missing" });
    expect(worker()["verificationStatus"]).toBe("rejected");
    const again = () => send(submitWorkerProfileOptions, sample("submit_worker_profile"), "w_ramesh");
    later(29);
    expect(await refusal(again())).toBe("not-allowed-now");
    later(1);
    await again();
    expect(worker()["verificationStatus"]).toBe("submitted");
  });

  it("needs words when the reason is only 'other'", async () => {
    expect(await refusal(decide("reject", { reasonCode: "other" }))).toBe("invalid-input message");
  });

  it("decides only once", async () => {
    await approve();
    expect(await refusal(approve())).toBe("not-allowed-now verificationStatus");
    expect(await refusal(decide("reject"))).toBe("not-allowed-now verificationStatus");
  });
});

describe("a change after the approval", () => {
  beforeEach(() => {
    setWorker({ verificationStatus: "approved", isListed: true });
  });

  it("waits, and then replaces the approved value", async () => {
    await rename("Ramesh Prasad");
    expect(worker()["displayName"]).toBe("Ramesh Kumar");
    expect(queue()).toMatchObject({ kind: "changes" });
    await send(review, { action: "approve_changes", uid: "w_ramesh", seenAt: seenAt(), note: "" }, "s_mod");
    expect(worker()).toMatchObject({ displayName: "Ramesh Prasad", isListed: true });
    expect(status()["pendingChanges"]).toEqual({});
    expect(queue()).toBeUndefined();
  });

  it("is never published if it changed after staff looked at it", async () => {
    await rename("Ramesh Prasad");
    const seen = seenAt();
    later(1);
    await rename("Best Plumber In Town");
    const publish = send(review, { action: "approve_changes", uid: "w_ramesh", seenAt: seen, note: "" }, "s_mod");
    expect(await refusal(publish)).toBe("not-allowed-now seenAt");
  });

  it("can be refused with an answer, which a new change removes", async () => {
    await rename("Best Plumber In Town");
    await decide("refuse_changes", { reasonCode: "name_wrong", seenAt: seenAt() });
    expect(worker()["displayName"]).toBe("Ramesh Kumar");
    expect(status()).toMatchObject({ pendingChanges: {}, statusReasonCode: "name_wrong" });
    await rename("Ramesh Prasad");
    expect(status()["statusReasonCode"]).toBeNull();
  });

  it("is withdrawn by going back to the approved value", async () => {
    await rename("Ramesh Prasad");
    await rename("Ramesh Kumar");
    expect(status()["pendingChanges"]).toEqual({});
    expect(queue()).toBeUndefined();
  });

  it.each([
    ["approve_changes", "old"],
    ["refuse_changes", "new"],
  ])("removes the picture that is not needed after %s", async (action, unused) => {
    const picture = (name: string) => ({
      photoPath: `workers/w_ramesh/profile/${name}.jpg`,
      thumbPath: `workers/w_ramesh/profile/${name}_thumb.jpg`,
    });
    store.docs.set("workers/w_ramesh/private/status", { ...status(), pendingChanges: picture("new") });
    if (action === "approve_changes") {
      await send(review, { action, uid: "w_ramesh", seenAt: seenAt(), note: "" }, "s_mod");
    } else {
      await decide(action, { seenAt: seenAt() });
    }
    expect(files.remove.mock.calls.flat()).toEqual(Object.values(picture(unused)));
  });
});

describe("a suspension", () => {
  beforeEach(() => {
    setWorker({ verificationStatus: "approved", isListed: true });
  });

  it("removes the listing and the pictures at once, and says why", async () => {
    await suspend();
    expect(worker()).toMatchObject({ accountStatus: "suspended", isListed: false });
    expect(files.hide).toHaveBeenCalledWith("w_ramesh");
    expect(status()).toMatchObject({
      statusReasonCode: "complaint",
      suspendedUntil: new Date(START.getTime() + 3 * DAY),
    });
    expect(JSON.stringify(status())).not.toMatch(/s_mod|customers called/);
    expect(await refusal(rename("Somebody Else"))).toBe("account-blocked");
  });

  it("lasts at most 7 days when a moderator decides, and only Super Admins ban", async () => {
    expect(await refusal(suspend(8))).toBe("permission-denied days");
    expect(await refusal(suspend(null))).toBe("permission-denied days");
    const ban = (by: string) => act("ban", { reasonCode: "unsafe" }, by);
    expect(await refusal(ban("s_admin"))).toBe("permission-denied ban");
    await suspend(null, "s_admin");
    await ban("s_super");
    expect(await refusal(act("reinstate", {}, "s_admin"))).toBe("permission-denied ban");
    await act("reinstate", {}, "s_super");
    expect(worker()).toMatchObject({ accountStatus: "active", isListed: true });
    expect(files.show).toHaveBeenCalledWith("w_ramesh");
  });

  it("cannot be softened by a moderator when an admin decided", async () => {
    await suspend(null, "s_admin");
    expect(await refusal(suspend(1))).toBe("permission-denied suspendedBy");
    expect(await refusal(act("reinstate"))).toBe("permission-denied suspendedBy");
  });

  it("ends by itself: after the last day the worker returns with one tap", async () => {
    await suspend(3);
    later(2);
    expect(await refusal(resume())).toBe("account-blocked");
    later(1);
    await resume();
    expect(worker()).toMatchObject({ accountStatus: "active", isListed: true });
    expect(status()).toMatchObject({ statusReasonCode: null, suspendedUntil: null });
    expect(files.show).toHaveBeenCalledWith("w_ramesh");
  });

  it("never ends by itself without an end date", async () => {
    await suspend(null, "s_admin");
    later(400);
    expect(await refusal(resume())).toBe("account-blocked");
  });

  it("does not list somebody again who had paused before", async () => {
    setWorker({ accountStatus: "paused", isListed: false });
    await suspend();
    await act("reinstate");
    expect(worker()).toMatchObject({ accountStatus: "paused", isListed: false });
  });

  it("brings an unanswered change back into the queue afterwards", async () => {
    await rename("Ramesh Prasad");
    await suspend();
    expect(queue()).toBeUndefined();
    await act("reinstate");
    expect(queue()).toMatchObject({ kind: "changes" });
  });

  it("can be appealed, and somebody else decides", async () => {
    await suspend();
    await appeal();
    expect(queue()).toMatchObject({ kind: "appeal" });
    expect(await refusal(appeal())).toBe("not-allowed-now appealStatus");
    expect(await refusal(act("reinstate"))).toBe("not-allowed-now secondPerson");
    expect(await refusal(act("refuse_appeal"))).toBe("not-allowed-now secondPerson");
    await act("reinstate", {}, "s_mod2");
    expect(worker()["accountStatus"]).toBe("active");
    expect(queue()).toBeUndefined();
  });

  it("lets the only staff member decide alone", async () => {
    await suspend(null, "s_super");
    await appeal();
    // Admins could not lift a Super Admin's decision, so they do not count.
    await act("reinstate", {}, "s_super");
    expect(worker()["accountStatus"]).toBe("active");
  });

  it("accepts a second appeal 30 days after a refusal", async () => {
    await suspend(null, "s_admin");
    await appeal();
    await act("refuse_appeal", { message: "Please pay the customer back" }, "s_super");
    expect(status()).toMatchObject({ appealStatus: "refused", messageToWorker: "Please pay the customer back" });
    later(29);
    expect(await refusal(appeal())).toBe("not-allowed-now");
    later(1);
    await appeal();
    expect(status()["appealStatus"]).toBe("open");
  });

  it("is needed before an appeal", async () => {
    expect(await refusal(appeal())).toBe("not-allowed-now accountStatus");
  });
});

describe("a prepared profile", () => {
  const DRAFT = "assisted_drafts/+919800000003";
  const prepare = (changes: object = {}, by = "s_mod") =>
    send(createAssistedDraftOptions, { ...sample("create_assisted_draft"), ...changes }, by);
  const claim = () => send(claimAssistedDraftOptions, {}, "w_sunil");
  beforeEach(() => {
    store.docs.set("users/w_sunil", { accountStatus: "active", hasWorkerProfile: false, phone: "+919800000003" });
  });

  it("is taken over by the login with that number, and is still a draft", async () => {
    await prepare();
    await claim();
    expect(store.docs.get("workers/w_sunil")).toMatchObject({
      displayName: "सुनील यादव",
      experienceYears: 8,
      primaryServiceId: "plumber",
      homeAreaName: { en: "Padrauna town" },
      verificationStatus: "draft",
      isListed: false,
    });
    expect(JSON.stringify(store.docs.get("workers/w_sunil"))).not.toMatch(/\+91|s_mod/);
    expect(store.docs.get("workers/w_sunil/private/contact")).toMatchObject({ phone: "+919800000003" });
    expect(store.docs.get("users/w_sunil")).toMatchObject({ hasWorkerProfile: true });
    expect(store.docs.has(DRAFT)).toBe(false);
  });

  it("never writes the whole number into the audit log", async () => {
    await prepare();
    expect(JSON.stringify(store.in("audit_logs"))).not.toContain("9800000003");
  });

  it("needs the worker's agreement, a free number and the right town", async () => {
    expect(await refusal(prepare({ hasAgreed: false }))).toBe("invalid-input hasAgreed");
    expect(await refusal(prepare({ phone: "+919800000009" }))).toBe("not-allowed-now phone");
    expect(await refusal(prepare({}, "s_far"))).toBe("permission-denied zoneId");
    expect(await refusal(prepare({ about: "Call 98000 00003" }))).toBe("invalid-input about");
  });

  it("expires after 30 days, and can be deleted", async () => {
    await prepare();
    later(30);
    expect(await refusal(claim())).toBe("not-found");
    await send(createAssistedDraftOptions, { action: "delete", phone: "+919800000003", reason: "Wrong number" }, "s_mod");
    expect(store.docs.has(DRAFT)).toBe(false);
  });

  it("never replaces a profile that exists", async () => {
    await prepare();
    store.docs.set("workers/w_sunil", { displayName: "Mine" });
    expect(await refusal(claim())).toBe("not-allowed-now hasWorkerProfile");
  });
});
