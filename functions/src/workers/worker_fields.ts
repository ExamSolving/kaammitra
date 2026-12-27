import type { Firestore, Transaction } from "firebase-admin/firestore";
import { z } from "zod";
import { AppError } from "../core/errors.js";
import { PLAN_RULES } from "../plans/plan_rules.js";
import type { WorkerData } from "./worker_record.js";

/** Seven or more digits in a row, also with spaces, dashes or Hindi digits. */
const PHONE_LIKE = /(?:[0-9\u0966-\u096f][\s().-]*){7,}/;
const LINK_LIKE = /@|https?:|www\.|\.com\b|\.in\b/i;

/** Contact details belong only where showing them is recorded and limited. */
export const publicText = (max: number) =>
  z
    .string()
    .trim()
    .max(max)
    .refine((text) => !PHONE_LIKE.test(text) && !LINK_LIKE.test(text));

export const indianMobile = z.string().regex(/^\+91[6-9][0-9]{9}$/);

/** Whole rupees in paise, at most ₹10,000. Null means "ask me". */
const price = z.int().min(0).max(1_000_000).multipleOf(100).nullable();

/** Shared by the worker's own form and by staff who prepare a profile. */
export const languages = z.array(z.enum(["hi", "bho", "en", "ur"])).min(1).max(4);
export const servicesFields = {
  /** The first one is the main service. */
  serviceIds: z
    .array(z.string().regex(/^[a-z][a-z0-9_]{2,40}$/))
    .min(1)
    // The most of any plan. What this worker may choose is checked later.
    .max(PLAN_RULES.maxLimits.services)
    .refine((ids) => new Set(ids).size === ids.length),
};
export const workFields = {
  experienceYears: z.int().min(0).max(60),
  visitChargePaise: price,
  startingPricePaise: price,
  about: publicText(300),
};
export const areaFields = {
  homeAreaId: z.string().regex(/^[a-z]{2}(_[a-z0-9]+){1,8}$/).max(80),
  radiusKm: z.int().min(1).max(PLAN_RULES.maxLimits.radiusKm),
};

interface Database {
  db: Firestore;
  tx: Transaction;
}

export async function servicesChanges({ db, tx }: Database, serviceIds: string[]): Promise<WorkerData> {
  const services = await Promise.all(
    serviceIds.map(async (id) => (await tx.get(db.doc(`services/${id}`))).data()),
  );
  if (services.some((service) => service?.["isActive"] !== true)) {
    throw new AppError("invalid-input", { fields: ["serviceIds"] });
  }
  return { serviceIds, primaryServiceId: serviceIds[0] };
}

export async function areaChanges(
  { db, tx }: Database,
  { homeAreaId, radiusKm }: { homeAreaId: string; radiusKm: number },
): Promise<WorkerData> {
  const area = (await tx.get(db.doc(`service_areas/${homeAreaId}`))).data();
  if (area?.["type"] !== "locality" || area["isActive"] !== true) {
    throw new AppError("invalid-input", { fields: ["homeAreaId"] });
  }
  return {
    homeAreaId,
    homeAreaName: area["name"],
    // The middle of the place. The worker's own address is never public.
    centroid: area["centroid"],
    radiusKm,
  };
}
