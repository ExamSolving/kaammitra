import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import tokens from "../../../design/tokens.json";
import limits from "@shared/contracts/default_limits.json";
import { convert } from "@shared/catalogue/localities.mjs";
import { mergeLists, parsePosition, planImport, splitWords } from "@/features/catalogue/catalogue";
import { changesOf } from "@/features/audit/changes";
import { indiaDay } from "@/features/audit/api";
import { forceUpdate, isHigher, settingsChange, toSettings } from "@/features/config/settings";
import { sessionEnd } from "@/features/staff_auth/session_limits";
import { AppError, toAppError } from "@/lib/backend";
import { errorMessage } from "@/lib/error_message";
import { can, ROLES, seesWholeAuditLog, type Permission } from "@/lib/permissions";
import { policyFor } from "../scripts/add_csp.mjs";

const MINUTE = 60_000;

describe("permissions", () => {
  it.each<[Permission, boolean, boolean, boolean]>([
    ["audit.view", true, true, true],
    ["workers.review", true, true, true],
    ["catalogue.edit", false, true, true],
    ["staff.manage", false, false, true],
    ["config.edit", false, false, true],
  ])("%s", (permission, ...expected) => {
    expect(ROLES.map((role) => can(role, permission))).toEqual(expected);
  });

  it("limits moderators to their own audit entries", () => {
    expect(ROLES.map(seesWholeAuditLog)).toEqual([false, true, true]);
  });
});

it("ends a session after 30 minutes without activity and after 12 hours", () => {
  expect(sessionEnd(29 * MINUTE, 0, 0)).toBeNull();
  expect(sessionEnd(30 * MINUTE, 0, 0)).toBe("idle");
  expect(sessionEnd(720 * MINUTE, 719 * MINUTE, 0)).toBe("expired");
});

describe("errors", () => {
  it("understands Cloud Functions and Firestore", () => {
    const refused = { code: "functions/invalid-argument", details: { code: "invalid-input", fields: ["name.hi"] } };
    expect(errorMessage(refused)).toContain("name.hi");
    expect(toAppError({ code: "permission-denied" }).code).toBe("permission-denied");
    expect(toAppError({ code: "unavailable" }).code).toBe("offline");
    expect(toAppError(new Error("secret detail")).message).toBe("unexpected");
    expect(errorMessage(new Error("secret detail"))).not.toContain("secret");
    expect(errorMessage({ code: "auth/new-problem" })).toContain("Code: auth/new-problem");
    expect(toAppError(new AppError("not-found")).code).toBe("not-found");
  });
});

describe("catalogue", () => {
  it("shows the app's list with online changes on top", () => {
    const merged = mergeLists([{ id: "a", name: 1 }, { id: "b", name: 1 }], [{ id: "b", name: 2 }]);
    expect(merged).toEqual([
      { id: "a", name: 1, isOnline: false },
      { id: "b", name: 2, isOnline: true },
    ]);
  });

  it("splits words and removes repeats", () => {
    expect(splitWords(" bijli, बिजली,,bijli\nwiring ")).toEqual(["bijli", "बिजली", "wiring"]);
  });

  it("reads positions as Google Maps copies them", () => {
    expect(parsePosition("26.9008, 83.9738")).toEqual({ latitude: 26.9008, longitude: 83.9738 });
    expect(parsePosition("(26.9, 83.9)")).not.toBeNull();
    expect(parsePosition("83.9738, 26.9008")).toBeNull();
    expect(parsePosition("Padrauna")).toBeNull();
  });
});

describe("import", () => {
  const csv = readFileSync(join(import.meta.dirname, "../../../data/localities.csv"), "utf8");
  const { areas } = convert(csv);

  it("saves everything the first time and nothing the second time", () => {
    const first = planImport(areas, []);
    expect(first.zones.length + first.localities.length).toBe(areas.length);
    expect(first.localities.every(({ isNew }) => isNew)).toBe(true);
    const second = planImport(areas, areas);
    expect(second.zones).toEqual([]);
    expect(second.localities).toEqual([]);
  });

  it("finds a changed place and keeps the town's name", () => {
    const online = areas.map((area) =>
      area.type === "zone"
        ? { ...area, name: { ...area.name, hi: "बदला" } }
        : { ...area, pincodes: ["111111"] },
    );
    const plan = planImport(areas, online);
    expect(plan.zones).toEqual([]);
    expect(plan.localities.every(({ isNew }) => !isNew)).toBe(true);
  });
});

describe("audit log", () => {
  it("shows only what changed, also inside groups", () => {
    const before = { name: { en: "Tap", hi: "नल" }, isActive: true, zoneIds: ["a"] };
    const after = { name: { en: "Tap", hi: "टोंटी" }, isActive: true, zoneIds: ["a", "b"] };
    expect(changesOf(before, after)).toEqual([
      { field: "name.hi", before: "नल", after: "टोंटी" },
      { field: "zoneIds", before: "a", after: "a, b" },
    ]);
  });

  it("uses days in India", () => {
    expect(indiaDay("2027-01-15")?.toISOString()).toBe("2027-01-14T18:30:00.000Z");
    expect(indiaDay("")).toBeNull();
  });
});

describe("settings", () => {
  const saved = toSettings({ supportPhone: "+919876543210", maintenance: false }, { limits: { createEnquiry: 7 } }, limits);

  it("fills missing values with strict defaults", () => {
    expect(saved).toMatchObject({ appCheckMode: "enforce", supportPhone: "9876543210" });
    expect(saved.limits).toMatchObject({ createEnquiry: 7, createReport: limits.createReport.max });
  });

  it("forces the newest version only when asked", () => {
    expect(isHigher("0.10.0", "0.9.9")).toBe(true);
    expect(isHigher("0.1.0", "0.1.0")).toBe(false);
    const draft = { ...saved, latestVersion: "0.2.0" };
    expect(settingsChange(saved, draft)).toEqual({ public: { latestVersion: "0.2.0" } });
    expect(forceUpdate(saved, draft, true)).toBe("0.2.0");
    expect(forceUpdate(saved, draft, false)).toBe("0.0.0");
    const forced = { ...draft, minVersion: "0.2.0" };
    expect(forceUpdate(forced, forced, false)).toBe("0.0.0");
    expect(forceUpdate({ ...saved, minVersion: "0.1.0" }, draft, false)).toBe("0.1.0");
  });

  it("sends only what changed", () => {
    expect(settingsChange(saved, saved)).toEqual({});
    const changed = { ...saved, supportPhone: "", limits: { ...saved.limits, createReport: 1 } };
    expect(settingsChange(saved, changed)).toEqual({
      public: { supportPhone: null },
      private: { limits: { createReport: 1 } },
    });
  });
});

it("uses the shared colours", () => {
  const css = readFileSync(join(import.meta.dirname, "../src/app/globals.css"), "utf8");
  for (const [name, color] of Object.entries(tokens.color)) {
    const variable = name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);
    expect(css, name).toContain(`--color-${variable}: ${color.toLowerCase()};`);
  }
});

it("allows only known scripts and never the emulator in a live build", () => {
  const policy = policyFor('<script src="/a.js"></script><script>go()</script>', false);
  expect(policy.match(/'sha256-/g)).toHaveLength(1);
  expect(policy).not.toMatch(/127\.0\.0\.1|script-src[^;]*unsafe-inline/);
});

it("contains no secrets and no server code", () => {
  const root = join(import.meta.dirname, "../src");
  const files = readdirSync(root, { recursive: true, encoding: "utf8" }).filter((name) => /\.tsx?$/.test(name));
  for (const file of files) {
    const code = readFileSync(join(root, file), "utf8");
    expect(code, file).not.toMatch(/firebase-admin|PRIVATE KEY|rzp_(live|test)|dangerouslySetInnerHTML|"use server"/);
  }
});
