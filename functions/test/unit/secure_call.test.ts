import { beforeEach, describe, expect, it, vi } from "vitest";
import { z } from "zod";
import { AppError, type ErrorCode } from "../../src/core/errors.js";
import {
  runSecureCall,
  type Dependencies,
  type IncomingCall,
  type StaffCallOptions,
  type UserCallOptions,
} from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const NOW = new Date("2027-01-15T06:30:00.000Z");
const ID = "0f8fad5b-d9cb-469f-a165-70867728950e";
const OTHER_ID = "1b4e28ba-2fa1-11d2-883f-0016d3cca427";
const input = z.strictObject({ text: z.string().min(1).max(10) });

let store: FakeFirestore;
let deps: Dependencies;
const warn = vi.fn();

const work = vi.fn<UserCallOptions<typeof input>["handler"]>();
const userCall: UserCallOptions<typeof input> = {
  name: "sample",
  access: "user",
  input,
  rateLimit: "previewPromotion",
  handler: work,
};
const staffWork = vi.fn<StaffCallOptions<typeof input>["handler"]>();
const staffCall: StaffCallOptions<typeof input> = {
  name: "staffSample",
  access: "staff",
  permission: "catalogue.edit",
  input,
  handler: staffWork,
};

const call = (changes: Partial<IncomingCall> = {}, requestId = ID): IncomingCall => ({
  data: { requestId, payload: { text: "hello" } },
  caller: { uid: "u1", phone: null, authTime: NOW.getTime() / 1000 - 60, hasSecondFactor: true },
  isAppVerified: true,
  ...changes,
});

async function codeOf(promise: Promise<unknown>): Promise<ErrorCode | "none"> {
  try {
    await promise;
    return "none";
  } catch (error) {
    if (error instanceof AppError) return error.code;
    throw error;
  }
}

beforeEach(() => {
  vi.resetAllMocks();
  work.mockResolvedValue({ ok: true });
  staffWork.mockImplementation(async ({ audit }) => {
    audit({ action: "a.b", targetType: "t", targetId: "1", reason: "test" });
    return { ok: true };
  });
  store = new FakeFirestore();
  store.docs.set("users/u1", { accountStatus: "active" });
  store.docs.set("admin_users/u1", { role: "admin", status: "active", zoneIds: [] });
  deps = {
    db: store.asFirestore(),
    loadSettings: async () => readSettings(undefined),
    now: () => NOW,
    isEmulator: false,
    warn,
  };
});

describe("who may call", () => {
  it("accepts a valid caller", async () => {
    expect(await runSecureCall(userCall, call(), deps)).toEqual({ ok: true });
  });

  it("refuses an unverified app, and only records it in monitor mode", async () => {
    const unverified = call({ isAppVerified: false });
    expect(await codeOf(runSecureCall(userCall, unverified, deps))).toBe("app-not-verified");

    deps.loadSettings = async () => readSettings({ appCheckMode: "monitor" });
    expect(await codeOf(runSecureCall(userCall, unverified, deps))).toBe("none");
    expect(warn).toHaveBeenCalledOnce();
  });

  it("refuses a caller who is not signed in, before any database read", async () => {
    deps.loadSettings = vi.fn(async () => readSettings(undefined));
    expect(await codeOf(runSecureCall(userCall, call({ caller: null }), deps))).toBe(
      "sign-in-required",
    );
    expect(deps.loadSettings).not.toHaveBeenCalled();
  });

  it("refuses a missing profile unless the function creates it", async () => {
    store.docs.delete("users/u1");
    expect(await codeOf(runSecureCall(userCall, call(), deps))).toBe("profile-required");
    const creates = { ...userCall, allowMissingProfile: true };
    expect(await codeOf(runSecureCall(creates, call(), deps))).toBe("none");
  });

  it.each(["suspended", "banned", "deleted", undefined])(
    "refuses account status %s",
    async (accountStatus) => {
      store.docs.set("users/u1", { accountStatus });
      const allowing = { ...userCall, allowMissingProfile: true };
      expect(await codeOf(runSecureCall(allowing, call(), deps))).toBe("account-blocked");
      expect(work).not.toHaveBeenCalled();
    },
  );
});

describe("staff", () => {
  it("runs with the permission and saves an audit entry", async () => {
    await runSecureCall(staffCall, call(), deps);
    expect(store.in("audit_logs")).toEqual([
      expect.objectContaining({ actorId: "u1", actorRole: "admin", action: "a.b", requestId: ID }),
    ]);
  });

  it.each([
    ["a lower role", { role: "moderator", status: "active", zoneIds: [] }],
    ["a disabled account", { role: "super_admin", status: "disabled", zoneIds: [] }],
    ["an unknown role", { role: "owner", status: "active", zoneIds: [] }],
    ["damaged zones", { role: "admin", status: "active" }],
  ])("refuses %s", async (_name, record) => {
    store.docs.set("admin_users/u1", record);
    expect(await codeOf(runSecureCall(staffCall, call(), deps))).toBe("permission-denied");
  });

  it("refuses a normal user", async () => {
    store.docs.delete("admin_users/u1");
    expect(await codeOf(runSecureCall(staffCall, call(), deps))).toBe("permission-denied");
  });

  it("needs a second factor and a login from the last 12 hours", async () => {
    const authTime = NOW.getTime() / 1000;
    const without = call({ caller: { uid: "u1", phone: null, authTime, hasSecondFactor: false } });
    expect(await codeOf(runSecureCall(staffCall, without, deps))).toBe("second-factor-required");
    const old = call({
      caller: { uid: "u1", phone: null, authTime: authTime - 12 * 3600 - 1, hasSecondFactor: true },
    });
    expect(await codeOf(runSecureCall(staffCall, old, deps))).toBe("sign-in-required");
  });

  it("saves nothing if the audit entry was forgotten", async () => {
    staffWork.mockImplementation(async ({ tx, db }) => {
      tx.set(db.doc("services/x"), { changed: true });
      return {};
    });
    await expect(runSecureCall(staffCall, call(), deps)).rejects.toThrow("without an audit");
    expect(store.docs.has("services/x")).toBe(false);
  });
});

describe("input", () => {
  it.each([
    ["no data", undefined],
    ["no request ID", { payload: { text: "a" } }],
    ["a path as request ID", { requestId: "../../users/other-user-id", payload: { text: "a" } }],
    ["a wrong type", { requestId: ID, payload: { text: 5 } }],
    ["too much text", { requestId: ID, payload: { text: "a".repeat(11) } }],
    ["an extra field", { requestId: ID, payload: { text: "a", accountStatus: "active" } }],
  ])("refuses %s", async (_name, data) => {
    expect(await codeOf(runSecureCall(userCall, call({ data }), deps))).toBe("invalid-input");
    expect(work).not.toHaveBeenCalled();
  });

  it("names the wrong field but never repeats its value", async () => {
    const data = { requestId: ID, payload: { text: 5, isAdmin: "secret-value" } };
    const error = await runSecureCall(userCall, call({ data }), deps).catch((e: unknown) => e);
    expect((error as AppError).details.fields?.sort()).toEqual(["isAdmin", "text"]);
    expect(JSON.stringify(error)).not.toContain("secret-value");
  });
});

describe("repeated requests", () => {
  it("returns the first result without doing the work again", async () => {
    work.mockResolvedValueOnce({ id: "first" }).mockResolvedValueOnce({ id: "second" });
    expect(await runSecureCall(userCall, call(), deps)).toEqual({ id: "first" });
    expect(await runSecureCall(userCall, call(), deps)).toEqual({ id: "first" });
    expect(work).toHaveBeenCalledOnce();
  });

  it("refuses the same ID with different content", async () => {
    await runSecureCall(userCall, call(), deps);
    const changed = call({ data: { requestId: ID, payload: { text: "other" } } });
    expect(await codeOf(runSecureCall(userCall, changed, deps))).toBe("request-conflict");
  });

  it("does not return a saved result to an account blocked since", async () => {
    await runSecureCall(userCall, call(), deps);
    store.docs.set("users/u1", { accountStatus: "banned" });
    expect(await codeOf(runSecureCall(userCall, call(), deps))).toBe("account-blocked");
  });

  it("can be tried again after a failure", async () => {
    work.mockRejectedValueOnce(new Error("temporary"));
    await expect(runSecureCall(userCall, call(), deps)).rejects.toThrow("temporary");
    expect(await runSecureCall(userCall, call(), deps)).toEqual({ ok: true });
  });
});

describe("limits", () => {
  it("stops after the maximum and says when to return", async () => {
    deps.loadSettings = async () => readSettings({ limits: { previewPromotion: 1 } });
    await runSecureCall(userCall, call(), deps);
    const error = await runSecureCall(userCall, call({}, OTHER_ID), deps).catch((e: unknown) => e);
    expect(error).toMatchObject({
      code: "too-many-requests",
      // 06:30 UTC is 12:00 in India, so the clock hour ends in 60 minutes.
      details: { retryAfterSeconds: 3600 },
    });
  });

  it("does not count a retry of the same request", async () => {
    await runSecureCall(userCall, call(), deps);
    await runSecureCall(userCall, call(), deps);
    expect(store.in("rate_limits")).toEqual([expect.objectContaining({ count: 1 })]);
  });
});

describe("notifications and follow-up work", () => {
  beforeEach(() => {
    work.mockImplementation(async ({ notify, afterCommit }) => {
      notify({ uid: "u2", type: "worker_approved", target: { kind: "job", id: "j1" }, state: "new" });
      afterCommit(push);
      return { ok: true };
    });
  });
  const push = vi.fn<() => Promise<void>>();

  it("saves one record and pushes once, even if Firestore retries", async () => {
    store.attempts = 3;
    push.mockResolvedValue();
    await runSecureCall(userCall, call(), deps);
    expect(store.docs.get("users/u2/notifications/worker_approved_j1_new")).toMatchObject({ readAt: null });
    expect(push).toHaveBeenCalledOnce();
  });

  it("still succeeds when the push fails", async () => {
    push.mockRejectedValue(new Error("offline"));
    expect(await runSecureCall(userCall, call(), deps)).toEqual({ ok: true });
    expect(warn).toHaveBeenCalledOnce();
  });

  it("does not push again for a repeated request", async () => {
    push.mockResolvedValue();
    await runSecureCall(userCall, call(), deps);
    await runSecureCall(userCall, call(), deps);
    expect(push).toHaveBeenCalledOnce();
  });
});
