import { readFileSync } from "node:fs";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  collection,
  collectionGroup,
  deleteDoc,
  doc,
  getDoc,
  GeoPoint,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from "firebase/firestore";
import { getBytes, listAll, ref, uploadString } from "firebase/storage";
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
    storage: { rules: readFileSync("../firebase/storage.rules", "utf8") },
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
    for (const role of ["moderator", "admin", "super_admin"]) {
      await setDoc(doc(db, `admin_users/${role}`), { role, status: "active", zoneIds: [] });
      await setDoc(doc(db, `audit_logs/by_${role}`), { actorId: role, at: new Date() });
    }
    await setDoc(doc(db, "admin_users/gone"), { role: "super_admin", status: "disabled" });
    await setDoc(doc(db, "admin_users/new"), { role: "super_admin", status: "invited" });
  });
});
afterAll(() => env.cleanup());

const guest = () => env.unauthenticatedContext().firestore();
const as = (uid: string) => env.authenticatedContext(uid).firestore();
/** A staff login with an authenticator app, some hours ago. */
function asStaff(uid: string, hours = 1) {
  const firebase = {
    sign_in_provider: "password" as const,
    identities: {},
    sign_in_second_factor: "totp",
  };
  const authTime = Math.floor(Date.now() / 1000) - hours * 3600;
  return env.authenticatedContext(uid, { auth_time: authTime, firebase }).firestore();
}

describe("app_config", () => {
  it("gives everyone the public settings only", async () => {
    await assertSucceeds(getDoc(doc(guest(), "app_config/public")));
    await assertFails(getDoc(doc(as("anita"), "app_config/private")));
    await assertFails(getDocs(collection(as("anita"), "app_config")));
    await assertFails(setDoc(doc(as("anita"), "app_config/public"), { maintenance: true }));
  });
});

describe("staff data", () => {
  it("gives staff records and private settings to Super Admins only", async () => {
    for (const path of ["admin_users/admin", "app_config/private"]) {
      await assertSucceeds(getDoc(doc(asStaff("super_admin"), path)));
      await assertFails(getDoc(doc(asStaff("admin"), path)));
      await assertFails(getDoc(doc(asStaff("moderator"), path)));
      await assertFails(getDoc(doc(as("anita"), path)));
      await assertFails(getDoc(doc(guest(), path)));
    }
    await assertSucceeds(getDocs(collection(asStaff("super_admin"), "admin_users")));
  });

  it("shows the whole audit log to admins, and moderators only their own actions", async () => {
    await assertSucceeds(getDocs(collection(asStaff("super_admin"), "audit_logs")));
    await assertSucceeds(getDocs(collection(asStaff("admin"), "audit_logs")));
    const log = collection(asStaff("moderator"), "audit_logs");
    await assertFails(getDocs(log));
    await assertSucceeds(getDocs(query(log, where("actorId", "==", "moderator"))));
    await assertFails(getDocs(query(log, where("actorId", "==", "admin"))));
  });

  it("refuses disabled and invited staff, old logins and logins without a second factor", async () => {
    await assertFails(getDocs(collection(asStaff("gone"), "audit_logs")));
    await assertFails(getDocs(collection(asStaff("new"), "audit_logs")));
    await assertFails(getDocs(collection(asStaff("super_admin", 13), "audit_logs")));
    const passwordOnly = env.authenticatedContext("super_admin", {
      auth_time: Math.floor(Date.now() / 1000),
    });
    await assertFails(getDocs(collection(passwordOnly.firestore(), "audit_logs")));
  });

  it("can never be changed from a browser, not even by a Super Admin", async () => {
    const db = asStaff("super_admin");
    await assertFails(updateDoc(doc(db, "admin_users/super_admin"), { role: "admin" }));
    await assertFails(setDoc(doc(db, "admin_users/friend"), { role: "admin", status: "active" }));
    await assertFails(setDoc(doc(db, "app_config/private"), { appCheckMode: "monitor" }));
    await assertFails(setDoc(doc(db, "services/new"), { isActive: true }));
    await assertFails(setDoc(doc(db, "audit_logs/new"), { actorId: "super_admin" }));
    await assertFails(deleteDoc(doc(db, "audit_logs/by_admin")));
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
    { displayName: "Call 9800000001" },
    { displayName: "A" },
    { displayName: "x".repeat(61) },
    { homeAreaId: "Padrauna!" },
    { defaultAddressId: "6" },
    { marketingOptIn: "yes" },
    { activeMode: "admin" },
  ])("refuses the change %j", async (change) => {
    await assertFails(
      updateDoc(doc(as("anita"), "users/anita"), { ...change, updatedAt: serverTimestamp() }),
    );
  });

  it.each([
    { displayName: "Anita Gupta" },
    { displayName: "अनीता गुप्ता" },
    { displayName: "क्\u200dषमा D'Souza" },
    { homeAreaId: "up_kushinagar_padrauna_padrauna_town" },
    { homeAreaId: null },
    { defaultAddressId: "1" },
    { marketingOptIn: true },
  ])("lets the owner save %j", async (change) => {
    await assertSucceeds(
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

describe("addresses", () => {
  const address = {
    label: "home",
    line1: "House 12, Tilak Nagar",
    landmark: "",
    areaId: "up_kushinagar_padrauna_padrauna_town",
    pincode: "274304",
    geo: null,
    updatedAt: serverTimestamp(),
    schemaVersion: 1,
  };
  const path = (slot: string, uid = "anita") => `users/${uid}/addresses/${slot}`;

  it("lets the owner add, read, change and delete five addresses, never a sixth", async () => {
    const db = as("anita");
    for (const slot of ["1", "2", "3", "4", "5"]) {
      await assertSucceeds(setDoc(doc(db, path(slot)), address));
    }
    await assertFails(setDoc(doc(db, path("6")), address));
    await assertFails(setDoc(doc(db, path("home")), address));
    await assertSucceeds(getDocs(collection(db, "users/anita/addresses")));
    await assertSucceeds(
      setDoc(doc(db, path("2")), { ...address, geo: new GeoPoint(26.9, 83.97) }),
    );
    await assertSucceeds(deleteDoc(doc(db, path("5"))));
  });

  it("saves an address and the choice of the main one together", async () => {
    const db = as("anita");
    const batch = writeBatch(db);
    batch.set(doc(db, path("1")), address);
    batch.update(doc(db, "users/anita"), { defaultAddressId: "1", updatedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());
  });

  it("is hidden from everybody else, staff included", async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), path("1")), address),
    );
    for (const db of [guest(), as("other"), asStaff("super_admin")]) {
      await assertFails(getDoc(doc(db, path("1"))));
      await assertFails(getDocs(collection(db, "users/anita/addresses")));
      await assertFails(setDoc(doc(db, path("2")), address));
      await assertFails(deleteDoc(doc(db, path("1"))));
    }
  });

  it("cannot be added by a blocked account", async () => {
    await assertFails(setDoc(doc(as("blocked"), path("1", "blocked")), address));
  });

  it.each([
    { label: "secret" },
    { line1: "" },
    { line1: "x".repeat(121) },
    { landmark: "x".repeat(81) },
    { landmark: null },
    { areaId: "somewhere" },
    { pincode: "27430" },
    { geo: "26.9,83.9" },
    { phone: "+919800000001" },
    { updatedAt: new Date(0) },
  ])("refuses the wrong value %j", async (change) => {
    await assertFails(setDoc(doc(as("anita"), path("1")), { ...address, ...change }));
  });
});

describe("workers", () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      for (const [id, isListed] of [["listed", true], ["draft", false]] as const) {
        await setDoc(doc(db, `workers/${id}`), { displayName: "Ramesh", isListed });
        for (const part of ["contact", "status", "verification"]) {
          await setDoc(doc(db, `workers/${id}/private/${part}`), { updatedAt: new Date() });
        }
        await setDoc(doc(db, `workers/${id}/portfolio/p1`), { status: "visible" });
        await setDoc(doc(db, `workers/${id}/portfolio/p2`), { status: "hidden" });
      }
    }),
  );

  it("shows everyone listed workers only", async () => {
    await assertSucceeds(getDoc(doc(guest(), "workers/listed")));
    await assertFails(getDoc(doc(guest(), "workers/draft")));
    await assertFails(getDoc(doc(as("anita"), "workers/draft")));
    const all = collection(guest(), "workers");
    await assertFails(getDocs(all));
    await assertSucceeds(getDocs(query(all, where("isListed", "==", true))));
  });

  it("shows a worker the own record, but not the notes of staff", async () => {
    await assertSucceeds(getDoc(doc(as("draft"), "workers/draft")));
    await assertSucceeds(getDoc(doc(as("new"), "workers/new")));
    await assertSucceeds(getDoc(doc(as("draft"), "workers/draft/private/contact")));
    await assertSucceeds(getDoc(doc(as("draft"), "workers/draft/private/status")));
    await assertFails(getDoc(doc(as("draft"), "workers/draft/private/verification")));
    await assertSucceeds(getDoc(doc(asStaff("moderator"), "workers/draft/private/verification")));
  });

  it("never shows a phone number to a guest or customer", async () => {
    await assertFails(getDoc(doc(guest(), "workers/listed/private/contact")));
    await assertFails(getDoc(doc(as("anita"), "workers/listed/private/contact")));
  });

  it("shows visible work photos of listed workers", async () => {
    await assertSucceeds(getDoc(doc(guest(), "workers/listed/portfolio/p1")));
    await assertFails(getDoc(doc(guest(), "workers/listed/portfolio/p2")));
    await assertFails(getDoc(doc(guest(), "workers/draft/portfolio/p1")));
    await assertSucceeds(getDocs(collection(as("draft"), "workers/draft/portfolio")));
  });

  it.each([
    { isListed: true },
    { verificationStatus: "approved" },
    { badges: ["verified"] },
    { rankScore: 100 },
    { ratingAvg: 5 },
    { displayName: "Other" },
  ])("refuses the change %j by the worker", async (change) => {
    await assertFails(updateDoc(doc(as("draft"), "workers/draft"), change));
    await assertFails(setDoc(doc(as("new"), "workers/new"), change));
  });
});

describe("notifications and devices", () => {
  const id = "0123456789abcdef0123456789abcdef";
  const device = () => ({
    token: "x".repeat(140),
    platform: "android",
    appVersion: "0.1.0",
    lastSeenAt: serverTimestamp(),
    schemaVersion: 1,
  });
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), "users/anita/notifications/n1"), { type: "x", readAt: null });
    }),
  );

  it("lets the owner read a message and only mark it as read or delete it", async () => {
    const path = "users/anita/notifications/n1";
    await assertSucceeds(getDocs(collection(as("anita"), "users/anita/notifications")));
    await assertFails(getDoc(doc(as("other"), path)));
    await assertFails(getDoc(doc(asStaff("super_admin"), path)));
    await assertFails(updateDoc(doc(as("anita"), path), { type: "y" }));
    await assertFails(updateDoc(doc(as("anita"), path), { readAt: new Date(0) }));
    await assertSucceeds(updateDoc(doc(as("anita"), path), { readAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as("anita"), "users/anita/notifications/n2"), { type: "x" }));
    await assertFails(deleteDoc(doc(as("other"), path)));
    await assertFails(deleteDoc(doc(asStaff("super_admin"), path)));
    await assertSucceeds(deleteDoc(doc(as("anita"), path)));
  });

  it("lets a phone register itself for its owner, and nobody read the address", async () => {
    const path = `users/anita/devices/${id}`;
    await assertSucceeds(setDoc(doc(as("anita"), path), device()));
    await assertSucceeds(setDoc(doc(as("anita"), path), device()));
    await assertFails(getDoc(doc(as("anita"), path)));
    await assertFails(setDoc(doc(as("other"), path), device()));
    await assertFails(setDoc(doc(as("anita"), "users/anita/devices/phone"), device()));
    await assertFails(setDoc(doc(as("anita"), path), { ...device(), token: "" }));
    await assertFails(setDoc(doc(as("anita"), path), { ...device(), extra: true }));
    await assertSucceeds(deleteDoc(doc(as("anita"), path)));
  });
});

describe("saved workers", () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, "workers/listed"), { isListed: true });
      await setDoc(doc(db, "workers/hidden"), { isListed: false });
      await setDoc(doc(db, "worker_contacts/anita_listed_2027-01-15"), { customerId: "anita" });
    }),
  );
  const saved = () => ({
    workerName: "Ramesh",
    serviceId: "plumber",
    addedAt: serverTimestamp(),
    schemaVersion: 1,
  });

  it("belong to the customer alone", async () => {
    const mine = doc(as("anita"), "users/anita/favourites/listed");
    await assertSucceeds(setDoc(mine, saved()));
    await assertSucceeds(getDocs(collection(as("anita"), "users/anita/favourites")));
    await assertFails(getDoc(doc(as("other"), "users/anita/favourites/listed")));
    await assertFails(getDoc(doc(asStaff("super_admin"), "users/anita/favourites/listed")));
    await assertSucceeds(deleteDoc(mine));
  });

  it("refuses hidden workers, extra fields and blocked accounts", async () => {
    await assertFails(setDoc(doc(as("anita"), "users/anita/favourites/hidden"), saved()));
    await assertFails(
      setDoc(doc(as("anita"), "users/anita/favourites/listed"), { ...saved(), phone: "+919800000002" }),
    );
    await assertFails(setDoc(doc(as("blocked"), "users/blocked/favourites/listed"), saved()));
  });

  it("never shows who contacted whom", async () => {
    const path = "worker_contacts/anita_listed_2027-01-15";
    await assertFails(getDoc(doc(as("anita"), path)));
    await assertFails(getDoc(doc(as("listed"), path)));
    await assertFails(getDoc(doc(guest(), path)));
  });

  it("lets a guest search, but only among listed workers", async () => {
    const byKey = where("searchKeys", "array-contains", "plumber|town");
    const all = collection(guest(), "workers");
    await assertSucceeds(getDocs(query(all, byKey, where("isListed", "==", true))));
    await assertFails(getDocs(query(all, byKey)));
  });
});

describe("work of staff on workers", () => {
  const phone = "+919800000003";
  const byPhone = (uid: string, number: string) =>
    env.authenticatedContext(uid, { phone_number: number }).firestore();
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, "worker_reviews/draft"), { kind: "new" });
      await setDoc(doc(db, `assisted_drafts/${phone}`), { phone, displayName: "Sunil" });
      await setDoc(doc(db, "workers/draft/private/contact"), { phone });
    }),
  );

  it("shows the queue to staff only, and nobody writes to it", async () => {
    await assertSucceeds(getDocs(collection(asStaff("moderator"), "worker_reviews")));
    await assertFails(getDoc(doc(as("draft"), "worker_reviews/draft")));
    await assertFails(setDoc(doc(asStaff("super_admin"), "worker_reviews/draft"), { kind: "appeal" }));
  });

  it("shows a prepared profile to staff and to the login with this number", async () => {
    const path = `assisted_drafts/${phone}`;
    await assertSucceeds(getDoc(doc(byPhone("sunil", phone), path)));
    await assertSucceeds(getDoc(doc(byPhone("anita", "+919800000001"), "assisted_drafts/+919800000001")));
    await assertFails(getDoc(doc(byPhone("anita", "+919800000001"), path)));
    await assertFails(getDoc(doc(as("anita"), path)));
    await assertFails(getDoc(doc(guest(), path)));
    await assertFails(getDocs(collection(byPhone("sunil", phone), "assisted_drafts")));
    await assertFails(updateDoc(doc(byPhone("sunil", phone), path), { displayName: "Other" }));
    await assertSucceeds(getDocs(collection(asStaff("moderator"), "assisted_drafts")));
  });

  it("lets only staff find a worker by phone number", async () => {
    const search = (db: ReturnType<typeof guest>) =>
      getDocs(query(collectionGroup(db, "private"), where("phone", "==", phone)));
    await assertSucceeds(search(asStaff("moderator")));
    await assertFails(search(as("anita")));
    await assertFails(search(guest()));
  });
});

describe("the live location", () => {
  const HOUR = 60 * 60 * 1000;
  const live = (changes: object = {}) => ({
    customerId: "anita",
    participants: ["anita", "ramesh"],
    geo: new GeoPoint(26.9, 83.97),
    updatedAt: serverTimestamp(),
    expireAt: new Date(Date.now() + 2 * HOUR),
    ...changes,
  });
  const path = (id: string) => `bookings/${id}/live/customer`;
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const booking = { customerId: "anita", workerId: "ramesh", participants: ["anita", "ramesh"] };
      await setDoc(doc(db, "bookings/l1"), { ...booking, status: "confirmed" });
      await setDoc(doc(db, "bookings/l2"), { ...booking, status: "completed" });
      await setDoc(doc(db, path("l2")), live({ expireAt: new Date(Date.now() - HOUR) }));
    });
  });

  it("goes from the customer to the worker of this job, and can move and end", async () => {
    const [anita, ramesh] = [doc(as("anita"), path("l1")), doc(as("ramesh"), path("l1"))];
    await assertSucceeds(getDoc(ramesh));
    const first = live();
    await assertSucceeds(setDoc(anita, first));
    await assertSucceeds(setDoc(anita, { ...first, geo: new GeoPoint(26.91, 83.97) }));
    await assertSucceeds(getDoc(ramesh));
    await assertFails(getDoc(doc(as("other"), path("l1"))));
    await assertFails(getDoc(doc(guest(), path("l1"))));
    await assertFails(setDoc(ramesh, first));
    await assertFails(deleteDoc(ramesh));
    await assertSucceeds(deleteDoc(anita));
  });

  it("cannot be shared longer, with others, or after the work", async () => {
    const anita = as("anita");
    await assertFails(setDoc(doc(anita, path("l1")), live({ expireAt: new Date(Date.now() + 5 * HOUR) })));
    await assertFails(setDoc(doc(anita, path("l1")), live({ participants: ["anita", "other"] })));
    await assertFails(setDoc(doc(anita, path("l1")), live({ note: "x" })));
    await assertFails(setDoc(doc(anita, path("l2")), live()));
    await assertFails(getDoc(doc(as("ramesh"), path("l2"))));
  });
});

describe("enquiries and bookings", () => {
  const job = { customerId: "anita", workerId: "ramesh", participants: ["anita", "ramesh"] };
  const hour = 60 * 60 * 1000;
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, "enquiries/e1"), { ...job, status: "pending" });
      await setDoc(doc(db, "enquiries/e1/customer_only/address"), { customerId: "anita", line1: "House 4" });
      await setDoc(doc(db, "bookings/e1"), { ...job, status: "confirmed" });
      await setDoc(doc(db, "bookings/e1/contact/details"), {
        ...job,
        visibleUntil: new Date(Date.now() + hour),
      });
      await setDoc(doc(db, "bookings/old/contact/details"), {
        ...job,
        visibleUntil: new Date(Date.now() - hour),
      });
    }),
  );
  const mine = (uid: string, field: string, value = uid) =>
    getDocs(query(collection(as(uid), "enquiries"), where(field, "==", value)));

  it("are read by the two people and staff, and written by nobody", async () => {
    for (const path of ["enquiries/e1", "bookings/e1"]) {
      await assertSucceeds(getDoc(doc(as("anita"), path)));
      await assertSucceeds(getDoc(doc(as("ramesh"), path)));
      await assertSucceeds(getDoc(doc(asStaff("moderator"), path)));
      await assertFails(getDoc(doc(as("other"), path)));
      await assertFails(getDoc(doc(guest(), path)));
      await assertFails(updateDoc(doc(as("ramesh"), path), { status: "accepted" }));
      await assertFails(updateDoc(doc(as("anita"), path), { status: "cancelled" }));
    }
  });

  it("can be listed only by one's own ID", async () => {
    await assertSucceeds(mine("anita", "customerId"));
    await assertSucceeds(mine("ramesh", "workerId"));
    await assertFails(mine("other", "customerId", "anita"));
    await assertFails(getDocs(collection(as("anita"), "enquiries")));
  });

  it("hide the address from the worker and staff before an answer", async () => {
    const path = "enquiries/e1/customer_only/address";
    await assertSucceeds(getDoc(doc(as("anita"), path)));
    await assertFails(getDoc(doc(as("ramesh"), path)));
    await assertFails(getDoc(doc(asStaff("super_admin"), path)));
    await assertFails(getDocs(collectionGroup(asStaff("super_admin"), "customer_only")));
  });

  it("show phone numbers to the two people, for a limited time", async () => {
    await assertSucceeds(getDoc(doc(as("anita"), "bookings/e1/contact/details")));
    await assertSucceeds(getDoc(doc(as("ramesh"), "bookings/e1/contact/details")));
    await assertFails(getDoc(doc(as("other"), "bookings/e1/contact/details")));
    await assertFails(getDoc(doc(as("anita"), "bookings/old/contact/details")));
  });
});

describe("reviews", () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const review = { workerId: "ramesh", customerId: "anita", rating: 5 };
      await setDoc(doc(context.firestore(), "reviews/r1"), { ...review, status: "published" });
      await setDoc(doc(context.firestore(), "reviews/r2"), { ...review, status: "held" });
    }),
  );
  const of = (db: ReturnType<typeof as>, ...more: ReturnType<typeof where>[]) =>
    getDocs(query(collection(db, "reviews"), where("workerId", "==", "ramesh"), ...more));

  it("are public when published", async () => {
    await assertSucceeds(getDoc(doc(guest(), "reviews/r1")));
    await assertSucceeds(of(guest(), where("status", "==", "published")));
    await assertFails(of(guest()));
  });

  it("are otherwise seen by the author and staff, not by the worker", async () => {
    await assertSucceeds(getDoc(doc(as("anita"), "reviews/r2")));
    await assertSucceeds(getDoc(doc(asStaff("moderator"), "reviews/r2")));
    await assertSucceeds(of(asStaff("moderator")));
    await assertFails(getDoc(doc(as("ramesh"), "reviews/r2")));
    await assertFails(getDoc(doc(guest(), "reviews/r2")));
  });

  it("are written by nobody", async () => {
    await assertFails(updateDoc(doc(as("anita"), "reviews/r1"), { rating: 1 }));
    await assertFails(deleteDoc(doc(as("ramesh"), "reviews/r1")));
    await assertFails(updateDoc(doc(asStaff("super_admin"), "reviews/r1"), { status: "removed" }));
  });
});

describe("reports, support and deletion", () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, "reports/r1"), { reporterId: "anita", reportedUserId: "ramesh", isClosed: false });
      await setDoc(doc(db, "support_tickets/t1"), { userId: "anita", isClosed: false });
      await setDoc(doc(db, "support_tickets/t1/messages/001"), { userId: "anita", isInternal: false });
      await setDoc(doc(db, "support_tickets/t1/messages/002"), { userId: "anita", isInternal: true });
      await setDoc(doc(db, "deletion_requests/anita"), { status: "pending" });
      await setDoc(doc(db, "users/anita/blocks/ramesh"), { otherUid: "ramesh" });
      await setDoc(doc(db, "restricted_phones/x"), { kind: "banned" });
    }),
  );
  const words = (db: ReturnType<typeof as>, ...more: ReturnType<typeof where>[]) =>
    getDocs(query(collection(db, "support_tickets/t1/messages"), ...more));

  it("show reports to staff only", async () => {
    await assertSucceeds(getDocs(query(collection(asStaff("moderator"), "reports"), where("isClosed", "==", false))));
    for (const uid of ["anita", "ramesh"]) {
      await assertFails(getDoc(doc(as(uid), "reports/r1")));
    }
    await assertFails(setDoc(doc(as("anita"), "reports/r2"), { reporterId: "anita" }));
  });

  it("show a question to its owner, without the notes of staff", async () => {
    const mine = as("anita");
    await assertSucceeds(getDocs(query(collection(mine, "support_tickets"), where("userId", "==", "anita"))));
    await assertFails(getDocs(collection(mine, "support_tickets")));
    const own = where("userId", "==", "anita");
    await assertSucceeds(words(mine, own, where("isInternal", "==", false)));
    await assertFails(words(mine, own));
    await assertFails(getDoc(doc(mine, "support_tickets/t1/messages/002")));
    await assertFails(getDoc(doc(as("ramesh"), "support_tickets/t1")));
    await assertSucceeds(words(asStaff("moderator")));
    await assertFails(updateDoc(doc(mine, "support_tickets/t1"), { isClosed: true }));
  });

  it("show the own deletion and the own blocks", async () => {
    await assertSucceeds(getDoc(doc(as("anita"), "deletion_requests/anita")));
    // Also before there is one.
    await assertSucceeds(getDoc(doc(as("ramesh"), "deletion_requests/ramesh")));
    await assertFails(getDoc(doc(as("ramesh"), "deletion_requests/anita")));
    await assertSucceeds(getDocs(collection(as("anita"), "users/anita/blocks")));
    await assertFails(getDoc(doc(as("ramesh"), "users/anita/blocks/ramesh")));
    await assertFails(deleteDoc(doc(as("anita"), "users/anita/blocks/ramesh")));
    await assertFails(getDocs(query(collectionGroup(as("ramesh"), "blocks"), where("otherUid", "==", "ramesh"))));
    await assertFails(getDoc(doc(asStaff("super_admin"), "restricted_phones/x")));
  });
});

describe("daily work of staff", () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), "stats/daily_2027-01-14_all"), { zoneId: "all" });
      await setDoc(doc(context.firestore(), "broadcasts/2027-01-14"), { status: "sent" });
      await setDoc(doc(context.firestore(), "users/anita/addresses/1"), { line1: "House 4" });
    }),
  );

  it("lets staff find customers, but not their addresses", async () => {
    const staff = asStaff("moderator");
    await assertSucceeds(getDocs(query(collection(staff, "users"), where("phone", "==", "+919800000001"))));
    await assertSucceeds(getDoc(doc(staff, "users/anita")));
    await assertFails(getDoc(doc(staff, "users/anita/addresses/1")));
    await assertFails(updateDoc(doc(asStaff("super_admin"), "users/anita"), { accountStatus: "suspended" }));
    await assertFails(getDocs(query(collection(as("other"), "users"), where("phone", "==", "+919800000001"))));
  });

  it("shows totals to staff and news to admins", async () => {
    await assertSucceeds(getDoc(doc(asStaff("moderator"), "stats/daily_2027-01-14_all")));
    await assertSucceeds(getDoc(doc(asStaff("admin"), "broadcasts/2027-01-14")));
    await assertFails(getDoc(doc(asStaff("moderator"), "broadcasts/2027-01-14")));
    for (const path of ["stats/daily_2027-01-14_all", "broadcasts/2027-01-14"]) {
      await assertFails(getDoc(doc(as("anita"), path)));
    }
  });
});

describe("plans", () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, "plans/starter_30_v1"), { status: "active", pricePaise: 9900 });
      await setDoc(doc(db, "plans/starter_30_v2"), { status: "draft", pricePaise: 12900 });
      await setDoc(doc(db, "subscriptions/grant_1"), { workerId: "ramesh", status: "active" });
      await setDoc(doc(db, "workers/ramesh/private/entitlement"), { tier: "starter" });
    }),
  );

  it("shows prices on sale to everybody, and drafts to staff only", async () => {
    await assertSucceeds(getDoc(doc(guest(), "plans/starter_30_v1")));
    await assertSucceeds(getDocs(query(collection(guest(), "plans"), where("status", "==", "active"))));
    await assertFails(getDoc(doc(as("ramesh"), "plans/starter_30_v2")));
    await assertFails(getDocs(collection(as("ramesh"), "plans")));
    await assertSucceeds(getDocs(collection(asStaff("moderator"), "plans")));
  });

  it("shows a plan to its worker and staff, and never lets anybody write it", async () => {
    await assertSucceeds(getDoc(doc(as("ramesh"), "workers/ramesh/private/entitlement")));
    await assertSucceeds(getDoc(doc(asStaff("moderator"), "workers/ramesh/private/entitlement")));
    await assertFails(getDoc(doc(as("anita"), "workers/ramesh/private/entitlement")));
    const own = query(collection(as("ramesh"), "subscriptions"), where("workerId", "==", "ramesh"));
    await assertSucceeds(getDocs(own));
    await assertFails(getDocs(collection(as("ramesh"), "subscriptions")));
    await assertFails(getDoc(doc(as("anita"), "subscriptions/grant_1")));
    await assertFails(getDoc(doc(asStaff("moderator"), "subscriptions/grant_1")));
    await assertSucceeds(getDoc(doc(asStaff("admin"), "subscriptions/grant_1")));
    for (const db of [guest(), as("ramesh"), asStaff("super_admin")]) {
      for (const path of ["plans/starter_30_v1", "subscriptions/grant_1", "workers/ramesh/private/entitlement"]) {
        await assertFails(setDoc(doc(db, path), { tier: "business", status: "active", workerId: "ramesh" }));
      }
      await assertFails(updateDoc(doc(db, "app_config/public"), { plans: { isOn: false } }));
    }
  });
});

describe("everything without a rule of its own", () => {
  // Counters, locks and what later modules bring, such as payments.
  const closed = [
    "request_keys/anita_1",
    "rate_limits/createEnquiry_anita_1",
    "enquiry_locks/anita_draft_plumber",
    "restricted_phones/1",
    "worker_contacts/anita_draft_1",
    "pay_links/1",
    "counters/receipt_2027_28",
    "refunds/1",
    "coupons/WELCOME",
    "webhook_events/1",
    "users/anita/wallet/1",
    "workers/draft/plans/1",
  ];

  it("is closed for guests, users and every role of staff", async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      for (const path of closed) {
        await setDoc(doc(context.firestore(), path), { customerId: "anita", userId: "anita" });
      }
    });
    for (const db of [guest(), as("anita"), asStaff("moderator"), asStaff("admin"), asStaff("super_admin")]) {
      for (const path of closed) {
        await assertFails(getDoc(doc(db, path)));
        await assertFails(setDoc(doc(db, path), { status: "paid" }));
        await assertFails(deleteDoc(doc(db, path)));
      }
      await assertFails(getDocs(collection(db, "refunds")));
    }
  });
});

describe("payments", () => {
  it("are read by the worker who paid and by admins, and written by nobody", async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), "payments/one"), { workerId: "ramesh", status: "created" });
      for (const path of ["payment_events/one", "payments/one/refunds/one", "reconciliation_runs/one"]) {
        await setDoc(doc(context.firestore(), path), { result: "paid" });
      }
    });
    await assertSucceeds(getDoc(doc(as("ramesh"), "payments/one")));
    await assertSucceeds(getDocs(query(collection(as("ramesh"), "payments"), where("workerId", "==", "ramesh"))));
    for (const db of [guest(), as("anita"), asStaff("moderator")]) {
      await assertFails(getDoc(doc(db, "payments/one")));
      await assertFails(getDoc(doc(db, "payment_events/one")));
      await assertFails(getDoc(doc(db, "payments/one/refunds/one")));
      await assertFails(getDoc(doc(db, "reconciliation_runs/one")));
      await assertFails(getDocs(collection(db, "payments")));
    }
    await assertFails(getDoc(doc(as("ramesh"), "payment_events/one")));
    await assertSucceeds(getDocs(collection(asStaff("admin"), "payments")));
    await assertFails(getDoc(doc(as("ramesh"), "payments/one/refunds/one")));
    for (const path of ["payment_events/one", "payments/one/refunds/one", "reconciliation_runs/one"]) {
      await assertSucceeds(getDoc(doc(asStaff("admin"), path)));
    }
    for (const db of [as("ramesh"), asStaff("admin"), asStaff("super_admin")]) {
      for (const path of ["payments/one", "payments/one/refunds/one", "payment_events/one", "reconciliation_runs/one"]) {
        await assertFails(setDoc(doc(db, path), { workerId: "ramesh", status: "captured" }));
        await assertFails(deleteDoc(doc(db, path)));
      }
    }
  });
});

describe("files", () => {
  const path = "workers/draft/profile/photo.jpg";

  it("can be opened by name, but not listed or uploaded", async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      await uploadString(ref(context.storage(), path), "picture");
    });
    const mine = env.authenticatedContext("draft").storage();
    await assertSucceeds(getBytes(ref(env.unauthenticatedContext().storage(), path)));
    await assertFails(listAll(ref(mine, "workers/draft/profile")));
    await assertFails(uploadString(ref(mine, "workers/draft/profile/new.jpg"), "picture"));
    await assertFails(uploadString(ref(mine, "uploads/draft/new.jpg"), "picture"));
  });

  it("cannot be opened during a suspension", async () => {
    const held = "held/draft/profile/photo.jpg";
    await env.withSecurityRulesDisabled(async (context) => {
      await uploadString(ref(context.storage(), held), "picture");
    });
    await assertFails(getBytes(ref(env.unauthenticatedContext().storage(), held)));
    await assertFails(getBytes(ref(env.authenticatedContext("draft").storage(), held)));
  });
});
