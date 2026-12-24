import { readFileSync } from "node:fs";
import { join } from "node:path";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { GeoPoint, getFirestore, type Firestore } from "firebase-admin/firestore";
import { geohash } from "../catalogue/geohash.js";
import { DEFAULT_LIMITS } from "../core/settings.js";
import { prepareQueue } from "../workers/review_queue.js";
import { syncAllWorkers } from "../workers/worker_listing.js";

/** Staff logins for the local emulator only. They exist nowhere else. */
const LOCAL_PASSWORD = "kaammitra-local";

interface SeedItem {
  id: string;
  centroid?: { latitude: number; longitude: number };
}

/** The same lists that ship inside the app. */
function readSeed(name: string): SeedItem[] {
  const path = join(__dirname, "../../../apps/mobile/assets/seed", name);
  return JSON.parse(readFileSync(path, "utf8")) as SeedItem[];
}

/** Local workers that were sent before module M08 existed. */
async function fillReviewQueue(db: Firestore): Promise<void> {
  const { docs } = await db.collection("workers").where("verificationStatus", "==", "submitted").get();
  for (const { id, ref } of docs) {
    await db.runTransaction(async (tx) => {
      const worker = (await tx.get(ref)).data() ?? {};
      const status = (await tx.get(ref.collection("private").doc("status"))).data() ?? {};
      const saveQueue = await prepareQueue({ db, tx }, id, worker["homeAreaId"]);
      saveQueue(worker, status, new Date());
    });
  }
}

/** Fills the local emulator with invented data. It refuses to run elsewhere. */
async function seed(): Promise<void> {
  if (!process.env["FIRESTORE_EMULATOR_HOST"] || !process.env["FIREBASE_AUTH_EMULATOR_HOST"]) {
    throw new Error("Seeding works only on the Firebase emulator.");
  }
  initializeApp({ projectId: process.env["GCLOUD_PROJECT"] ?? "demo-kaammitra" });
  const db = getFirestore();
  if ((await db.doc("app_config/public").get()).exists) {
    await fillReviewQueue(db);
    // Local workers that were approved before module M09 existed.
    await syncAllWorkers(db, new Date());
    console.log("Your earlier local data is loaded. Add --fresh to start again.");
    return;
  }
  const now = new Date();
  const stamp = { createdAt: now, updatedAt: now, schemaVersion: 1 };
  const batch = db.batch();

  batch.set(db.doc("app_config/public"), {
    minVersion: "0.1.0",
    latestVersion: "0.1.0",
    maintenance: false,
    supportPhone: "+910000000000",
    catalogueVersion: 1,
    legalVersions: { privacy: 1, terms: 1 },
    features: { plansVisible: false, urgentFlag: true },
    ...stamp,
  });
  batch.set(db.doc("app_config/private"), {
    appCheckMode: "enforce",
    limits: Object.fromEntries(
      Object.entries(DEFAULT_LIMITS).map(([action, limit]) => [action, limit.max]),
    ),
    ...stamp,
  });

  const services = readSeed("services.json");
  for (const { id, ...service } of services) {
    batch.set(db.doc(`services/${id}`), { ...service, commonProblems: [], ...stamp });
  }
  const areas = readSeed("service_areas.json");
  for (const { id, centroid, ...area } of areas) {
    batch.set(db.doc(`service_areas/${id}`), {
      ...area,
      ...(centroid && {
        centroid: new GeoPoint(centroid.latitude, centroid.longitude),
        geohash: geohash(centroid.latitude, centroid.longitude),
      }),
      ...stamp,
    });
  }

  batch.set(db.doc("users/c_anita"), {
    phone: "+919800000001",
    displayName: "Anita Gupta",
    language: "hi",
    activeMode: "customer",
    accountStatus: "active",
    hasWorkerProfile: false,
    acceptedVersions: { privacy: 1, terms: 1 },
    ...stamp,
  });
  for (const role of ["moderator", "admin", "super_admin"]) {
    batch.set(db.doc(`admin_users/s_${role}`), {
      email: `${role}@example.com`,
      displayName: `Sample ${role}`,
      role,
      zoneIds: [],
      status: "active",
      mfaEnrolled: true,
      ...stamp,
    });
  }
  await batch.commit();
  for (const role of ["moderator", "admin", "super_admin"]) {
    await getAuth()
      .createUser({
        uid: `s_${role}`,
        email: `${role}@example.com`,
        displayName: `Sample ${role}`,
        emailVerified: true,
        password: LOCAL_PASSWORD,
      })
      .catch((error: unknown) => console.warn(String(error)));
  }
  console.log(`Emulator filled with ${services.length} services, ${areas.length} areas and sample accounts.`);
  console.log(`Admin portal: super_admin@example.com, admin@example.com or moderator@example.com, password ${LOCAL_PASSWORD}`);
}

seed().catch((error: unknown) => {
  console.error(error);
  process.exitCode = 1;
});
