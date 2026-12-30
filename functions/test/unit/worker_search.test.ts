import { readFileSync } from "node:fs";
import { beforeEach, describe, expect, it } from "vitest";
import areas from "../../../apps/mobile/assets/seed/service_areas.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type Caller } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { getWorkerContactOptions } from "../../src/workers/get_worker_contact.js";
import {
  distanceKm,
  loadPlaces,
  needsSync,
  rankScore,
  searchKeys,
  syncAllWorkers,
  type Place,
} from "../../src/workers/worker_listing.js";
import { newWorker, type WorkerData } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const NOW = new Date("2027-01-15T06:30:00.000Z");
const DAY = 24 * 60 * 60 * 1000;
const PADRAUNA = { latitude: 26.9008, longitude: 83.9738 };
const places: Place[] = [
  { id: "ramkola", latitude: 26.9, longitude: 83.84 },
  { id: "padrauna", ...PADRAUNA },
  { id: "far", latitude: 27.5, longitude: 84.5 },
];
/** As it is after syncWorker, when the plan hides nothing. */
const worker = (changes: Record<string, unknown> = {}) => {
  const saved = record(changes);
  return { ...saved, shownServiceIds: saved["serviceIds"], reachKm: saved["radiusKm"], shownPhotos: saved["photoCount"] };
};
const record = (changes: Record<string, unknown>): WorkerData => ({
  ...newWorker(NOW),
  displayName: "Ramesh Kumar",
  serviceIds: ["plumber", "electrician"],
  centroid: PADRAUNA,
  radiusKm: 5,
  isListed: true,
  verificationStatus: "approved",
  ...changes,
});

describe("search keys", () => {
  it("hold every service in every place within the radius", () => {
    expect(searchKeys(worker(), places)).toEqual(["any|padrauna", "plumber|padrauna", "electrician|padrauna"]);
    // Ramkola is 13.3 km away. The nearest place comes first.
    expect(searchKeys(worker({ radiusKm: 13 }), places)).toHaveLength(3);
    expect(searchKeys(worker({ radiusKm: 14, serviceIds: ["plumber"] }), places)).toEqual([
      "any|padrauna",
      "plumber|padrauna",
      "any|ramkola",
      "plumber|ramkola",
    ]);
  });

  it("are empty for everybody who is not listed", () => {
    expect(searchKeys(worker({ isListed: false }), places)).toEqual([]);
    expect(searchKeys(worker({ centroid: null }), places)).toEqual([]);
  });

  it("stay below the limit of a record", () => {
    const many = Array.from({ length: 2000 }, (_, i) => ({ id: `p${i}`, latitude: 26.9 + i / 1e5, longitude: 83.97 }));
    expect(searchKeys(worker({ serviceIds: ["a", "b", "c"] }), many)).toHaveLength(1500);
  });

  it("use the same distance as the app", () => {
    expect(distanceKm(PADRAUNA, places[0]!)).toBeCloseTo(13.27, 1);
  });
});

describe("the ranking", () => {
  const score = (changes: Record<string, unknown>) => rankScore(worker(changes), NOW);

  it("gives a new worker a fair start", () => {
    // 24 + 14 + 10.5 + 15 + 0
    expect(score({})).toBe(63.5);
  });

  it("rewards good reviews, but a single one changes little", () => {
    const one = score({ ratingAvg: 5, ratingCount: 1 });
    const many = score({ ratingAvg: 4.8, ratingCount: 40 });
    expect(one).toBeGreaterThan(score({}));
    expect(many).toBeGreaterThan(one);
    expect(score({ ratingAvg: 1, ratingCount: 40 })).toBeLessThan(score({}));
  });

  it("rewards a complete profile and activity", () => {
    expect(score({ about: "Taps", startingPricePaise: 15000, photoCount: 2 })).toBe(73.5);
    expect(score({ updatedAt: new Date(NOW.getTime() - 7 * DAY) })).toBe(63.5);
    expect(score({ updatedAt: new Date(NOW.getTime() - 90 * DAY) })).toBe(48.5);
  });

  it("stays between 0 and 100", () => {
    const best = { ratingAvg: 5, ratingCount: 1000, responseRate: 1, about: "x", startingPricePaise: 1, photoCount: 9 };
    expect(score(best)).toBeLessThanOrEqual(100);
    expect(score({ ratingAvg: 1, ratingCount: 1000, responseRate: 0, updatedAt: new Date(0) })).toBeGreaterThan(0);
  });
});

describe("keeping the search up to date", () => {
  let store: FakeFirestore;
  beforeEach(() => {
    store = new FakeFirestore();
    for (const { id, latitude, longitude } of places) {
      store.docs.set(`service_areas/${id}`, { type: "locality", isActive: true, centroid: { latitude, longitude } });
    }
    store.docs.set("workers/w_ramesh", worker());
    store.docs.set("workers/w_ramesh/private/contact", { phone: "+919800000002", whatsappPhone: "+919800000002" });
    store.docs.set("workers/w_draft", worker({ isListed: false }));
  });
  const saved = () => store.docs.get("workers/w_ramesh") ?? {};

  it("writes keys and ranking once, and never the number itself", async () => {
    expect(await syncAllWorkers(store.asFirestore(), NOW)).toBe(1);
    expect(saved()).toMatchObject({ rankScore: 63.5, hasWhatsapp: true, updatedAt: NOW });
    expect(saved()["searchKeys"]).toContain("plumber|padrauna");
    expect(JSON.stringify(saved())).not.toContain("+91");
    expect(await syncAllWorkers(store.asFirestore(), NOW)).toBe(0);
  });

  it("does not react to its own change", async () => {
    const before = saved();
    await syncAllWorkers(store.asFirestore(), NOW);
    expect(needsSync(before, saved())).toBe(false);
    expect(needsSync(before, { ...saved(), radiusKm: 10 })).toBe(true);
    expect(needsSync(undefined, saved())).toBe(true);
  });

  it("reads the places again only when the catalogue changed", async () => {
    store.docs.set("app_config/public", { catalogueVersion: 7 });
    expect(await loadPlaces(store.asFirestore())).toHaveLength(3);
    store.docs.delete("service_areas/far");
    expect(await loadPlaces(store.asFirestore())).toHaveLength(3);
    store.docs.set("app_config/public", { catalogueVersion: 8 });
    expect(await loadPlaces(store.asFirestore())).toHaveLength(2);
  });
});

it("finds a worker from Padrauna in the real list of places", () => {
  const real = areas.flatMap((area) =>
    area.type === "locality" && area.centroid ? [{ id: area.id, ...area.centroid }] : [],
  );
  const keys = searchKeys(worker({ centroid: real[0], radiusKm: 5 }), real);
  expect(keys).toContain(`plumber|${real[0]!.id}`);
});

describe("getWorkerContact", () => {
  let store: FakeFirestore;
  let now: Date;
  let nextId = 0;
  const contact = (workerId: string, channel = "call", caller: Partial<Caller> | null = {}) =>
    runSecureCall(
      getWorkerContactOptions,
      {
        data: { requestId: `request-id-number-${nextId++}`, payload: { workerId, channel } },
        caller: caller && { uid: "anita", phone: "+919800000001", authTime: 0, hasSecondFactor: false, ...caller },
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
      (error: unknown) => (error instanceof AppError ? error.code : String(error)),
    );

  beforeEach(() => {
    now = NOW;
    store = new FakeFirestore();
    store.docs.set("users/anita", { accountStatus: "active", createdAt: new Date(NOW.getTime() - 30 * DAY) });
    for (let i = 0; i < 20; i += 1) {
      store.docs.set(`workers/w_${i}`, { isListed: true, homeAreaId: "padrauna" });
      store.docs.set(`workers/w_${i}/private/contact`, { phone: "+919800000002", whatsappPhone: null });
    }
    store.docs.set("workers/w_hidden", { isListed: false });
  });

  it("gives the number and records the contact", async () => {
    const sample = JSON.parse(readFileSync("../packages/contracts/samples/get_worker_contact_response.json", "utf8"));
    expect(await contact("w_1")).toEqual(sample);
    await contact("w_1", "whatsapp");
    expect(store.in("worker_contacts")).toMatchObject([
      { customerId: "anita", workerId: "w_1", channels: ["call", "whatsapp"], count: 2 },
    ]);
    expect(JSON.stringify(store.in("worker_contacts"))).not.toContain("+91");
  });

  it("needs a login, and a worker who is listed", async () => {
    expect(await refusal(contact("w_1", "call", null))).toBe("sign-in-required");
    expect(await refusal(contact("w_hidden"))).toBe("not-found");
    expect(await refusal(contact("nobody"))).toBe("not-found");
    expect(await refusal(contact("anita"))).toBe("not-allowed-now");
    expect(store.in("worker_contacts")).toEqual([]);
  });

  it("allows 15 different workers a day, and the same one as often as needed", async () => {
    for (let i = 0; i < 15; i += 1) await contact(`w_${i}`);
    expect(await refusal(contact("w_15"))).toBe("too-many-requests");
    expect(await refusal(contact("w_3"))).toBe("none");
    now = new Date(NOW.getTime() + DAY);
    expect(await refusal(contact("w_15"))).toBe("none");
  });

  it("allows half of it on the first day of an account", async () => {
    store.docs.set("users/anita", { accountStatus: "active", createdAt: NOW });
    for (let i = 0; i < 8; i += 1) await contact(`w_${i}`);
    expect(await refusal(contact("w_9"))).toBe("too-many-requests");
  });
});
