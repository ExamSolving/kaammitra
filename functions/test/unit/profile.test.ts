import { beforeEach, describe, expect, it } from "vitest";
import consentSample from "../../../packages/contracts/samples/record_consent_request.json" with { type: "json" };
import profileSample from "../../../packages/contracts/samples/bootstrap_user_request.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { bootstrapUserOptions, recordConsentOptions } from "../../src/users/profile.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";
import type { z } from "zod";

const NOW = new Date("2027-01-15T06:30:00.000Z");
const PHONE = "+919800000001";
let store: FakeFirestore;
let nextId = 0;

function send<Schema extends z.ZodType>(
  options: SecureCallOptions<Schema>,
  payload: unknown,
  phone: string | null = PHONE,
) {
  return runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: { uid: "u1", phone, authTime: NOW.getTime() / 1000, hasSecondFactor: false },
      isAppVerified: true,
    },
    {
      db: store.asFirestore(),
      loadSettings: async () => readSettings(undefined),
      now: () => NOW,
      isEmulator: false,
      warn: () => undefined,
    },
  );
}
const refusal = (promise: Promise<unknown>) =>
  promise.then(
    () => "none",
    (error: unknown) => (error instanceof AppError ? error.code : String(error)),
  );
const profile = (changes: object = {}) => ({ ...profileSample.payload, ...changes });

beforeEach(() => {
  store = new FakeFirestore();
});

describe("bootstrapUser", () => {
  it("creates an active profile with the verified phone and both consents", async () => {
    expect(await send(bootstrapUserOptions, profile())).toEqual({ created: true });
    expect(store.docs.get("users/u1")).toMatchObject({
      phone: PHONE,
      displayName: "अनीता गुप्ता",
      accountStatus: "active",
      hasWorkerProfile: false,
      marketingOptIn: false,
      acceptedVersions: { privacy: 1, terms: 1 },
    });
    for (const id of ["privacy_1", "terms_1"]) {
      expect(store.docs.get(`users/u1/consents/${id}`)).toMatchObject({
        acceptedAt: NOW,
        language: "hi",
        isAdult: true,
      });
    }
  });

  it("keeps an existing profile unchanged", async () => {
    await send(bootstrapUserOptions, profile());
    const second = await send(bootstrapUserOptions, profile({ displayName: "Other Name" }));
    expect(second).toEqual({ created: false });
    expect(store.docs.get("users/u1")).toMatchObject({ displayName: "अनीता गुप्ता" });
  });

  it.each([
    ["accountStatus", { accountStatus: "active" }],
    ["phone", { phone: "+919999999999" }],
    ["hasWorkerProfile", { hasWorkerProfile: true }],
  ])("refuses to let the caller set %s", async (_field, extra) => {
    expect(await refusal(send(bootstrapUserOptions, profile(extra)))).toBe("invalid-input");
  });

  it.each(["A", "  ", "Call 9800000001", "www.example.com/x", "<b>Ram</b>", "R".repeat(61)])(
    "refuses the name %j",
    async (displayName) => {
      expect(await refusal(send(bootstrapUserOptions, profile({ displayName })))).toBe(
        "invalid-input",
      );
    },
  );

  it.each(["Ramesh Kumar", "Dr. A.P. Singh", "D'Souza", "मोहम्मद आरिफ़", "Anne-Marie"])(
    "accepts the name %s",
    async (displayName) => {
      expect(await refusal(send(bootstrapUserOptions, profile({ displayName })))).toBe("none");
    },
  );

  it("refuses people who do not confirm they are adults", async () => {
    expect(await refusal(send(bootstrapUserOptions, profile({ isAdult: false })))).toBe(
      "invalid-input",
    );
  });

  it("refuses a login without a phone number", async () => {
    expect(await refusal(send(bootstrapUserOptions, profile(), null))).toBe("permission-denied");
  });

  it("refuses consent to an old version", async () => {
    store.docs.set("app_config/public", { legalVersions: { privacy: 2, terms: 1 } });
    expect(await refusal(send(bootstrapUserOptions, profile()))).toBe("not-allowed-now");
    expect(store.docs.has("users/u1")).toBe(false);
  });
});

describe("recordConsent", () => {
  it("saves a new version and keeps the record of the old one", async () => {
    await send(bootstrapUserOptions, profile());
    store.docs.set("app_config/public", { legalVersions: { privacy: 2, terms: 1 } });
    const acceptedVersions = { privacy: 2, terms: 1 };
    await send(recordConsentOptions, { ...consentSample.payload, acceptedVersions });
    expect(store.docs.get("users/u1")).toMatchObject({ acceptedVersions });
    expect(store.docs.has("users/u1/consents/privacy_1")).toBe(true);
    expect(store.docs.has("users/u1/consents/privacy_2")).toBe(true);
  });

  it("needs a profile", async () => {
    expect(await refusal(send(recordConsentOptions, consentSample.payload))).toBe(
      "profile-required",
    );
  });
});
