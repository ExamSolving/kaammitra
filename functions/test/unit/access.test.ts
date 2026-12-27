import { readdirSync, readFileSync } from "node:fs";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { z } from "zod";
import { AppError } from "../../src/core/errors.js";
import {
  hashToken,
  runSecureCall,
  type Caller,
  type SecureCallOptions,
} from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { LOWEST_ROLE, STAFF_ROLES } from "../../src/core/staff.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

/**
 * Points 5 to 8 of the security tests in docs/planning/FIREBASE_SECURITY_PLAN.md
 * section 13, for every function that an app can call. A new function is found
 * by itself and must be added to the table below.
 */
type AnyCall = SecureCallOptions<z.ZodType>;

const files = readdirSync("src", { recursive: true, encoding: "utf8" }).filter(
  (file) => file.endsWith(".ts") && !file.startsWith("dev") && file !== "index.ts",
);
const calls = new Map<string, AnyCall>();
for (const file of files) {
  const source = readFileSync(`src/${file}`, "utf8");
  if (source.includes("secureCallable(") && file !== "core/callable.ts") {
    const exported = (await import(/* @vite-ignore */ `../../src/${file.replace(/\.ts$/, ".js")}`)) as Record<string, unknown>;
    for (const [name, value] of Object.entries(exported)) {
      if (name.endsWith("Options")) {
        // Some need a helper for files or logins, which is never used here.
        const options = (typeof value === "function" ? value({}) : value) as AnyCall;
        calls.set(options.name, options);
      }
    }
  }
}

/** Who may call what. "user" is anybody with a profile, "pay link" anybody with a link. */
const EXPECTED: Record<string, string> = {
  answerSupportTicket: "reports.resolve",
  blockUser: "user",
  bootstrapUser: "user",
  cancelBooking: "user",
  cancelEnquiry: "user",
  claimAssistedDraft: "user",
  createAssistedDraft: "workers.review",
  checkPayment: "payments.reconcile",
  closePaymentReview: "payments.reconcile",
  confirmPayment: "user",
  createEnquiry: "user",
  createPurchaseOrder: "user",
  createReport: "user",
  deleteWorkerPhoto: "user",
  exportReport: "reports.export",
  finishAccountDeletion: "accounts.delete",
  getWorkerContact: "user",
  issuePayLink: "payments.link",
  manageStaff: "staff.manage",
  moderateReview: "reviews.moderate",
  noteFollowUp: "enquiries.view",
  payWithLink: "pay link",
  previewPurchase: "user",
  recordConsent: "user",
  refundPayment: "payments.refund",
  runReconciliation: "payments.reconcile",
  refreshStats: "analytics.view",
  replyToReview: "user",
  requestAccountDeletion: "user",
  requestReinstatement: "user",
  resolveBookingDispute: "bookings.resolve",
  resolveReport: "reports.resolve",
  respondToEnquiry: "user",
  reviewWorkerApplication: "workers.review",
  saveEnquiryPhoto: "user",
  saveSupportTicket: "user",
  saveWorkerPhoto: "user",
  saveWorkerProfile: "user",
  sendBroadcast: "broadcasts.send",
  setUserAccountStatus: "customers.block",
  setWorkerAccountStatus: "workers.suspend",
  setWorkerAvailability: "user",
  startStaffSession: "any staff",
  submitReview: "user",
  submitWorkerProfile: "user",
  updateAppConfig: "config.edit",
  upsertPlan: "plans.edit",
  switchPlans: "plans.edit",
  grantPlan: "plans.edit",
  updateBookingStatus: "user",
  upsertService: "catalogue.edit",
  upsertServiceArea: "catalogue.edit",
};

const NOW = new Date("2027-01-15T06:30:00.000Z");
let store: FakeFirestore;

const login = (uid: string, changes: Partial<Caller> = {}): Caller => ({
  uid,
  phone: null,
  authTime: NOW.getTime() / 1000 - 60,
  hasSecondFactor: uid.startsWith("s_"),
  ...changes,
});

function call(options: AnyCall, caller: Caller | null, payload: unknown = {}, isAppVerified = true) {
  return runSecureCall(
    options,
    { data: { requestId: "request-id-number-1", payload }, caller, isAppVerified },
    {
      db: store.asFirestore(),
      loadSettings: async () => readSettings(undefined),
      now: () => NOW,
      isEmulator: false,
      warn: () => undefined,
    },
  ).then(
    () => "none",
    (error: unknown) => (error instanceof AppError ? error.code : String(error)),
  );
}

beforeEach(() => {
  store = new FakeFirestore();
  store.docs.set("users/c_anita", { accountStatus: "active" });
  store.docs.set("users/c_blocked", { accountStatus: "suspended" });
  for (const role of ["moderator", "admin", "super_admin"]) {
    store.docs.set(`admin_users/s_${role}`, { role, status: "active", zoneIds: [] });
  }
  store.docs.set("admin_users/s_gone", { role: "super_admin", status: "disabled", zoneIds: [] });
  store.docs.set("admin_users/s_new", { role: "super_admin", status: "invited", zoneIds: [] });
});

it("knows every function and who may call it", () => {
  const found = Object.fromEntries(
    [...calls].map(([name, options]) => [
      name,
      options.access === "staff" ? (options.permission ?? "any staff") : options.access === "link" ? "pay link" : "user",
    ]),
  );
  expect(found).toEqual(EXPECTED);

  const published = files.flatMap((file) =>
    [...readFileSync(`src/${file}`, "utf8").matchAll(/export const (\w+) = secureCallable\(/g)].map(
      ([, name]) => name,
    ),
  );
  expect(published.sort()).toEqual([...calls.keys()].sort());
});

type LoginCall = Exclude<AnyCall, { access: "link" }>;
const withLogin = [...calls.values()].filter((options): options is LoginCall => options.access !== "link");

describe.each(withLogin)("$name", (options) => {
  /** The same access settings, but any input is fine and no work is done. */
  const handler = vi.fn(async () => ({}));
  const { finish: _, ...rest } = options;
  const open = { ...rest, input: z.unknown(), handler, requiresAudit: false } as AnyCall;
  beforeEach(() => void handler.mockClear());

  it("refuses strangers, other apps and wrong input", async () => {
    const own = options.access === "staff" ? login("s_super_admin") : login("c_anita");
    expect(await call(open, null)).toBe("sign-in-required");
    expect(await call(open, own, {}, false)).toBe("app-not-verified");
    expect(await call(options, own, { unexpected: true })).toBe("invalid-input");
    expect(handler).not.toHaveBeenCalled();
    expect(await call(open, own)).toBe("none");
    expect(handler).toHaveBeenCalledOnce();
  });

  if (options.access === "user") {
    it("refuses blocked people and logins without a profile", async () => {
      expect(await call(open, login("c_blocked"))).toBe("account-blocked");
      expect(await call(open, login("c_new"))).toBe(options.allowMissingProfile ? "none" : "profile-required");
    });
  } else {
    it("refuses everybody but staff with this permission", async () => {
      const lowest = options.permission ? STAFF_ROLES.indexOf(LOWEST_ROLE[options.permission]) : 0;
      for (const [rank, role] of STAFF_ROLES.entries()) {
        store.docs.delete(`request_keys/s_${role}_request-id-number-1`);
        expect(await call(open, login(`s_${role}`))).toBe(rank >= lowest ? "none" : "permission-denied");
      }
      expect(await call(open, login("c_anita", { hasSecondFactor: true }))).toBe("permission-denied");
      expect(await call(open, login("s_gone"))).toBe("permission-denied");
      expect(await call(open, login("s_new"))).toBe(
        options.acceptsInvited ? "none" : "permission-denied",
      );
      expect(await call(open, login("s_super_admin", { hasSecondFactor: false }))).toBe("second-factor-required");
      expect(await call(open, login("s_super_admin", { authTime: NOW.getTime() / 1000 - 13 * 3600 }))).toBe(
        "sign-in-required",
      );
    });
  }
});

// A link instead of a login. payments.test.ts has the used, old and stopped ones.
describe("payWithLink", () => {
  const options = calls.get("payWithLink") as AnyCall;
  const token = "A".repeat(43);
  const open = { ...options, handler: async () => ({}), finish: async () => ({}) } as AnyCall;

  it("needs a working link, our own page and a worker in good standing", async () => {
    expect(await call(options, null, { action: "open", token, planId: "x" })).toBe("invalid-input");
    expect(await call(open, null, { action: "open", token }, false)).toBe("app-not-verified");
    expect(await call(open, login("c_anita"), { action: "open", token })).toBe("not-found");
    const link = { workerId: "c_anita", expiresAt: new Date(NOW.getTime() + 1000), revokedAt: null, usedAt: null };
    store.docs.set(`pay_links/${hashToken(token)}`, link);
    expect(await call(open, null, { action: "open", token })).toBe("none");
    store.docs.set(`pay_links/${hashToken(token)}`, { ...link, workerId: "c_blocked" });
    expect(await call(open, null, { action: "open", token })).toBe("account-blocked");
  });
});

describe("samples of real requests", () => {
  const samples = readdirSync("../packages/contracts/samples")
    .filter((file) => file.endsWith("_request.json") && !file.startsWith("core_check"))
    .map((file) => ({
      file,
      payload: JSON.parse(readFileSync(`../packages/contracts/samples/${file}`, "utf8")).payload as object,
    }));

  it.each(samples)("$file is refused with a field that nobody asked for", ({ payload }) => {
    const accepting = [...calls.values()].filter(({ input }) => input.safeParse(payload).success);
    expect(accepting.length).toBeGreaterThan(0);
    for (const { input } of accepting) {
      for (const extra of [{ role: "super_admin" }, { verificationStatus: "approved" }, { planId: "gold" }]) {
        expect(input.safeParse({ ...payload, ...extra }).success).toBe(false);
      }
    }
  });
});
