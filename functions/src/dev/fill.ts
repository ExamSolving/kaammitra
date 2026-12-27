import { initializeApp } from "firebase-admin/app";
import { FieldPath, GeoPoint, getFirestore, type Firestore } from "firebase-admin/firestore";
import { changeTotals, type Stars } from "../reviews/rating_totals.js";
import { loadPlaces, rankScore, searchKeys } from "../workers/worker_listing.js";
import { newWorker, newWorkerStatus, type WorkerData } from "../workers/worker_record.js";

/**
 * Many invented workers in the local database, to see lists, search and speed
 * as in a busy town. Everything starts with "demo_", so it can go away again.
 */
const PREFIX = "demo_";
const FIRST = ["रमेश", "सुरेश", "अजय", "विनोद", "Salim", "Rajesh", "Manoj", "संतोष", "Imran", "दीपक", "Sunita", "राजू"];
const LAST = ["कुमार", "यादव", "Prasad", "गुप्ता", "Ansari", "सिंह", "Kushwaha", "मौर्य", "Sharma"];
const COMMENTS = ["समय पर आए और अच्छा काम किया।", "Good work, fair price.", null, "काम ठीक है।", null];
const DAY = 24 * 60 * 60 * 1000;

/** The same numbers at every run, so two speed tests can be compared. */
function dice(seed: number): (below: number) => number {
  let state = seed;
  return (below) => {
    state = (state * 48271) % 2147483647;
    return state % below;
  };
}

export async function fillWorkers(db: Firestore, count: number, now: Date): Promise<number> {
  const places = await loadPlaces(db);
  const services = (await db.collection("services").get()).docs.map(({ id }) => id);
  if (places.length === 0 || services.length === 0) {
    throw new Error("Services and places are missing. Start with: bash scripts/dev.sh");
  }
  const pick = dice(20270115);
  for (let start = 0; start < count; start += 40) {
    const batch = db.batch();
    for (let number = start; number < Math.min(start + 40, count); number += 1) {
      const id = `${PREFIX}w_${String(number).padStart(4, "0")}`;
      const name = `${FIRST[pick(FIRST.length)]} ${LAST[pick(LAST.length)]}`;
      const place = places[pick(places.length)]!;
      const area = (await db.doc(`service_areas/${place.id}`).get()).data() ?? {};
      const serviceId = services[pick(services.length)]!;
      const createdAt = new Date(now.getTime() - (1 + pick(300)) * DAY);

      let totals: WorkerData = changeTotals({}, { remove: null, add: null });
      const reviews = pick(3) === 0 ? 0 : pick(6);
      for (let review = 0; review < reviews; review += 1) {
        const rating = (pick(5) === 0 ? 2 + pick(2) : 4 + pick(2)) as Stars;
        totals = changeTotals(totals, { remove: null, add: rating });
        const at = new Date(now.getTime() - pick(90) * DAY);
        batch.set(db.doc(`reviews/${id}_${review}`), {
          workerId: id,
          customerId: `${PREFIX}customer`,
          serviceId,
          zoneId: area["zoneId"] ?? null,
          customerFirstName: FIRST[pick(FIRST.length)],
          workerName: name,
          rating,
          tags: [],
          comment: COMMENTS[pick(COMMENTS.length)],
          reply: null,
          replyRemoved: false,
          status: "published",
          heldFor: null,
          removeReason: null,
          editableUntil: at,
          isEdited: false,
          createdAt: at,
          updatedAt: at,
          schemaVersion: 1,
        });
      }

      const worker: WorkerData = {
        ...newWorker(createdAt),
        ...totals,
        displayName: name,
        about: pick(2) === 0 ? "घर पर आकर काम करते हैं।" : "",
        serviceIds: [serviceId],
        primaryServiceId: serviceId,
        experienceYears: 1 + pick(25),
        languages: ["hi"],
        visitChargePaise: pick(2) === 0 ? null : 5000 + pick(5) * 2500,
        homeAreaId: place.id,
        homeAreaName: area["name"] ?? null,
        centroid: new GeoPoint(place.latitude, place.longitude),
        radiusKm: [3, 5, 10, 15][pick(4)],
        availability: pick(6) === 0 ? "busy" : "available",
        verificationStatus: "approved",
        isListed: true,
        badges: ["verified"],
        completedJobs: reviews + pick(20),
        updatedAt: new Date(now.getTime() - pick(30) * DAY),
      };
      worker["searchKeys"] = searchKeys(worker, places);
      worker["rankScore"] = rankScore(worker, now);
      batch.set(db.doc(`workers/${id}`), worker);
      batch.set(db.doc(`workers/${id}/private/status`), newWorkerStatus(createdAt));
      batch.set(db.doc(`workers/${id}/private/contact`), {
        phone: "+910000000000",
        whatsappPhone: null,
        updatedAt: createdAt,
        schemaVersion: 1,
      });
    }
    await batch.commit();
  }
  return count;
}

async function removeAll(db: Firestore): Promise<number> {
  let removed = 0;
  for (const name of ["reviews", "workers"]) {
    const { docs } = await db
      .collection(name)
      .orderBy(FieldPath.documentId())
      // Not the people of flow.ts.
      .startAt(`${PREFIX}w_`)
      .endBefore(`${PREFIX}w_~`)
      .select()
      .get();
    for (const { ref } of docs) {
      await db.recursiveDelete(ref);
    }
    removed += docs.length;
  }
  return removed;
}

async function run(): Promise<void> {
  if (!process.env["FIRESTORE_EMULATOR_HOST"]) {
    throw new Error("This works only on the Firebase emulator. Use: bash scripts/fill_sample.sh");
  }
  initializeApp({ projectId: process.env["GCLOUD_PROJECT"] ?? "demo-kaammitra" });
  const db = getFirestore();
  const wish = process.argv[2] ?? "300";
  if (wish === "--remove") {
    console.log(`Removed ${await removeAll(db)} invented workers and reviews.`);
    return;
  }
  const count = Number(wish);
  if (!Number.isInteger(count) || count < 1 || count > 3000) {
    throw new Error("Give a number from 1 to 3000.");
  }
  console.log(`Added ${await fillWorkers(db, count, new Date())} invented workers.`);
}

if (require.main === module) {
  run().catch((error: unknown) => {
    console.error(String(error));
    process.exitCode = 1;
  });
}
