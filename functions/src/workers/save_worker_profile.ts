import { z } from "zod";
import { isRestricted } from "../accounts/restricted_phones.js";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";
import { configRef, isOnSale, readEntryLimits, requireRadius, requireServices } from "../plans/rights.js";
import { PLAN_RULES } from "../plans/plan_rules.js";
import { personName } from "../users/profile.js";
import { prepareQueue } from "./review_queue.js";
import {
  areaChanges,
  areaFields,
  indianMobile,
  languages,
  servicesChanges,
  servicesFields,
  workFields,
} from "./worker_fields.js";
import {
  DAYS,
  newWorker,
  newWorkerStatus,
  requireGoodStanding,
  workerRef,
  type WorkerData,
} from "./worker_record.js";

const clock = z.string().regex(/^([01][0-9]|2[0-3]):[0-5][0-9]$/);
const hours = z.tuple([clock, clock]).refine(([from, to]) => from < to);

/** One section for each step of the registration and each edit screen. */
const profileInput = z.discriminatedUnion("section", [
  z.strictObject({
    section: z.literal("basics"),
    displayName: personName,
    languages,
    /** Null when the worker does not use WhatsApp. */
    whatsappPhone: indianMobile.nullable(),
  }),
  /** Only a wish until it is paid. It decides how much may be entered. */
  z.strictObject({ section: z.literal("plan"), tier: z.enum(PLAN_RULES.tiers) }),
  z.strictObject({ section: z.literal("services"), ...servicesFields }),
  z.strictObject({ section: z.literal("work"), ...workFields }),
  z.strictObject({ section: z.literal("area"), ...areaFields }),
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
    if (!saved && (await isRestricted(context, caller.phone))) {
      throw new AppError("account-blocked");
    }

    const statusRef = db.doc(`workers/${uid}/private/status`);
    const status = saved ? ((await tx.get(statusRef)).data() ?? {}) : {};
    if (input.section === "services" || input.section === "area") {
      const limits = await readEntryLimits(context, uid, saved, now);
      if (input.section === "services") {
        requireServices(input.serviceIds, saved?.["serviceIds"], limits);
      } else {
        requireRadius(input.radiusKm, saved?.["radiusKm"], limits);
      }
    }
    const changes = await publicChanges(context, input);
    const { live, pending } = splitForReview(saved, changes);
    const saveQueue = await prepareQueue(
      context,
      uid,
      live["homeAreaId"] ?? saved?.["homeAreaId"] ?? null,
    );

    if (saved) {
      tx.update(ref, { ...live, updatedAt: now });
    } else {
      tx.create(ref, { ...newWorker(now), ...live });
      tx.create(statusRef, newWorkerStatus(now));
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
    if (saved?.["verificationStatus"] === "approved") {
      // Going back to the approved value withdraws the waiting change.
      const waiting = Object.fromEntries(
        Object.entries((status["pendingChanges"] ?? {}) as WorkerData).filter(
          ([field]) => !(REVIEWED.includes(field) && field in live),
        ),
      );
      status["pendingChanges"] = { ...waiting, ...pending };
      if (REVIEWED.some((field) => field in changes)) {
        tx.update(statusRef, {
          pendingChanges: status["pendingChanges"],
          // An answer about an earlier change is no longer true.
          ...(Object.keys(pending).length > 0 && { statusReasonCode: null, messageToWorker: null }),
          updatedAt: now,
        });
      }
    }
    if (saved) {
      saveQueue({ ...saved, ...live }, status, now);
    }
    return { isPending: Object.keys(pending).length > 0 };
  },
};

/** Turns a section into the fields of the public record. */
async function publicChanges(
  context: CallContext<ProfileInput>,
  input: ProfileInput,
): Promise<WorkerData> {
  switch (input.section) {
    case "basics":
      return { displayName: input.displayName, languages: input.languages };
    case "plan": {
      const config = input.tier === "free" ? undefined : (await context.tx.get(configRef(context.db))).data();
      if (input.tier !== "free" && !isOnSale(config, input.tier)) {
        throw new AppError("not-allowed-now", { fields: ["planId"] });
      }
      return { chosenTier: input.tier };
    }
    case "services":
      return servicesChanges(context, input.serviceIds);
    case "work": {
      const { section: _, ...work } = input;
      return work;
    }
    case "area":
      return areaChanges(context, input);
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
