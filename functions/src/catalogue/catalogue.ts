import { GeoPoint } from "firebase-admin/firestore";
import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions, StaffContext } from "../core/secure_call.js";
import { geohash } from "./geohash.js";

const words = (max: number) => z.string().trim().min(1).max(max);
/** Both languages are required, so no screen has an empty label. */
const label = (max: number) => z.strictObject({ en: words(max), hi: words(max) });
const reason = z.string().trim().min(3).max(200);

const serviceInput = z.strictObject({
  /** Permanent. Workers, jobs and reviews keep pointing to it. */
  id: z.string().regex(/^[a-z][a-z0-9_]{2,40}$/),
  name: label(40),
  iconKey: z.string().regex(/^[a-z][a-z0-9_]{2,40}$/),
  keywords: z.array(words(40)).max(60),
  commonProblems: z.array(label(80)).max(20),
  sortOrder: z.int().min(0).max(1000),
  isActive: z.boolean(),
  reason,
});

export const upsertServiceOptions: StaffCallOptions<typeof serviceInput> = {
  name: "upsertService",
  access: "staff",
  permission: "catalogue.edit",
  input: serviceInput,
  handler: async (context) => {
    const { id, reason: why, ...service } = context.input;
    return saveCatalogueItem(context, "services", id, why, service);
  },
};

const areaId = z.string().regex(/^[a-z]{2}(_[a-z0-9]+){1,8}$/).max(80);

const areaInput = z.discriminatedUnion("type", [
  z.strictObject({
    type: z.enum(["state", "district", "zone"]),
    id: areaId,
    name: label(60),
    parentId: areaId.nullable(),
    isActive: z.boolean(),
    reason,
  }),
  z.strictObject({
    type: z.literal("locality"),
    id: areaId,
    name: label(60),
    zoneId: areaId,
    aliases: z.array(words(60)).max(150),
    pincodes: z.array(z.string().regex(/^[1-9][0-9]{5}$/)).max(10),
    // Roughly India, which catches swapped latitude and longitude.
    centroid: z.strictObject({
      latitude: z.number().min(6).max(38),
      longitude: z.number().min(68).max(98),
    }),
    isActive: z.boolean(),
    reason,
  }),
]);

export const upsertServiceAreaOptions: StaffCallOptions<typeof areaInput> = {
  name: "upsertServiceArea",
  access: "staff",
  permission: "catalogue.edit",
  input: areaInput,
  handler: async (context) => {
    const { input, db, tx } = context;
    if (input.type !== "locality") {
      const { id, reason: why, ...area } = input;
      return saveCatalogueItem(context, "service_areas", id, why, area);
    }

    const { id, reason: why, centroid, ...area } = input;
    const zone = (await tx.get(db.doc(`service_areas/${area.zoneId}`))).data();
    if (zone?.["type"] !== "zone") {
      throw new AppError("invalid-input", { fields: ["zoneId"] });
    }
    return saveCatalogueItem(context, "service_areas", id, why, {
      ...area,
      parentId: area.zoneId,
      centroid: new GeoPoint(centroid.latitude, centroid.longitude),
      geohash: geohash(centroid.latitude, centroid.longitude),
    });
  },
};

/**
 * Saves one item and raises the catalogue version in the same step. Apps read
 * the catalogue again only when that version changes, which keeps reads low.
 */
async function saveCatalogueItem(
  { db, tx, now, audit }: StaffContext<unknown>,
  collection: "services" | "service_areas",
  id: string,
  why: string,
  item: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const ref = db.doc(`${collection}/${id}`);
  const configRef = db.doc("app_config/public");
  const before = (await tx.get(ref)).data();
  const version = (await tx.get(configRef)).data()?.["catalogueVersion"];
  const catalogueVersion = (typeof version === "number" ? version : 0) + 1;

  // A zone that became a locality would break everything that points to it.
  if (before && "type" in before && before["type"] !== item["type"]) {
    throw new AppError("invalid-input", { fields: ["type"] });
  }

  tx.set(ref, {
    ...item,
    createdAt: before?.["createdAt"] ?? now,
    updatedAt: now,
    schemaVersion: 1,
  });
  tx.set(configRef, { catalogueVersion, updatedAt: now }, { merge: true });
  audit({
    action: `${collection}.save`,
    targetType: collection,
    targetId: id,
    reason: why,
    before: summary(before),
    after: summary(item),
  });
  return { id, catalogueVersion };
}

/** Enough to see what changed, without copying long word lists. */
function summary(item: Record<string, unknown> | undefined): Record<string, unknown> {
  return item
    ? { name: item["name"], isActive: item["isActive"], zoneId: item["zoneId"] ?? null }
    : {};
}

export const upsertService = secureCallable(upsertServiceOptions);
export const upsertServiceArea = secureCallable(upsertServiceAreaOptions);
