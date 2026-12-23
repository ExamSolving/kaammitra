import { readFileSync } from "node:fs";
import { join } from "node:path";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { DEFAULT_LIMITS } from "../core/settings.js";

/** Fills the local emulator with invented data. It refuses to run elsewhere. */
async function seed(): Promise<void> {
  if (!process.env["FIRESTORE_EMULATOR_HOST"]) {
    throw new Error("Seeding works only on the Firebase emulator.");
  }
  initializeApp({ projectId: process.env["GCLOUD_PROJECT"] ?? "demo-kaammitra" });
  const db = getFirestore();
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

  const catalogue = join(__dirname, "../../../apps/mobile/assets/seed/services.json");
  const services = JSON.parse(readFileSync(catalogue, "utf8")) as { id: string }[];
  for (const { id, ...service } of services) {
    batch.set(db.doc(`services/${id}`), { ...service, commonProblems: [], ...stamp });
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
  console.log(`Emulator filled with ${services.length} services and sample accounts.`);
}

seed().catch((error: unknown) => {
  console.error(error);
  process.exitCode = 1;
});
