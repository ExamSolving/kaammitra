import { readFileSync } from "node:fs";
import {
  assertFails,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { doc, getDoc, setDoc } from "firebase/firestore";
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { z } from "zod";
import { runSecureCall, type UserCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";

const projectId = "demo-kaammitra";
if (!process.env["FIRESTORE_EMULATOR_HOST"]) {
  throw new Error("Start these tests with scripts/test_backend.sh");
}

let rules: RulesTestEnvironment;
const db = getFirestore(initializeApp({ projectId }));

beforeAll(async () => {
  rules = await initializeTestEnvironment({
    projectId,
    firestore: { rules: readFileSync("../firebase/firestore.rules", "utf8") },
  });
});
beforeEach(() => rules.clearFirestore());
afterAll(async () => {
  await rules.cleanup();
  await db.terminate();
});

describe("security rules", () => {
  const paths = [
    "rate_limits/x",
    "request_keys/x",
    "audit_logs/x",
    "admin_users/u1",
    "app_config/private",
    "users/u1/notifications/x",
  ];

  it.each(paths)("closes %s to guests and signed-in people", async (path) => {
    for (const person of [rules.unauthenticatedContext(), rules.authenticatedContext("u1")]) {
      const ref = doc(person.firestore(), path);
      await assertFails(getDoc(ref));
      await assertFails(setDoc(ref, { role: "super_admin" }));
    }
  });
});

describe("parallel requests on a real database", () => {
  const input = z.strictObject({});
  const options: UserCallOptions<typeof input> = {
    name: "increase",
    access: "user",
    input,
    rateLimit: "coreCheck",
    handler: async ({ tx, db: database }) => {
      const ref = database.doc("test/counter");
      const value = ((await tx.get(ref)).data()?.["value"] as number | undefined) ?? 0;
      tx.set(ref, { value: value + 1 });
      return { value: value + 1 };
    },
  };
  const send = (requestId: string, max = 30) =>
    runSecureCall(
      options,
      {
        data: { requestId, payload: {} },
        caller: { uid: "u1", phone: null, authTime: Date.now() / 1000, hasSecondFactor: false },
        isAppVerified: true,
      },
      {
        db,
        loadSettings: async () => readSettings({ limits: { coreCheck: max } }),
        now: () => new Date(),
        isEmulator: true,
        warn: () => undefined,
      },
    );

  beforeEach(() => db.doc("users/u1").set({ accountStatus: "active" }));

  it("does the work once when the same request arrives 5 times together", async () => {
    const id = "same-request-id-0001";
    const results = await Promise.all(Array.from({ length: 5 }, () => send(id)));
    expect(results).toEqual(Array.from({ length: 5 }, () => ({ value: 1 })));
    expect((await db.doc("test/counter").get()).data()).toEqual({ value: 1 });
  });

  it("never passes the limit when different requests arrive together", async () => {
    const results = await Promise.allSettled(
      Array.from({ length: 6 }, (_, i) => send(`different-request-${i}`, 3)),
    );
    expect(results.filter((r) => r.status === "fulfilled")).toHaveLength(3);
    expect((await db.doc("test/counter").get()).data()).toEqual({ value: 3 });
  });
});
