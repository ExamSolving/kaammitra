import { beforeEach, describe, expect, it, vi } from "vitest";
import type { z } from "zod";
import { updateAppConfigOptions } from "../../src/config/update_app_config.js";
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type Caller, type StaffCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import {
  manageStaffOptions,
  staffUid,
  startStaffSessionOptions,
} from "../../src/staff/manage_staff.js";
import type { StaffAccounts } from "../../src/staff/staff_accounts.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const NOW = new Date("2027-01-15T06:30:00.000Z");
const EMAIL = "field@example.com";
const UID = staffUid(EMAIL);
const accounts = {
  findByEmail: vi.fn<StaffAccounts["findByEmail"]>(),
  save: vi.fn<StaffAccounts["save"]>(),
  remove: vi.fn<StaffAccounts["remove"]>(),
  setDisabled: vi.fn<StaffAccounts["setDisabled"]>(),
  resetSecondFactor: vi.fn<StaffAccounts["resetSecondFactor"]>(),
};
const manageStaff = manageStaffOptions(accounts);
let store: FakeFirestore;
let nextId = 0;

const send = <Schema extends z.ZodType>(
  options: StaffCallOptions<Schema>,
  payload: unknown,
  caller: Partial<Caller> = {},
) =>
  runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: {
        uid: "owner",
        phone: null,
        authTime: NOW.getTime() / 1000,
        hasSecondFactor: true,
        ...caller,
      },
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
const refusal = (promise: Promise<unknown>) =>
  promise.then(
    () => "none",
    (error: unknown) => (error instanceof AppError ? error.code : String(error)),
  );
const record = (uid: string) => store.docs.get(`admin_users/${uid}`);
const invitation = {
  action: "invite",
  email: EMAIL,
  displayName: "Field Moderator",
  role: "moderator",
  zoneIds: ["up_kushinagar_padrauna"],
  reason: "New field staff",
};

beforeEach(() => {
  vi.resetAllMocks();
  accounts.findByEmail.mockResolvedValue(null);
  store = new FakeFirestore();
  const active = { status: "active", zoneIds: [], mfaEnrolled: true };
  store.docs.set("admin_users/owner", { ...active, role: "super_admin", displayName: "Owner" });
  store.docs.set("admin_users/helper", { ...active, role: "admin", displayName: "Helper" });
  store.docs.set("admin_users/field", { ...active, role: "moderator", displayName: "Field" });
  store.docs.set("service_areas/up_kushinagar_padrauna", { type: "zone" });
  store.docs.set("service_areas/up_kushinagar_padrauna_town", { type: "locality" });
});

describe("who may manage staff and settings", () => {
  it.each(["helper", "field"])("refuses %s", async (uid) => {
    expect(await refusal(send(manageStaff, invitation, { uid }))).toBe("permission-denied");
    const settings = { public: { maintenance: true }, reason: "Test" };
    expect(await refusal(send(updateAppConfigOptions, settings, { uid }))).toBe(
      "permission-denied",
    );
    expect(accounts.save).not.toHaveBeenCalled();
  });

  it("refuses a Super Admin without a second factor", async () => {
    expect(await refusal(send(manageStaff, invitation, { hasSecondFactor: false }))).toBe(
      "second-factor-required",
    );
  });

  it.each(["update", "disable", "enable", "reset_second_factor"])(
    "lets nobody use %s on their own account",
    async (action) => {
      const change = { displayName: "Owner", role: "super_admin", zoneIds: [] };
      const input = { action, uid: "owner", reason: "Test", ...(action === "update" && change) };
      expect(await refusal(send(manageStaff, input))).toBe("not-allowed-now");
    },
  );
});

describe("invitations", () => {
  it("creates the record, the login and an audit entry without the email", async () => {
    expect(await send(manageStaff, { ...invitation, email: " Field@Example.com " })).toEqual({
      uid: UID,
    });
    expect(record(UID)).toMatchObject({ email: EMAIL, status: "invited", invitedBy: "owner" });
    expect(accounts.save).toHaveBeenCalledWith(UID, EMAIL, "Field Moderator");
    expect(JSON.stringify(store.in("audit_logs"))).not.toContain("@");
  });

  it("can be repeated after the login could not be created", async () => {
    accounts.save.mockRejectedValueOnce(new Error("offline"));
    expect(await refusal(send(manageStaff, invitation))).toBe("unexpected");
    expect(await refusal(send(manageStaff, invitation))).toBe("none");
    expect(accounts.save).toHaveBeenCalledTimes(2);
  });

  it("does not take over the account of another person", async () => {
    accounts.findByEmail.mockResolvedValue({ uid: "someone", isClaimed: true });
    expect(await refusal(send(manageStaff, invitation))).toBe("not-allowed-now");
    expect(record(UID)).toBeUndefined();
  });

  it("replaces an unconfirmed account that somebody opened with this email", async () => {
    accounts.findByEmail.mockResolvedValue({ uid: "stranger", isClaimed: false });
    await send(manageStaff, invitation);
    expect(accounts.remove).toHaveBeenCalledWith("stranger");
    expect(accounts.save).toHaveBeenCalled();
  });

  it("never resets a person who is already active or disabled", async () => {
    store.docs.set(`admin_users/${UID}`, { status: "disabled", role: "moderator", zoneIds: [] });
    expect(await refusal(send(manageStaff, invitation))).toBe("not-allowed-now");
  });

  it.each([
    ["an unknown zone", { zoneIds: ["up_kushinagar_nowhere"] }],
    ["a locality instead of a zone", { zoneIds: ["up_kushinagar_padrauna_town"] }],
    ["zones for an admin", { role: "admin" }],
    ["an unknown role", { role: "owner" }],
    ["a wrong email", { email: "field" }],
    ["no reason", { reason: " " }],
  ])("refuses %s", async (_name, change) => {
    expect(await refusal(send(manageStaff, { ...invitation, ...change }))).toBe("invalid-input");
  });
});

describe("changes", () => {
  const act = (action: string, uid = "field") =>
    send(manageStaff, { action, uid, reason: "Left the team" });

  it("changes the role at once", async () => {
    await send(manageStaff, {
      action: "update",
      uid: "field",
      displayName: "Field",
      role: "admin",
      zoneIds: [],
      reason: "Promotion",
    });
    expect(record("field")).toMatchObject({ role: "admin", mfaEnrolled: true });
    expect(store.in("audit_logs")).toEqual([
      expect.objectContaining({
        action: "staff.update",
        before: expect.objectContaining({ role: "moderator" }),
        after: expect.objectContaining({ role: "admin" }),
      }),
    ]);
  });

  it("locks out disabled staff, even when their login is still open", async () => {
    await act("disable");
    expect(accounts.setDisabled).toHaveBeenCalledWith("field", true);
    expect(await refusal(send(startStaffSessionOptions, {}, { uid: "field" }))).toBe(
      "permission-denied",
    );
    await act("enable");
    expect(record("field")).toMatchObject({ status: "active" });
  });

  it("asks for a new second factor after a reset, but keeps disabled staff out", async () => {
    await act("reset_second_factor");
    expect(record("field")).toMatchObject({ status: "invited", mfaEnrolled: false });
    expect(accounts.resetSecondFactor).toHaveBeenCalledWith("field");
    await act("disable");
    await act("reset_second_factor");
    expect(record("field")).toMatchObject({ status: "disabled" });
    await act("enable");
    expect(record("field")).toMatchObject({ status: "invited" });
  });

  it("reports an unknown person", async () => {
    expect(await refusal(act("disable", "nobody"))).toBe("not-found");
  });
});

describe("startStaffSession", () => {
  it("activates an invitation once and records it", async () => {
    await send(manageStaff, invitation);
    const login = () => send(startStaffSessionOptions, {}, { uid: UID });
    expect(await login()).toEqual({ role: "moderator", zoneIds: ["up_kushinagar_padrauna"] });
    expect(record(UID)).toMatchObject({ status: "active", mfaEnrolled: true, lastLoginAt: NOW });
    await login();
    expect(
      store.in("audit_logs").filter((entry) => entry["action"] === "staff.activate"),
    ).toHaveLength(1);
  });

  it("refuses an invited person without a second factor, and strangers", async () => {
    await send(manageStaff, invitation);
    const caller = { uid: UID, hasSecondFactor: false };
    expect(await refusal(send(startStaffSessionOptions, {}, caller))).toBe(
      "second-factor-required",
    );
    expect(await refusal(send(startStaffSessionOptions, {}, { uid: "stranger" }))).toBe(
      "permission-denied",
    );
  });

  it("gives an invited person nothing else", async () => {
    store.docs.set("admin_users/new", { role: "super_admin", status: "invited", zoneIds: [] });
    expect(await refusal(send(manageStaff, invitation, { uid: "new" }))).toBe("permission-denied");
  });
});

describe("updateAppConfig", () => {
  it("changes only what was sent and records both values", async () => {
    store.docs.set("app_config/public", { maintenance: false, catalogueVersion: 3 });
    store.docs.set("app_config/private", { limits: { createEnquiry: 10, createReport: 5 } });
    await send(updateAppConfigOptions, {
      public: { maintenance: true },
      private: { limits: { createEnquiry: 8 } },
      reason: "Database work",
    });
    expect(store.docs.get("app_config/public")).toMatchObject({
      maintenance: true,
      catalogueVersion: 3,
    });
    expect(store.docs.get("app_config/private")).toMatchObject({
      limits: { createEnquiry: 8, createReport: 5 },
    });
    expect(store.in("audit_logs")).toContainEqual(
      expect.objectContaining({
        targetId: "public",
        before: { maintenance: false },
        after: { maintenance: true },
      }),
    );
  });

  it("announces a new version and never forces one that is not out yet", async () => {
    store.docs.set("app_config/public", { minVersion: "0.1.0" });
    const whatsNew = { en: "Dark theme\nFaster search", hi: "डार्क थीम\nतेज़ खोज" };
    await send(updateAppConfigOptions, {
      public: { latestVersion: "0.10.0", whatsNew },
      reason: "New release",
    });
    expect(store.docs.get("app_config/public")).toMatchObject({
      minVersion: "0.1.0",
      latestVersion: "0.10.0",
      whatsNew,
    });

    const force = (minVersion: string) =>
      send(updateAppConfigOptions, { public: { minVersion }, reason: "Force update" });
    await force("0.9.0");
    await force("0.10.0");
    expect(await refusal(force("0.10.1"))).toBe("invalid-input");
  });

  it.each([
    ["a changelog in one language", { public: { whatsNew: { en: "Dark theme", hi: "" } } }],
    ["nothing to change", {}],
    ["the catalogue version", { public: { catalogueVersion: 9 } }],
    ["legal versions", { public: { legalVersions: { privacy: 2, terms: 1 } } }],
    ["an unknown limit", { private: { limits: { everything: 1 } } }],
    ["a negative limit", { private: { limits: { createEnquiry: -1 } } }],
    ["a wrong version", { public: { minVersion: "1" } }],
  ])("refuses %s", async (_name, change) => {
    expect(
      await refusal(send(updateAppConfigOptions, { ...change, reason: "Test change" })),
    ).toBe("invalid-input");
  });
});
