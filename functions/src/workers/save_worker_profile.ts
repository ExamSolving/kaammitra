import { FieldValue } from "firebase-admin/firestore";
import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";
import { personName } from "../users/profile.js";
import { WORKER_LIMITS } from "./worker_limits.js";
import {
  DAYS,
  newWorker,
  requireGoodStanding,
  workerRef,
  type WorkerData,
} from "./worker_record.js";

/** Seven or more digits in a row, also with spaces, dashes or Hindi digits. */
const PHONE_LIKE = /(?:[0-9\u0966-\u096f][\s().-]*){7,}/;
const LINK_LIKE = /@|https?:|www\.|\.com\b|\.in\b/i;

/** Contact details belong only where showing them is recorded and limited. */
const publicText = (max: number) =>
  z
    .string()
    .trim()
    .max(max)
    .refine((text) => !PHONE_LIKE.test(text) && !LINK_LIKE.test(text));

/** Whole rupees in paise, at most ₹10,000. Null means "ask me". */
const price = z.int().min(0).max(1_000_000).multipleOf(100).nullable();
const clock = z.string().regex(/^([01][0-9]|2[0-3]):[0-5][0-9]$/);
const hours = z.tuple([clock, clock]).refine(([from, to]) => from < to);

/** One section for each step of the registration and each edit screen. */
const profileInput = z.discriminatedUnion("section", [
  z.strictObject({
    section: z.literal("basics"),
    displayName: personName,
    languages: z.array(z.enum(["hi", "bho", "en", "ur"])).min(1).max(4),
    /** Null when the worker does not use WhatsApp. */
    whatsappPhone: z.string().regex(/^\+91[6-9][0-9]{9}$/).nullable(),
  }),
  z.strictObject({
    section: z.literal("services"),
    /** The first one is the main service. */
    serviceIds: z
      .array(z.string().regex(/^[a-z][a-z0-9_]{2,40}$/))
      .min(1)
      .max(WORKER_LIMITS.services)
      .refine((ids) => new Set(ids).size === ids.length),
  }),
  z.strictObject({
    section: z.literal("work"),
    experienceYears: z.int().min(0).max(60),
    visitChargePaise: price,
    startingPricePaise: price,
    about: publicText(300),
  }),
  z.strictObject({
    section: z.literal("area"),
    homeAreaId: z.string().regex(/^[a-z]{2}(_[a-z0-9]+){1,8}$/).max(80),
    radiusKm: z.int().min(1).max(WORKER_LIMITS.radiusKm),
  }),
  z.strictObject({
    section: z.literal("hours"),
    /** A missing day means closed. */
    workingHours: z
      .partialRecord(z.enum(DAYS), hours)
      .refine((days) => Object.keys(days).length > 0),
  }),
]);

type ProfileInput = z.output<typeof profileInput>;

export const saveWorkerProfileOptions: UserCallOptions<typeof profileInput> = {
  name: "saveWorkerProfile",
  access: "user",
  input: profileInput,
  rateLimit: "saveWorkerProfile",
  handler: async (context) => {
    const { input, tx, db, uid, now, caller } = context;
    const ref = workerRef(context);
    const saved = (await tx.get(ref)).data();
    if (saved) {
      requireGoodStanding(saved);
    } else if (input.section !== "basics") {
      throw new AppError("not-allowed-now", { fields: ["displayName"] });
    }
    if (!caller.phone) {
      // Staff sign in with email and must never become workers this way.
      throw new AppError("permission-denied");
    }

    const changes = await publicChanges(context, input);
    const { live, pending } = splitForReview(saved, changes);

    if (saved) {
      tx.update(ref, { ...live, updatedAt: now });
    } else {
      tx.create(ref, { ...newWorker(now), ...live });
      tx.create(db.doc(`workers/${uid}/private/status`), {
        statusReasonCode: null,
        messageToWorker: null,
        appealNote: null,
        appealStatus: null,
        pendingChanges: {},
        updatedAt: now,
        schemaVersion: 1,
      });
      tx.update(db.doc(`users/${uid}`), { hasWorkerProfile: true, updatedAt: now });
    }
    if (input.section === "basics") {
      tx.set(db.doc(`workers/${uid}/private/contact`), {
        phone: caller.phone,
        whatsappPhone: input.whatsappPhone,
        updatedAt: now,
        schemaVersion: 1,
      });
    }
    const waiting = {
      ...pending,
      // Going back to the approved value withdraws the waiting change.
      ...(saved?.["verificationStatus"] === "approved" &&
        Object.fromEntries(
          REVIEWED.filter((field) => field in live).map((field) => [field, FieldValue.delete()]),
        )),
    };
    if (Object.keys(waiting).length > 0) {
      tx.set(
        db.doc(`workers/${uid}/private/status`),
        { pendingChanges: waiting, updatedAt: now },
        { merge: true },
      );
    }
    return { isPending: Object.keys(pending).length > 0 };
  },
};

/** Turns a section into the fields of the public record. */
async function publicChanges(
  { db, tx }: CallContext<ProfileInput>,
  input: ProfileInput,
): Promise<WorkerData> {
  switch (input.section) {
    case "basics":
      return { displayName: input.displayName, languages: input.languages };
    case "services": {
      const services = await Promise.all(
        input.serviceIds.map(async (id) => (await tx.get(db.doc(`services/${id}`))).data()),
      );
      if (services.some((service) => service?.["isActive"] !== true)) {
        throw new AppError("invalid-input", { fields: ["serviceIds"] });
      }
      return { serviceIds: input.serviceIds, primaryServiceId: input.serviceIds[0] };
    }
    case "work": {
      const { section: _, ...work } = input;
      return work;
    }
    case "area": {
      const area = (await tx.get(db.doc(`service_areas/${input.homeAreaId}`))).data();
      if (area?.["type"] !== "locality" || area["isActive"] !== true) {
        throw new AppError("invalid-input", { fields: ["homeAreaId"] });
      }
      return {
        homeAreaId: input.homeAreaId,
        homeAreaName: area["name"],
        // The middle of the place. The worker's own address is never public.
        centroid: area["centroid"],
        radiusKm: input.radiusKm,
      };
    }
    case "hours":
      return { workingHours: input.workingHours };
  }
}

/** Staff approved these, so a new value needs a new look. */
const REVIEWED = ["displayName", "serviceIds", "primaryServiceId"];

/**
 * After approval, reviewed fields wait for staff while the approved version
 * stays public. During a review nobody may change what staff are looking at.
 */
export function splitForReview(
  saved: WorkerData | undefined,
  changes: WorkerData,
): { live: WorkerData; pending: WorkerData } {
  const status = saved?.["verificationStatus"];
  const live: WorkerData = {};
  const pending: WorkerData = {};
  for (const [field, value] of Object.entries(changes)) {
    const isChanged = JSON.stringify(saved?.[field]) !== JSON.stringify(value);
    if (REVIEWED.includes(field) && isChanged && status === "submitted") {
      throw new AppError("not-allowed-now", { fields: [field] });
    }
    if (REVIEWED.includes(field) && isChanged && status === "approved") {
      pending[field] = value;
    } else {
      live[field] = value;
    }
  }
  return { live, pending };
}

export const saveWorkerProfile = secureCallable(saveWorkerProfileOptions);
