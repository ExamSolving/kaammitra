import { readFileSync } from "node:fs";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  updateDoc,
} from "firebase/firestore";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";

let env: RulesTestEnvironment;
const user = {
  phone: "+919800000001",
  displayName: "Anita",
  language: "hi",
  activeMode: "customer",
  accountStatus: "active",
  hasWorkerProfile: false,
  acceptedVersions: { privacy: 1, terms: 1 },
};

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-kaammitra-rules",
    firestore: { rules: readFileSync("../firebase/firestore.rules", "utf8") },
  });
});
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/anita"), user);
    await setDoc(doc(db, "users/blocked"), { ...user, accountStatus: "suspended" });
    await setDoc(doc(db, "users/anita/consents/privacy_1"), { version: 1 });
    await setDoc(doc(db, "app_config/public"), { maintenance: false });
    await setDoc(doc(db, "app_config/private"), { appCheckMode: "enforce" });
  });
});
afterAll(() => env.cleanup());

const guest = () => env.unauthenticatedContext().firestore();
const as = (uid: string) => env.authenticatedContext(uid).firestore();

describe("app_config", () => {
  it("gives everyone the public settings only", async () => {
    await assertSucceeds(getDoc(doc(guest(), "app_config/public")));
    await assertFails(getDoc(doc(as("anita"), "app_config/private")));
    await assertFails(getDocs(collection(as("anita"), "app_config")));
    await assertFails(setDoc(doc(as("anita"), "app_config/public"), { maintenance: true }));
  });
});

describe("catalogue", () => {
  it.each(["services", "service_areas"])("lets everyone read %s and nobody write", async (name) => {
    await assertSucceeds(getDocs(collection(guest(), name)));
    await assertFails(setDoc(doc(guest(), `${name}/new`), { isActive: true }));
    await assertFails(setDoc(doc(as("anita"), `${name}/new`), { isActive: true }));
  });
});

describe("users", () => {
  it("can be read only by the owner", async () => {
    await assertSucceeds(getDoc(doc(as("anita"), "users/anita")));
    await assertFails(getDoc(doc(as("other"), "users/anita")));
    await assertFails(getDoc(doc(guest(), "users/anita")));
    await assertFails(getDocs(collection(as("anita"), "users")));
  });

  it("lets a new login see that it has no profile yet", async () => {
    await assertSucceeds(getDoc(doc(as("new"), "users/new")));
  });

  it("cannot be created or deleted by an app", async () => {
    await assertFails(setDoc(doc(as("new"), "users/new"), user));
    await assertFails(deleteDoc(doc(as("anita"), "users/anita")));
  });

  it("lets the owner change language and mode", async () => {
    await assertSucceeds(
      updateDoc(doc(as("anita"), "users/anita"), {
        language: "en",
        activeMode: "worker",
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it.each([
    { accountStatus: "banned" },
    { hasWorkerProfile: true },
    { phone: "+919999999999" },
    { acceptedVersions: { privacy: 9, terms: 9 } },
    { role: "super_admin" },
    { language: "xx" },
    { activeMode: "admin" },
  ])("refuses the change %j", async (change) => {
    await assertFails(
      updateDoc(doc(as("anita"), "users/anita"), { ...change, updatedAt: serverTimestamp() }),
    );
  });

  it("refuses changes by others and by blocked accounts", async () => {
    const change = { language: "en", updatedAt: serverTimestamp() };
    await assertFails(updateDoc(doc(as("other"), "users/anita"), change));
    await assertFails(updateDoc(doc(as("blocked"), "users/blocked"), change));
  });

  it("shows consents to the owner and lets nobody change them", async () => {
    const path = "users/anita/consents/privacy_1";
    await assertSucceeds(getDoc(doc(as("anita"), path)));
    await assertFails(getDoc(doc(as("other"), path)));
    await assertFails(setDoc(doc(as("anita"), path), { version: 2 }));
  });
});
