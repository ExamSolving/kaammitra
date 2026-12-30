import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import rightsCases from "../../../packages/contracts/plan_rights.json" with { type: "json" };
import planRules from "../../../packages/contracts/plan_rules.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { createEnquiryOptions } from "../../src/jobs/create_enquiry.js";
import { grantPlanOptions } from "../../src/plans/grant_plan.js";
import { endPlans } from "../../src/plans/plan_jobs.js";
import { PLAN_RULES, RECOMMENDED, type Limits } from "../../src/plans/plan_rules.js";
import { rightsOf } from "../../src/plans/rights.js";
import { switchPlansOptions } from "../../src/plans/switch_plans.js";
import { upsertPlanOptions } from "../../src/plans/upsert_plan.js";
import { createAssistedDraftOptions } from "../../src/workers/assisted_drafts.js";
import type { PhotoFiles } from "../../src/workers/photo_files.js";
import { saveWorkerProfileOptions } from "../../src/workers/save_worker_profile.js";
import { syncAllWorkers } from "../../src/workers/worker_listing.js";
import { newWorker, newWorkerStatus } from "../../src/workers/worker_record.js";
import { saveWorkerPhotoOptions } from "../../src/workers/worker_photos.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const START = new Date("2027-05-01T06:30:00.000Z");
const DAY = 24 * 60 * 60 * 1000;
const PLACES = { town: 0, near: 4, middle: 9, far: 18, edge: 30 };
const SERVICES = ["plumber", "electrician", "appliance_repair", "mason_painter", "carpenter"];
const place = (name: string) => `up_test_${name}`;
let store: FakeFirestore;
let now: Date;
let nextId = 0;

const db = () => store.asFirestore();
const get = (path: string) => store.docs.get(path) ?? {};
const later = (days: number) => (now = new Date(now.getTime() + days * DAY));

function send<Schema extends z.ZodType>(uid: string, options: SecureCallOptions<Schema>, payload: unknown) {
  return runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: {
        uid,
        phone: uid.startsWith("s_") ? null : "+919800000002",
        authTime: now.getTime() / 1000 - 60,
        hasSecondFactor: uid.startsWith("s_"),
      },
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
const plan = (changes: object) => send("s_boss", upsertPlanOptions, { reason: "Test", ...changes });
const turn = (isOn: boolean, trialDays = 0) =>
  send("s_boss", switchPlansOptions, { isOn, ...(isOn && { trialDays }), reason: "Test" });
const grant = (planId: string, days = 30, workerId = "w_one") =>
  send("s_boss", grantPlanOptions, { action: "grant", workerId, planId, days, reason: "Test" });
const end = () => send("s_boss", grantPlanOptions, { action: "end", workerId: "w_one", reason: "Test" });

function addWorker(uid: string, createdAt: Date, changes: object = {}) {
  store.docs.set(`users/${uid}`, { accountStatus: "active", displayName: "Ramesh", createdAt });
  store.docs.set(`workers/${uid}`, {
    ...newWorker(createdAt),
    displayName: "Ramesh Kumar",
    serviceIds: SERVICES.slice(0, 3),
    primaryServiceId: "plumber",
    experienceYears: 5,
    photoPath: "x",
    homeAreaId: place("town"),
    centroid: { latitude: 26.9, longitude: 84 },
    radiusKm: 20,
    photoCount: 12,
    verificationStatus: "approved",
    isListed: true,
    ...changes,
  });
  store.docs.set(`workers/${uid}/private/status`, newWorkerStatus(createdAt));
  for (let number = 1; number <= 12; number += 1) {
    store.docs.set(`workers/${uid}/portfolio/p${number}`, { sortOrder: number, status: "visible", path: "a", thumbPath: "b" });
  }
}
const visible = (uid = "w_one") =>
  [...store.docs]
    .filter(([path, photo]) => path.startsWith(`workers/${uid}/portfolio/`) && photo["status"] === "visible")
    .map(([path]) => path.split("/").at(-1));
const places = (uid = "w_one") => [
  ...new Set((get(`workers/${uid}`)["searchKeys"] as string[]).map((key) => key.split("|up_test_")[1])),
];

beforeEach(async () => {
  now = START;
  store = new FakeFirestore();
  store.docs.set("app_config/public", { catalogueVersion: `plans ${nextId}` });
  for (const id of SERVICES) store.docs.set(`services/${id}`, { isActive: true });
  for (const [name, km] of Object.entries(PLACES)) {
    store.docs.set(`service_areas/${place(name)}`, {
      type: "locality",
      isActive: true,
      zoneId: "up_test",
      name: { en: name, hi: name },
      centroid: { latitude: 26.9 + km / 111.2, longitude: 84 },
    });
  }
  store.docs.set("admin_users/s_boss", { role: "super_admin", status: "active", zoneIds: [], displayName: "Boss" });
  addWorker("w_one", new Date(START.getTime() - 60 * DAY));
  await syncAllWorkers(db(), now);
});

it("has the same rules as the app", () => {
  const { tiers, durations, graceDays, maxTrialDays, maxLimits, pilotLimits, freeLimits, analytics } = PLAN_RULES;
  expect({ tiers, durations, graceDays, maxTrialDays, maxLimits, pilotLimits, freeLimits, analytics }).toEqual(planRules);
});

it.each(rightsCases)("rights: $name", (example) => {
  const time = (value: string | null | undefined) => (value ? new Date(value) : null);
  const { plans, entitlement } = example;
  const rights = rightsOf(
    plans ? { plans: { ...plans, startedAt: time(plans.startedAt), trialUntil: time(plans.trialUntil) } } : {},
    { createdAt: time(example.workerCreatedAt) },
    entitlement
      ? { ...entitlement, validUntil: time(entitlement.validUntil), graceUntil: time(entitlement.graceUntil) }
      : undefined,
    new Date(example.now),
  );
  expect({ ...rights, until: rights.until?.toISOString() ?? null }).toEqual({
    ...example.expected,
    until: time(example.expected.until)?.toISOString() ?? null,
  });
});

describe("plan versions", () => {
  const starter = (changes: object = {}) => ({
    action: "save",
    planId: null,
    tier: "starter",
    durationDays: 30,
    pricePaise: 9900,
    name: { en: "Starter", hi: "स्टार्टर" },
    limits: RECOMMENDED[1].limits,
    ...changes,
  });

  it("puts the recommended plans on sale in one step, and changes only what differs", async () => {
    await plan(starter({ limits: { ...RECOMMENDED[1].limits, portfolio: 8 } }));
    await plan({ action: "activate", planId: "starter_30_v1" });
    const offered = () => (get("app_config/public")["plans"] as { offer: { id: string }[] }).offer.map(({ id }) => id);
    expect(offered()).toEqual(["starter_30_v1"]);
    const { planIds } = await plan({ action: "use_recommended" });
    expect(planIds).toEqual(["free_0_v1", "starter_30_v2", "starter_90_v1", "professional_30_v1", "professional_90_v1"]);
    expect(offered()).toEqual(planIds);
    expect(get("plans/starter_30_v1")).toMatchObject({ status: "retired" });
    expect(get("app_config/public")).toMatchObject({ plans: { freeLimits: { services: 1, portfolio: 1, radiusKm: 3 } } });
    expect(get("plans/professional_90_v1")).toMatchObject({ pricePaise: 53900, status: "active", limits: { services: 30, portfolio: 30, radiusKm: 500 } });
    expect(await plan({ action: "use_recommended" })).toEqual({ planIds: [] });
    await plan({ action: "retire", planId: "professional_90_v1" });
    expect(offered()).toEqual(["free_0_v1", "starter_30_v2", "starter_90_v1", "professional_30_v1"]);
  });

  it("changes drafts only, and a new price becomes a new version", async () => {
    await plan(starter());
    await plan(starter({ planId: "starter_30_v1", pricePaise: 10900 }));
    await plan({ action: "activate", planId: "starter_30_v1" });
    expect(await refusal(plan(starter({ planId: "starter_30_v1", pricePaise: 12900 })))).toBe("not-allowed-now status");
    const sold = get("plans/starter_30_v1");
    expect(await plan(starter({ pricePaise: 12900 }))).toEqual({ planIds: ["starter_30_v2"] });
    await plan({ action: "activate", planId: "starter_30_v2" });
    expect(get("plans/starter_30_v1")).toEqual({ ...sold, status: "retired" });
    expect(get("plans/starter_30_v2")).toMatchObject({ status: "active", pricePaise: 12900 });
    // A version that was replaced never comes back.
    expect(await refusal(plan({ action: "activate", planId: "starter_30_v1" }))).toBe("not-allowed-now status");
    expect(store.in("audit_logs").map(({ action }) => action)).toEqual([
      "plan.create",
      "plan.change_draft",
      "plan.activate",
      "plan.create",
      "plan.retire",
      "plan.activate",
    ]);
  });

  it("refuses impossible plans", async () => {
    const limits = RECOMMENDED[1].limits;
    for (const wrong of [
      { pricePaise: 0 },
      { pricePaise: 9950 },
      { durationDays: 0 },
      { durationDays: 60 },
      { limits: { ...limits, services: 31 } },
      { limits: { ...limits, radiusKm: 501 } },
      { limits: { ...limits, rankBoost: 11 } },
      { tier: "free", durationDays: 0 },
      { tier: "free", durationDays: 0, pricePaise: 0, limits: { ...limits, rankBoost: 1 } },
    ]) {
      expect(await refusal(plan(starter(wrong)))).toMatch(/^invalid-input/);
    }
    await plan({ action: "use_recommended" });
    expect(await refusal(plan({ action: "retire", planId: "free_0_v1" }))).toBe("not-allowed-now status");
  });
});

describe("the end of the pilot", () => {
  it("changes nothing until plans are switched on", async () => {
    expect(get("workers/w_one")).toMatchObject({ shownServiceIds: SERVICES.slice(0, 3), reachKm: 20, shownPhotos: 12 });
    expect(places()).toEqual(["town", "near", "middle", "far"]);
    expect(await refusal(turn(true))).toBe("not-allowed-now free");
    await plan({ action: "use_recommended" });
    expect(await refusal(grant("starter_30_v1"))).toBe("not-allowed-now plans");
  });

  it("keeps pilot workers in a trial, then hides without deleting", async () => {
    await plan({ action: "use_recommended" });
    await turn(true, 30);
    addWorker("w_two", new Date(now.getTime() + 1000));
    later(1);
    await syncAllWorkers(db(), now);
    expect(visible()).toHaveLength(12);
    expect(places("w_two")).toEqual(["town"]);

    later(28);
    expect(await endPlans(db(), now)).toEqual({ plans: 0, trial: false });
    later(1);
    expect(await endPlans(db(), now)).toEqual({ plans: 0, trial: true });
    expect(await endPlans(db(), now)).toEqual({ plans: 0, trial: false });
    expect(get("workers/w_one")).toMatchObject({
      serviceIds: SERVICES.slice(0, 3),
      radiusKm: 20,
      photoCount: 12,
      shownServiceIds: ["plumber"],
      reachKm: 3,
      shownPhotos: 1,
    });
    expect(visible()).toEqual(["p12"]);
    expect(places()).toEqual(["town"]);

    // Going back to the pilot shows everything again.
    await turn(false);
    expect(visible()).toHaveLength(12);
    expect(places()).toEqual(["town", "near", "middle", "far"]);
  });

  it("uses new free limits for everybody at once", async () => {
    await plan({ action: "use_recommended" });
    await turn(true);
    expect(visible()).toHaveLength(1);
    const free = { ...PLAN_RULES.freeLimits, portfolio: 5, services: 2 };
    await plan({ action: "save", planId: null, tier: "free", durationDays: 0, pricePaise: 0, name: { en: "Free", hi: "मुफ़्त" }, limits: free });
    expect(visible()).toHaveLength(1);
    await plan({ action: "activate", planId: "free_0_v2" });
    expect(visible()).toHaveLength(5);
    expect(get("workers/w_one")["shownServiceIds"]).toHaveLength(2);
  });
});

describe("with plans switched on", () => {
  beforeEach(async () => {
    await plan({ action: "use_recommended" });
    await plan({ action: "save", planId: null, tier: "business", durationDays: 30, pricePaise: 39900, name: { en: "Business", hi: "बिज़नेस" }, limits: { ...PLAN_RULES.maxLimits, analytics: "detailed" } });
    await plan({ action: "activate", planId: "business_30_v1" });
    await turn(true);
  });
  const services = (ids: string[]) => send("w_one", saveWorkerProfileOptions, { section: "services", serviceIds: ids });
  const radius = (radiusKm: number) =>
    send("w_one", saveWorkerProfileOptions, { section: "area", homeAreaId: place("town"), radiusKm });
  const files: PhotoFiles = { save: async () => undefined, remove: async () => undefined, hide: async () => undefined, show: async () => undefined };
  // Too small to be a photo, so "invalid-input image" means the limit was no problem.
  const photo = () =>
    refusal(send("w_one", saveWorkerPhotoOptions(files), { purpose: "portfolio", image: "a".repeat(400), serviceId: "plumber" }));

  it.each<[string | null, Limits]>([
    [null, PLAN_RULES.freeLimits],
    ["starter_30_v1", RECOMMENDED[1].limits],
    ["professional_30_v1", RECOMMENDED[2].limits],
    ["business_30_v1", { ...PLAN_RULES.maxLimits, analytics: "detailed" }],
  ])("holds every limit below, at and above its value: %s", async (planId, limits) => {
    if (planId) await grant(planId);
    const set = (changes: object) => store.docs.set("workers/w_one", { ...get("workers/w_one"), verificationStatus: "draft", ...changes });

    for (const count of [limits.services - 1, limits.services, limits.services + 1]) {
      if (count < 1 || count > SERVICES.length) continue;
      set({ serviceIds: [] });
      expect(await refusal(services(SERVICES.slice(0, count)))).toBe(count > limits.services ? "not-allowed-now serviceIds" : "none");
    }
    for (const km of [limits.radiusKm - 1, limits.radiusKm, limits.radiusKm + 1]) {
      set({ radiusKm: null });
      const expected = km > PLAN_RULES.maxLimits.radiusKm ? "invalid-input radiusKm" : km > limits.radiusKm ? "not-allowed-now radiusKm" : "none";
      expect(await refusal(radius(km))).toBe(expected);
    }
    for (const count of [limits.portfolio - 1, limits.portfolio, limits.portfolio + 1]) {
      set({ photoCount: count, serviceIds: ["plumber"] });
      expect(await photo()).toBe(count >= limits.portfolio ? "not-allowed-now photos" : "invalid-input image");
    }
    set({ verificationStatus: "approved", serviceIds: SERVICES, radiusKm: 35, photoCount: 12, shownPhotos: 0 });
    await syncAllWorkers(db(), now);
    expect(get("workers/w_one")).toMatchObject({
      shownServiceIds: SERVICES.slice(0, limits.services),
      reachKm: Math.min(35, limits.radiusKm),
      shownPhotos: Math.min(12, limits.portfolio),
    });
    expect(visible()).toHaveLength(Math.min(12, limits.portfolio));
    expect(places()).toEqual(Object.entries(PLACES).filter(([, km]) => km <= limits.radiusKm).map(([name]) => name));
  });

  it("lets a worker with too much keep or reduce it, and never add", async () => {
    store.docs.set("workers/w_one", { ...get("workers/w_one"), verificationStatus: "draft" });
    expect(await refusal(services(["electrician", "plumber"]))).toBe("none");
    expect(await refusal(services(["electrician", "carpenter"]))).toBe("not-allowed-now serviceIds");
    expect(await refusal(radius(20))).toBe("none");
    expect(await refusal(radius(8))).toBe("none");
    expect(await refusal(radius(9))).toBe("not-allowed-now radiusKm");
  });

  it("lets a worker fill in everything for the plan they chose, and shows it only after paying", async () => {
    store.docs.set("workers/w_one", { ...get("workers/w_one"), verificationStatus: "draft", serviceIds: [], radiusKm: null, photoCount: 1 });
    const choose = (tier: string) => send("w_one", saveWorkerProfileOptions, { section: "plan", tier });
    expect(await refusal(services(["plumber", "electrician"]))).toBe("not-allowed-now serviceIds");
    await choose("starter");
    expect(await refusal(services(["plumber", "electrician", "carpenter"]))).toBe("none");
    expect(await refusal(radius(12))).toBe("none");
    expect(await refusal(radius(13))).toBe("not-allowed-now radiusKm");
    expect(await photo()).toBe("invalid-input image");
    store.docs.set("workers/w_one", { ...get("workers/w_one"), verificationStatus: "approved" });
    await syncAllWorkers(db(), now);
    expect(get("workers/w_one")).toMatchObject({ shownServiceIds: ["plumber"], reachKm: 3 });
    await grant("starter_30_v1");
    expect(get("workers/w_one")).toMatchObject({ shownServiceIds: ["plumber", "electrician", "carpenter"], reachKm: 12 });
    await choose("free");
    await plan({ action: "retire", planId: "starter_30_v1" });
    await plan({ action: "retire", planId: "starter_90_v1" });
    expect(await refusal(choose("starter"))).toBe("not-allowed-now planId");
  });

  it("sends enquiries only for shown services, and a free worker still gets them", async () => {
    store.docs.set("users/c1", { accountStatus: "active", displayName: "Anita", createdAt: START });
    store.docs.set("users/c1/addresses/1", { line1: "House 4", landmark: "", areaId: place("town"), pincode: "274304", geo: null });
    const ask = (serviceId: string) =>
      refusal(
        send("c1", createEnquiryOptions, {
          workerId: "w_one",
          serviceId,
          description: "The kitchen tap is leaking.",
          photoIds: [],
          preferredDate: "2027-05-02",
          timeSlot: "evening",
          isUrgent: false,
          addressId: "1",
        }),
      );
    expect(await ask("electrician")).toBe("not-found");
    expect(await ask("plumber")).toBe("none");
    await grant("starter_30_v1");
    expect(await ask("electrician")).toBe("none");
  });

  it("gives a plan, adds days, replaces it and ends it by time", async () => {
    const score = Number(get("workers/w_one")["rankScore"]);
    await grant("professional_30_v1", 30);
    expect(get("workers/w_one")).toMatchObject({ shownPhotos: 12, reachKm: 20 });
    expect(Number(get("workers/w_one")["rankScore"]) - score).toBeCloseTo(8, 1);
    const first = String(get("workers/w_one/private/entitlement")["subscriptionId"]);
    later(10);
    await grant("professional_30_v1", 30);
    const entitlement = get("workers/w_one/private/entitlement");
    expect(entitlement["validUntil"]).toEqual(new Date(START.getTime() + 60 * DAY));
    expect(entitlement).toMatchObject({ source: "staff_grant", tier: "professional" });
    expect(get(`subscriptions/${first}`)).toMatchObject({ status: "replaced", replacedBy: entitlement["subscriptionId"] });
    expect(get(`subscriptions/${String(entitlement["subscriptionId"])}`)).toMatchObject({ paymentId: null, status: "active" });

    later(50);
    expect((await endPlans(db(), now)).plans).toBe(0);
    later(3);
    expect((await endPlans(db(), now)).plans).toBe(1);
    expect((await endPlans(db(), now)).plans).toBe(0);
    expect(get("workers/w_one")).toMatchObject({ shownPhotos: 1, reachKm: 3, photoCount: 12 });
    expect(store.in("users/w_one/notifications").map(({ type }) => type).sort()).toEqual(["plan_ended", "plan_started", "plan_started"]);
    expect(await refusal(end())).toBe("not-allowed-now planId");
  });

  it("keeps the bought limits when the plan changes later", async () => {
    await grant("starter_30_v1");
    await plan({ action: "save", planId: null, tier: "starter", durationDays: 30, pricePaise: 14900, name: { en: "Starter", hi: "स्टार्टर" }, limits: { ...RECOMMENDED[1].limits, portfolio: 4 } });
    await plan({ action: "activate", planId: "starter_30_v2" });
    await syncAllWorkers(db(), now);
    expect(get("workers/w_one")["shownPhotos"]).toBe(10);
    expect(await refusal(grant("starter_30_v1"))).toBe("not-found");
  });

  it("ends a gift at once, but never touches a paid plan", async () => {
    await grant("starter_30_v1");
    await end();
    expect(get("workers/w_one")["shownPhotos"]).toBe(1);
    await grant("starter_30_v1");
    store.docs.set("workers/w_one/private/entitlement", { ...get("workers/w_one/private/entitlement"), source: "payment" });
    expect(await refusal(end())).toBe("not-allowed-now source");
    expect(await refusal(grant("professional_30_v1"))).toBe("not-allowed-now source");
  });

  it("gives plans only to checked workers, and limits prepared profiles", async () => {
    store.docs.set("workers/w_one", { ...get("workers/w_one"), verificationStatus: "submitted" });
    expect(await refusal(grant("starter_30_v1"))).toBe("not-allowed-now notApproved");
    expect(await refusal(grant("starter_30_v1", 30, "nobody"))).toBe("not-found");
    const draft = (changes: object) =>
      refusal(
        send("s_boss", createAssistedDraftOptions, {
          action: "save",
          phone: "+919800000003",
          displayName: "Sunil",
          languages: ["hi"],
          whatsappPhone: null,
          serviceIds: ["plumber"],
          experienceYears: 8,
          visitChargePaise: null,
          startingPricePaise: null,
          about: "",
          homeAreaId: place("town"),
          radiusKm: 3,
          hasAgreed: true,
          ...changes,
        }),
      );
    expect(await draft({ radiusKm: 4 })).toBe("not-allowed-now radiusKm");
    expect(await draft({ serviceIds: ["plumber", "electrician"] })).toBe("not-allowed-now serviceIds");
    expect(await draft({})).toBe("none");
  });

  it("brings a hidden photo forward when a shown one is deleted", async () => {
    store.docs.delete("workers/w_one/portfolio/p12");
    store.docs.set("workers/w_one", { ...get("workers/w_one"), photoCount: 11 });
    await syncAllWorkers(db(), now);
    expect(visible()).toEqual(["p11"]);
  });
});
