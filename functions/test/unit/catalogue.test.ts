import { readFileSync } from "node:fs";
import type { GeoPoint } from "firebase-admin/firestore";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import areas from "../../../apps/mobile/assets/seed/service_areas.json" with { type: "json" };
import services from "../../../apps/mobile/assets/seed/services.json" with { type: "json" };
import { convert } from "../../../packages/catalogue/localities.mjs";
import { upsertServiceAreaOptions, upsertServiceOptions } from "../../src/catalogue/catalogue.js";
import { geohash } from "../../src/catalogue/geohash.js";
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type StaffCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const NOW = new Date("2027-01-15T06:30:00.000Z");
let store: FakeFirestore;
let nextId = 0;

const send = <Schema extends z.ZodType>(options: StaffCallOptions<Schema>, payload: unknown) =>
  runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: { uid: "s1", phone: null, authTime: NOW.getTime() / 1000, hasSecondFactor: true },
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

const service = {
  ...services[0],
  commonProblems: [{ en: "Fan not working", hi: "पंखा नहीं चल रहा" }],
  reason: "First version",
};
const zone = { ...areas.find((area) => area.type === "zone")!, reason: "First version" };
const locality = {
  ...areas.find((area) => area.type === "locality")!,
  reason: "First version",
};

beforeEach(() => {
  store = new FakeFirestore();
  store.docs.set("admin_users/s1", { role: "admin", status: "active", zoneIds: [] });
});

describe("services", () => {
  it("saves the service, raises the version and keeps other settings", async () => {
    store.docs.set("app_config/public", { catalogueVersion: 4, maintenance: false });
    const result = await send(upsertServiceOptions, service);
    expect(result).toEqual({ id: "electrician", catalogueVersion: 5 });
    expect(store.docs.get("app_config/public")).toMatchObject({
      catalogueVersion: 5,
      maintenance: false,
    });
    expect(store.docs.get("services/electrician")).toMatchObject({ isActive: true });
    expect(store.docs.get("services/electrician")).not.toHaveProperty("reason");
    expect(store.in("audit_logs")).toEqual([
      expect.objectContaining({ action: "services.save", reason: "First version" }),
    ]);
  });

  it("is only for admins", async () => {
    store.docs.set("admin_users/s1", { role: "moderator", status: "active", zoneIds: [] });
    expect(await refusal(send(upsertServiceOptions, service))).toBe("permission-denied");
  });

  it.each([
    ["a missing Hindi name", { name: { en: "Electrician" } }],
    ["an ID with spaces", { id: "my service" }],
    ["no reason", { reason: "" }],
  ])("refuses %s", async (_name, change) => {
    expect(await refusal(send(upsertServiceOptions, { ...service, ...change }))).toBe(
      "invalid-input",
    );
  });
});

describe("localities", () => {
  it("saves a locality inside an existing zone with its map position", async () => {
    await send(upsertServiceAreaOptions, zone);
    await send(upsertServiceAreaOptions, locality);
    const saved = store.docs.get(`service_areas/${locality.id}`);
    expect(saved).toMatchObject({ type: "locality", parentId: zone.id, zoneId: zone.id });
    expect((saved?.["centroid"] as GeoPoint).latitude).toBe(locality.centroid?.latitude);
  });

  it("refuses a locality without its zone", async () => {
    expect(await refusal(send(upsertServiceAreaOptions, locality))).toBe("invalid-input");
  });

  it("refuses swapped coordinates", async () => {
    await send(upsertServiceAreaOptions, zone);
    const centroid = { latitude: 83.97, longitude: 26.9 };
    expect(await refusal(send(upsertServiceAreaOptions, { ...locality, centroid }))).toBe(
      "invalid-input",
    );
  });

  it("never turns a zone into a locality", async () => {
    await send(upsertServiceAreaOptions, zone);
    const changed = { ...locality, id: zone.id };
    expect(await refusal(send(upsertServiceAreaOptions, changed))).toBe("invalid-input");
  });

  it("accepts every place that ships inside the app", async () => {
    for (const { ...area } of areas) {
      expect(
        await refusal(send(upsertServiceAreaOptions, { ...area, reason: "Import" })),
      ).toBe("none");
    }
  });
});

it("calculates standard geohashes", () => {
  // Published example: Jutland, Denmark.
  expect(geohash(57.64911, 10.40744, 11)).toBe("u4pruydqqvj");
});

describe("localities.csv", () => {
  const header = "id,name_en,name_hi,zone,villages,pincode,latitude,longitude,active";

  it("gives the list that ships inside the app", () => {
    const { problems, areas: converted } = convert(
      readFileSync("../data/localities.csv", "utf8"),
    );
    expect(problems).toEqual([]);
    expect(converted).toEqual(areas);
  });

  it("keeps an ID after a place is renamed", () => {
    const row = "up_kushinagar_padrauna_old,New name,नया नाम,Padrauna,A;B,274304,26.9,83.97,yes";
    const { areas: converted } = convert(`${header}\n${row}`);
    expect(converted.at(-1)).toMatchObject({ id: "up_kushinagar_padrauna_old", aliases: ["A", "B"] });
  });

  it("explains every mistake with its row", () => {
    const { problems } = convert(`${header}\n,Place,Place,Padrauna,,27430,83.97,26.9,maybe`);
    expect(problems).toHaveLength(4);
    expect(problems[0]).toContain("Row 2 (Place)");
  });

  it("reads quotes, Windows line ends and the Excel mark", () => {
    const row = ',"Bazaar, old",पुराना बाज़ार,Padrauna,"A; ""B""",274304,26.9,83.97,no';
    const { problems, areas: converted } = convert(`\uFEFF${header}\r\n${row}\r\n`);
    expect(problems).toEqual([]);
    expect(converted.at(-1)).toMatchObject({
      name: { en: "Bazaar, old" },
      aliases: ["A", '"B"'],
      isActive: false,
    });
  });
});
