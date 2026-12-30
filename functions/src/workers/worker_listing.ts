import type { Firestore } from "firebase-admin/firestore";
import { configRef, entitlementRef, rightsOf, shownRadius, shownServices } from "../plans/rights.js";
import { toMillis, type WorkerData } from "./worker_record.js";

/** Stands for every service, so the home page needs one simple search. */
export const ANY_SERVICE = "any";
/** Keeps a worker's record small. The nearest places come first. */
const MAX_KEYS = 1500;
const DAY = 24 * 60 * 60 * 1000;

export interface Place {
  id: string;
  latitude: number;
  longitude: number;
}

/** The same formula as in the app, so both name the same places. */
export function distanceKm(
  a: { latitude: number; longitude: number },
  b: { latitude: number; longitude: number },
): number {
  const radians = (degrees: number) => (degrees * Math.PI) / 180;
  const h =
    Math.sin(radians(b.latitude - a.latitude) / 2) ** 2 +
    Math.cos(radians(a.latitude)) *
      Math.cos(radians(b.latitude)) *
      Math.sin(radians(b.longitude - a.longitude) / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}

/** One key for each shown service in each place that the worker reaches. */
export function searchKeys(worker: WorkerData, places: Place[]): string[] {
  const home = worker["centroid"] as Place | null | undefined;
  const radius = worker["reachKm"];
  if (worker["isListed"] !== true || !home || typeof radius !== "number") {
    return [];
  }
  const covered = places
    .map((place) => ({ id: place.id, km: distanceKm(home, place) }))
    .filter(({ km }) => km <= radius)
    .sort((a, b) => a.km - b.km || (a.id < b.id ? -1 : 1));
  const services = [ANY_SERVICE, ...((worker["shownServiceIds"] ?? []) as string[])];
  return covered
    .slice(0, Math.floor(MAX_KEYS / services.length))
    .flatMap(({ id }) => services.map((service) => `${service}|${id}`));
}

/**
 * 0 to 100, see docs/planning/SYSTEM_ARCHITECTURE.md section 6.3. What is not
 * known yet counts as average, so new workers can be found.
 */
export function rankScore(
  worker: WorkerData,
  now: Date,
  lastSeenAt?: unknown,
  /** From the plan, at most 10, so good work always counts far more. */
  boost = 0,
): number {
  const number = (field: string, fallback: number) =>
    typeof worker[field] === "number" ? worker[field] : fallback;

  // Five imagined reviews with 4 stars: one real review changes little.
  const count = number("ratingCount", 0);
  const rating = (number("ratingAvg", 0) * count + 4 * 5) / (count + 5) / 5;
  const response = number("responseRate", 0.7);
  // Finished work against late cancellations by the worker.
  const completion = number("completionRate", 0.7);
  // The phone reports each start of the app.
  const activeAt = Math.max(toMillis(worker["updatedAt"]), toMillis(lastSeenAt));
  const idleDays = Math.floor((now.getTime() - activeAt) / DAY);
  const activity = Math.min(1, Math.max(0, 1 - (idleDays - 7) / 53));
  const completeness =
    (worker["about"] ? 0.3 : 0) +
    (worker["startingPricePaise"] != null ? 0.3 : 0) +
    (number("shownPhotos", 0) >= 1 ? 0.4 : 0);

  const score = rating * 30 + response * 20 + completion * 15 + activity * 15 + completeness * 10 + boost;
  return Math.round(score * 10) / 10;
}

let cached: { version: unknown; places: Place[] } | undefined;

/** Every active locality. Read again only after staff changed the catalogue. */
export async function loadPlaces(db: Firestore): Promise<Place[]> {
  const version: unknown = (await db.doc("app_config/public").get()).data()?.["catalogueVersion"];
  if (!cached || version === undefined || cached.version !== version) {
    const { docs } = await db
      .collection("service_areas")
      .where("type", "==", "locality")
      .where("isActive", "==", true)
      .get();
    const places = docs.map((doc): Place => {
      const { latitude, longitude } = doc.data()["centroid"] as Place;
      return { id: doc.id, latitude, longitude };
    });
    cached = { version, places };
  }
  return cached.places;
}

/** Fields that only this file writes. Their change needs no further work. */
const DERIVED = ["shownServiceIds", "reachKm", "shownPhotos", "searchKeys", "rankScore", "hasWhatsapp"];

const withoutDerived = (worker: WorkerData | undefined): string =>
  JSON.stringify(
    Object.entries(worker ?? {})
      .filter(([field]) => !DERIVED.includes(field))
      .sort(([a], [b]) => (a < b ? -1 : 1)),
  );

/** False when the change came from `syncWorker` itself. */
export const needsSync = (before: WorkerData | undefined, after: WorkerData): boolean =>
  withoutDerived(before) !== withoutDerived(after);

/** Brings the search data of one worker up to date. Safe to repeat. */
export async function syncWorker(
  db: Firestore,
  workerId: string,
  places: Place[],
  now: Date,
): Promise<boolean> {
  const ref = db.doc(`workers/${workerId}`);
  return db.runTransaction(async (tx) => {
    const worker = (await tx.get(ref)).data();
    const contact = (await tx.get(db.doc(`workers/${workerId}/private/contact`))).data();
    if (!worker) {
      return false;
    }
    const devices = await tx.get(
      db.collection(`users/${workerId}/devices`).orderBy("lastSeenAt", "desc").limit(1),
    );
    const config = (await tx.get(configRef(db))).data();
    const entitlement = (await tx.get(entitlementRef(db, workerId))).data();
    const { limits } = rightsOf(config, worker, entitlement, now);

    const count = typeof worker["photoCount"] === "number" ? worker["photoCount"] : 0;
    const shownPhotos = Math.min(count, limits.portfolio);
    // Photos are read only when some are hidden or have to be.
    const photos =
      count > limits.portfolio || Number(worker["shownPhotos"] ?? count) < count
        ? (await tx.get(db.collection(`workers/${workerId}/portfolio`).orderBy("sortOrder", "desc"))).docs
        : [];
    const shown = {
      shownServiceIds: shownServices(worker, limits),
      reachKm: shownRadius(worker, limits),
      shownPhotos,
    };
    const next: WorkerData = {
      ...shown,
      searchKeys: searchKeys({ ...worker, ...shown }, places),
      rankScore: rankScore({ ...worker, ...shown }, now, devices.docs[0]?.data()["lastSeenAt"], limits.rankBoost),
      // Whether, never which number.
      hasWhatsapp: typeof contact?.["whatsappPhone"] === "string",
    };
    // The newest photos stay. Hidden ones come back with a larger plan.
    photos.forEach((photo, index) => {
      const status = index < limits.portfolio ? "visible" : "hidden";
      if (photo.data()["status"] !== status) {
        tx.update(db.doc(`workers/${workerId}/portfolio/${photo.id}`), { status });
      }
    });
    if (DERIVED.every((field) => JSON.stringify(worker[field]) === JSON.stringify(next[field]))) {
      return false;
    }
    // updatedAt stays: it says when the worker was active.
    tx.update(ref, next);
    return true;
  });
}

const AT_ONCE = 20;

/** After a change of places, and every night for the ranking. */
export async function syncAllWorkers(db: Firestore, now: Date): Promise<number> {
  const places = await loadPlaces(db);
  const { docs } = await db.collection("workers").where("isListed", "==", true).select().get();
  let changed = 0;
  for (let start = 0; start < docs.length; start += AT_ONCE) {
    const results = await Promise.all(
      docs.slice(start, start + AT_ONCE).map(({ id }) => syncWorker(db, id, places, now)),
    );
    changed += results.filter(Boolean).length;
  }
  return changed;
}
