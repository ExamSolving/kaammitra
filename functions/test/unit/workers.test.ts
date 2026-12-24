import { readFileSync } from "node:fs";
import sharp, { type Sharp } from "sharp";
import { beforeEach, describe, expect, it, vi } from "vitest";
import type { z } from "zod";
import workerLimits from "../../../packages/contracts/worker_limits.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type Caller, type UserCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { makePhotos, type PhotoFiles } from "../../src/workers/photo_files.js";
import { saveWorkerProfileOptions } from "../../src/workers/save_worker_profile.js";
import { setWorkerAvailabilityOptions } from "../../src/workers/set_worker_availability.js";
import { submitWorkerProfileOptions } from "../../src/workers/submit_worker_profile.js";
import { WORKER_LIMITS } from "../../src/workers/worker_limits.js";
import { deleteWorkerPhotoOptions, saveWorkerPhotoOptions } from "../../src/workers/worker_photos.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const NOW = new Date("2027-01-15T06:30:00.000Z");
const TOWN = "up_kushinagar_padrauna_padrauna_town";
const files = {
  save: vi.fn<PhotoFiles["save"]>(),
  remove: vi.fn<PhotoFiles["remove"]>(),
  hide: vi.fn<PhotoFiles["hide"]>(),
  show: vi.fn<PhotoFiles["show"]>(),
};
const setAvailability = setWorkerAvailabilityOptions(files);
const savePhoto = saveWorkerPhotoOptions(files);
const deletePhoto = deleteWorkerPhotoOptions(files);
let store: FakeFirestore;
let nextId = 0;

const send = <Schema extends z.ZodType>(
  options: UserCallOptions<Schema>,
  payload: unknown,
  { caller = {}, requestId }: { caller?: Partial<Caller>; requestId?: string } = {},
) =>
  runSecureCall(
    options,
    {
      data: { requestId: requestId ?? `request-id-number-${nextId++}`, payload },
      caller: { uid: "w1", phone: "+919800000002", authTime: 0, hasSecondFactor: false, ...caller },
      isAppVerified: true,
    },
    {
      db: store.asFirestore(),
      loadSettings: async () => readSettings({ limits: { saveWorkerProfile: 500, uploadImage: 500 } }),
      now: () => NOW,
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
  JSON.parse(readFileSync(`../packages/contracts/samples/${name}.json`, "utf8")).payload;
const save = (name: string, change: object = {}) =>
  send(saveWorkerProfileOptions, { ...sample(`save_worker_${name}_request`), ...change });
const worker = () => store.docs.get("workers/w1") ?? {};
const pending = () => store.docs.get("workers/w1/private/status")?.["pendingChanges"];
const setStatus = (verificationStatus: string) =>
  store.docs.set("workers/w1", { ...worker(), verificationStatus });

const picture = (width = 1600, height = 1200) =>
  sharp({ create: { width, height, channels: 3, background: "#884422" } });
const asText = async (image: Sharp) => (await image.jpeg().toBuffer()).toString("base64");

async function completeProfile() {
  for (const section of ["basics", "services", "work", "area"]) {
    await save(section);
  }
  await send(savePhoto, { purpose: "profile", image: await asText(picture()) });
}

beforeEach(() => {
  vi.resetAllMocks();
  store = new FakeFirestore();
  store.docs.set("users/w1", { accountStatus: "active", hasWorkerProfile: false });
  for (const id of ["electrician", "appliance_repair", "plumber"]) {
    store.docs.set(`services/${id}`, { isActive: true });
  }
  store.docs.set("services/closed", { isActive: false });
  store.docs.set(`service_areas/${TOWN}`, {
    type: "locality",
    isActive: true,
    name: { en: "Padrauna town", hi: "पडरौना शहर" },
    centroid: { latitude: 26.9, longitude: 83.97 },
  });
});

it("has the same limits as the app", () => {
  expect(WORKER_LIMITS).toEqual(workerLimits);
});

describe("saveWorkerProfile", () => {
  it("starts a draft that is not public and keeps the phone number apart", async () => {
    await save("basics");
    expect(worker()).toMatchObject({
      displayName: "रमेश कुमार",
      verificationStatus: "draft",
      isListed: false,
    });
    expect(JSON.stringify(worker())).not.toContain("+91");
    expect(store.docs.get("workers/w1/private/contact")).toMatchObject({
      phone: "+919800000002",
    });
    expect(store.docs.get("users/w1")).toMatchObject({ hasWorkerProfile: true });
  });

  it("keeps earlier steps when a later one is saved", async () => {
    await save("basics");
    await save("services");
    await save("work");
    await save("area");
    await save("hours");
    expect(worker()).toMatchObject({
      displayName: "रमेश कुमार",
      primaryServiceId: "electrician",
      experienceYears: 12,
      startingPricePaise: null,
      homeAreaName: { en: "Padrauna town" },
      radiusKm: 5,
      workingHours: { sun: ["10:00", "14:00"] },
    });
  });

  it("needs the name first, and a phone login", async () => {
    expect(await refusal(save("services"))).toBe("not-allowed-now displayName");
    const input = sample("save_worker_basics_request");
    expect(await refusal(send(saveWorkerProfileOptions, input, { caller: { phone: null } }))).toBe(
      "permission-denied",
    );
  });

  it.each<[string, string, object]>([
    ["basics", "a phone number as a name", { displayName: "Ramesh 9800000002" }],
    ["basics", "a protected field", { verificationStatus: "approved" }],
    ["basics", "a listing by the worker", { isListed: true }],
    ["services", "too many services", { serviceIds: ["a_1", "b_1", "c_1", "d_1"].map((s) => `x${s}`) }],
    ["services", "the same service twice", { serviceIds: ["plumber", "plumber"] }],
    ["services", "a service that is off", { serviceIds: ["closed"] }],
    ["work", "a phone number in the text", { about: "Call 98000 00002" }],
    ["work", "a Hindi phone number in the text", { about: "फ़ोन ९८००० ०००२" }],
    ["work", "a link in the text", { about: "see www.example" }],
    ["work", "a price with paise", { visitChargePaise: 150 }],
    ["area", "an unknown place", { homeAreaId: "up_kushinagar_nowhere" }],
    ["area", "a radius above the limit", { radiusKm: 21 }],
    ["hours", "hours that end before they start", { workingHours: { mon: ["19:00", "09:00"] } }],
    ["hours", "a week without a working day", { workingHours: {} }],
  ])("%s: refuses %s", async (section, _name, change) => {
    await save("basics");
    expect(await refusal(save(section, change))).toMatch(/^invalid-input/);
  });

  it("accepts ordinary numbers in the text", async () => {
    await save("basics");
    expect(await refusal(save("work", { about: "12 years, 24x7, 500+ houses" }))).toBe("none");
  });

  it("keeps the approved version public while a new name waits for staff", async () => {
    await completeProfile();
    setStatus("approved");
    expect(await save("basics", { displayName: "Ramesh Electric", languages: ["en"] })).toEqual({
      isPending: true,
    });
    expect(worker()).toMatchObject({ displayName: "रमेश कुमार", languages: ["en"] });
    expect(pending()).toEqual({ displayName: "Ramesh Electric" });

    await save("work", { startingPricePaise: 30000 });
    expect(worker()).toMatchObject({ startingPricePaise: 30000 });

    // Going back to the approved name withdraws the change.
    await save("basics");
    expect(pending()).toEqual({});
  });

  it("does not change what staff are looking at", async () => {
    await completeProfile();
    setStatus("submitted");
    expect(await refusal(save("services", { serviceIds: ["plumber"] }))).toBe(
      "not-allowed-now serviceIds",
    );
    expect(await refusal(save("services"))).toBe("none");
    expect(await refusal(save("hours"))).toBe("none");
  });

  it("lets a suspended worker change nothing", async () => {
    await save("basics");
    store.docs.set("workers/w1", { ...worker(), accountStatus: "suspended" });
    expect(await refusal(save("work"))).toBe("account-blocked");
    expect(await refusal(send(setAvailability, { action: "resume" }))).toBe(
      "account-blocked",
    );
  });
});

describe("submitWorkerProfile", () => {
  const submit = () => send(submitWorkerProfileOptions, sample("submit_worker_profile_request"));

  it("names everything that is missing", async () => {
    expect(await refusal(submit())).toBe("not-allowed-now displayName");
    await save("basics");
    expect(await refusal(submit())).toBe(
      "invalid-input photoPath serviceIds experienceYears homeAreaId",
    );
  });

  it("sends a complete profile once, records the consent and does not list it", async () => {
    await completeProfile();
    await submit();
    expect(worker()).toMatchObject({ verificationStatus: "submitted", isListed: false });
    expect(store.docs.get("users/w1/consents/worker_listing_1")).toMatchObject({ language: "hi" });
    expect(await refusal(submit())).toBe("not-allowed-now");
  });

  it("lets a rejected worker try again after 30 days", async () => {
    await completeProfile();
    setStatus("rejected");
    const decided = (days: number) =>
      store.docs.set("workers/w1/private/verification", {
        decidedAt: new Date(NOW.getTime() - days * 86_400_000),
      });
    decided(29);
    expect(await refusal(submit())).toBe("not-allowed-now");
    decided(31);
    expect(await refusal(submit())).toBe("none");
  });

  it("needs the agreement", async () => {
    await completeProfile();
    expect(
      await refusal(send(submitWorkerProfileOptions, { agrees: false, language: "hi" })),
    ).toBe("invalid-input agrees");
  });
});

describe("setWorkerAvailability", () => {
  const set = (input: object) => send(setAvailability, input);

  it("sets a day off until a date in India, and forgets it afterwards", async () => {
    await save("basics");
    await set(sample("set_worker_off_request"));
    expect(worker()).toMatchObject({
      availability: "off",
      availableFrom: new Date("2027-01-19T18:30:00.000Z"),
    });
    await set({ action: "available" });
    expect(worker()).toMatchObject({ availability: "available", availableFrom: null });
    await set({ action: "off", availableFrom: "2020-01-01" });
    expect(worker()).toMatchObject({ availability: "off", availableFrom: null });
  });

  it("pauses and resumes the listing", async () => {
    await save("basics");
    await set({ action: "pause" });
    expect(worker()).toMatchObject({ accountStatus: "paused" });
    await set({ action: "resume" });
    expect(worker()).toMatchObject({ accountStatus: "active" });
  });
});

describe("photos", () => {
  it("removes the position and camera, and turns the picture upright", async () => {
    const source = await picture(1600, 1200)
      .withExif({ IFD0: { Make: "SecretPhone" }, IFD3: { GPSLatitude: "26/1 54/1 0/1" } })
      .withMetadata({ orientation: 6 })
      .jpeg()
      .toBuffer();
    expect((await sharp(source).metadata()).exif).toBeDefined();

    const { full, thumb } = await makePhotos(source, "portfolio");
    const clean = await sharp(full).metadata();
    expect(clean.exif).toBeUndefined();
    expect(full.includes("SecretPhone")).toBe(false);
    expect([clean.width, clean.height]).toEqual([960, 1280]);
    expect((await sharp(thumb).metadata()).width).toBe(320);
  });

  it("makes profile photos square", async () => {
    const { full } = await makePhotos(await picture().png().toBuffer(), "profile");
    const { width, height, format } = await sharp(full).metadata();
    expect([width, height, format]).toEqual([800, 800, "jpeg"]);
  });

  it.each<[string, () => Promise<Buffer>]>([
    ["a text file", async () => Buffer.from("not a picture".repeat(50))],
    ["a drawing with code", async () => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="900" height="900">${" ".repeat(200)}</svg>`)],
    ["a tiny picture", async () => picture(200, 900).jpeg().toBuffer()],
    ["a cut-off file", async () => (await picture().jpeg().toBuffer()).subarray(0, 3000)],
  ])("refuses %s", async (_name, make) => {
    await save("basics");
    const image = (await make()).toString("base64");
    expect(await refusal(send(savePhoto, { purpose: "profile", image }))).toBe(
      "invalid-input image",
    );
    expect(files.save).not.toHaveBeenCalled();
  });

  it("replaces the profile photo and removes the old files", async () => {
    await save("basics");
    const image = await asText(picture());
    await send(savePhoto, { purpose: "profile", image }, { requestId: "first-photo-request" });
    await send(savePhoto, { purpose: "profile", image }, { requestId: "second-photo-request" });
    expect(worker()["photoPath"]).toBe("workers/w1/profile/second-photo-request.jpg");
    expect(files.remove).toHaveBeenCalledWith("workers/w1/profile/first-photo-request.jpg");
  });

  it("saves a repeated request only once", async () => {
    await save("basics");
    await save("services");
    const input = { purpose: "portfolio", serviceId: "electrician", image: await asText(picture()) };
    await send(savePhoto, input, { requestId: "work-photo-request" });
    await send(savePhoto, input, { requestId: "work-photo-request" });
    expect(worker()["photoCount"]).toBe(1);
    expect(files.save).toHaveBeenCalledTimes(2);
  });

  it("keeps the approved photo until staff have seen the new one", async () => {
    await completeProfile();
    const approved = worker()["photoPath"];
    setStatus("approved");
    const image = await asText(picture());
    expect(await send(savePhoto, { purpose: "profile", image })).toMatchObject({ isPending: true });
    expect(worker()["photoPath"]).toBe(approved);
    expect(pending()).toHaveProperty("photoPath");
    setStatus("submitted");
    expect(await refusal(send(savePhoto, { purpose: "profile", image }))).toBe(
      "not-allowed-now photoPath",
    );
  });

  it("limits work photos and accepts only the worker's own services", async () => {
    await save("basics");
    await save("services");
    const image = await asText(picture());
    const add = (serviceId: string) => send(savePhoto, { purpose: "portfolio", serviceId, image });
    expect(await refusal(add("plumber"))).toBe("invalid-input serviceId");
    store.docs.set("workers/w1", { ...worker(), photoCount: WORKER_LIMITS.photos });
    expect(await refusal(add("electrician"))).toBe("not-allowed-now photos");
  });

  it("deletes a work photo with its files", async () => {
    await save("basics");
    await save("services");
    const image = await asText(picture());
    const { photoId } = await send(savePhoto, {
      purpose: "portfolio",
      serviceId: "electrician",
      image,
    });
    await send(deletePhoto, { photoId });
    expect(worker()["photoCount"]).toBe(0);
    expect(files.remove).toHaveBeenCalledTimes(2);
    expect(await refusal(send(deletePhoto, { photoId }))).toBe("not-found");
  });
});
