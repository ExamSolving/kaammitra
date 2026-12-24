import { describe, expect, it } from "vitest";
import errorCodes from "../../../packages/contracts/error_codes.json" with { type: "json" };
import limits from "../../../packages/contracts/default_limits.json" with { type: "json" };
import request from "../../../packages/contracts/samples/core_check_request.json" with { type: "json" };
import response from "../../../packages/contracts/samples/core_check_response.json" with { type: "json" };
import permissions from "../../../packages/contracts/staff_permissions.json" with { type: "json" };
import { maskPrivate } from "../../src/core/audit.js";
import { AppError, ERROR_CODES, toHttpsError } from "../../src/core/errors.js";
import { rateWindow } from "../../src/core/rate_limit.js";
import { runSecureCall } from "../../src/core/secure_call.js";
import { DEFAULT_LIMITS, readSettings, settingsLoader } from "../../src/core/settings.js";
import { coversZone, hasPermission, LOWEST_ROLE } from "../../src/core/staff.js";
import { coreCheckOptions } from "../../src/dev/core_check.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

describe("contracts shared with the apps", () => {
  it("has the same error codes", () => {
    expect(ERROR_CODES).toEqual(errorCodes);
  });

  it("has the same staff permissions and limits", () => {
    expect(LOWEST_ROLE).toEqual(permissions);
    expect(DEFAULT_LIMITS).toEqual(limits);
  });

  it("accepts the sample request and gives the sample response", async () => {
    const store = new FakeFirestore();
    store.docs.set("users/u1", { accountStatus: "active" });
    const now = new Date(response.serverTime);
    const result = await runSecureCall(
      coreCheckOptions,
      {
        data: request,
        caller: { uid: "u1", phone: null, authTime: now.getTime() / 1000, hasSecondFactor: false },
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
    expect(result).toEqual(response);
  });
});

describe("errors", () => {
  it("hides internal messages from callers", () => {
    const error = toHttpsError(new Error("password=1234"));
    expect(error.code).toBe("internal");
    expect(JSON.stringify(error) + error.message).not.toContain("1234");
  });

  it("sends the code and details of an expected refusal", () => {
    const error = toHttpsError(new AppError("invalid-input", { fields: ["name"] }));
    expect(error.code).toBe("invalid-argument");
    expect(error.details).toEqual({ code: "invalid-input", fields: ["name"] });
  });
});

describe("permissions", () => {
  it.each([
    ["moderator", "workers.review", true],
    ["moderator", "payments.view", false],
    ["moderator", "catalogue.edit", false],
    ["admin", "payments.refund", true],
    ["admin", "plans.edit", false],
    ["admin", "staff.manage", false],
    ["super_admin", "staff.manage", true],
    ["super_admin", "workers.ban", true],
  ] as const)("%s with %s: %s", (role, permission, expected) => {
    expect(hasPermission(role, permission)).toBe(expected);
  });

  it("limits staff to their zones", () => {
    const staff = { uid: "s", displayName: "S", role: "moderator" as const, status: "active" as const };
    expect(coversZone({ ...staff, zoneIds: [] }, "a")).toBe(true);
    expect(coversZone({ ...staff, zoneIds: ["b"] }, "a")).toBe(false);
  });
});

describe("rate windows", () => {
  it("starts a new day at midnight in India", () => {
    const before = rateWindow("day", new Date("2027-01-15T18:29:59Z"));
    const after = rateWindow("day", new Date("2027-01-15T18:30:00Z"));
    expect([before.key, after.key]).toEqual(["2027-01-15", "2027-01-16"]);
    expect(before.endsAt.toISOString()).toBe("2027-01-15T18:30:00.000Z");
  });

  it("counts clock hours in India", () => {
    const window = rateWindow("hour", new Date("2027-01-15T06:45:00Z"));
    expect(window.key).toBe("2027-01-15T12");
    expect(window.endsAt.toISOString()).toBe("2027-01-15T07:30:00.000Z");
  });
});

describe("settings", () => {
  it("uses strict values when the document is missing or damaged", () => {
    const strict = { appCheckMode: "enforce", limits: DEFAULT_LIMITS };
    expect(readSettings(undefined)).toEqual(strict);
    expect(readSettings({ appCheckMode: "off", limits: { createEnquiry: "many" } })).toEqual(strict);
    expect(readSettings({ limits: { createEnquiry: -1 } })).toEqual(strict);
  });

  it("reads the document again after five minutes", async () => {
    const store = new FakeFirestore();
    const load = settingsLoader(store.asFirestore());
    const start = new Date("2027-01-15T06:00:00Z");
    await load(start);
    store.docs.set("app_config/private", { limits: { createEnquiry: 3 } });
    expect((await load(new Date("2027-01-15T06:04:59Z"))).limits.createEnquiry.max).toBe(10);
    expect((await load(new Date("2027-01-15T06:05:00Z"))).limits.createEnquiry.max).toBe(3);
  });
});

describe("audit masking", () => {
  it("hides private values at every depth and keeps the rest", () => {
    const at = new Date();
    expect(
      maskPrivate({
        phone: "+919800000001",
        status: "active",
        at,
        contacts: [{ address: "House 5", areaId: "a1" }],
        geo: { latitude: 1 },
        altPhone: null,
      }),
    ).toEqual({
      phone: "***01",
      status: "active",
      at,
      contacts: [{ address: "***", areaId: "a1" }],
      geo: "***",
      altPhone: null,
    });
  });
});
