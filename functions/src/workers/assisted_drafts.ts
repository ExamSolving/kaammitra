import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions, UserCallOptions } from "../core/secure_call.js";
import { readEntryLimits, requireRadius, requireServices } from "../plans/rights.js";
import { personName } from "../users/profile.js";
import { requireZone } from "./staff_worker.js";
import {
  areaChanges,
  areaFields,
  indianMobile,
  languages,
  servicesChanges,
  servicesFields,
  workFields,
} from "./worker_fields.js";
import { newWorker, newWorkerStatus, toMillis, workerRef, type WorkerData } from "./worker_record.js";

const KEEP_DAYS = 30;

const draftInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("save"),
    /** The worker takes the draft over by signing in with this number. */
    phone: indianMobile,
    displayName: personName,
    languages,
    whatsappPhone: indianMobile.nullable(),
    ...servicesFields,
    ...workFields,
    ...areaFields,
    /** The worker was there and agreed that staff write this down. */
    hasAgreed: z.literal(true),
  }),
  z.strictObject({
    action: z.literal("delete"),
    phone: indianMobile,
    reason: z.string().trim().min(3).max(200),
  }),
]);

export const createAssistedDraftOptions: StaffCallOptions<typeof draftInput> = {
  name: "createAssistedDraft",
  access: "staff",
  permission: "workers.review",
  input: draftInput,
  handler: async (context) => {
    const { input, db, tx, now, staff, audit } = context;
    const ref = db.doc(`assisted_drafts/${input.phone}`);
    const saved = (await tx.get(ref)).data();
    // The audit log is kept for years, so it never holds the whole number.
    const target = { targetType: "assisted_drafts", targetId: `***${input.phone.slice(-2)}` };
    const before = saved ? { displayName: saved["displayName"] } : {};

    if (input.action === "delete") {
      if (!saved) {
        throw new AppError("not-found");
      }
      await requireZone(context, saved["homeAreaId"]);
      tx.delete(ref);
      audit({ action: "worker_draft.delete", ...target, reason: input.reason, before });
      return { deleted: true };
    }

    await requireZone(context, input.homeAreaId);
    const owners = await tx.get(db.collection("users").where("phone", "==", input.phone).limit(5));
    if (owners.docs.some((user) => user.data()["hasWorkerProfile"] === true)) {
      throw new AppError("not-allowed-now", { fields: ["phone"] });
    }
    const { action: _, phone, hasAgreed: __, serviceIds, homeAreaId, radiusKm, ...rest } = input;
    // The worker starts with the limits of everybody who joins now.
    const limits = await readEntryLimits(context, phone, undefined, now);
    requireServices(serviceIds, null, limits);
    requireRadius(radiusKm, null, limits);
    const services = await servicesChanges(context, serviceIds);
    const area = await areaChanges(context, { homeAreaId, radiusKm });
    tx.set(ref, {
      phone,
      ...rest,
      ...services,
      ...area,
      createdBy: staff.uid,
      createdAt: saved?.["createdAt"] ?? now,
      updatedAt: now,
      expireAt: new Date(now.getTime() + KEEP_DAYS * 24 * 60 * 60 * 1000),
      schemaVersion: 1,
    });
    audit({
      action: "worker_draft.save",
      ...target,
      reason: "Prepared together with the worker, who agreed",
      before,
      after: { displayName: input.displayName, serviceIds, homeAreaId },
    });
    return { saved: true };
  },
};

const claimInput = z.strictObject({});

/** Fields of a draft that belong into the public record. */
const PUBLIC = [
  "displayName",
  "languages",
  "serviceIds",
  "primaryServiceId",
  "experienceYears",
  "visitChargePaise",
  "startingPricePaise",
  "about",
  "homeAreaId",
  "homeAreaName",
  "centroid",
  "radiusKm",
];

/**
 * The code by SMS proves that the number belongs to the worker. The profile is
 * still a draft: the worker checks it, adds a photo and sends it.
 */
export const claimAssistedDraftOptions: UserCallOptions<typeof claimInput> = {
  name: "claimAssistedDraft",
  access: "user",
  input: claimInput,
  rateLimit: "saveWorkerProfile",
  handler: async (context) => {
    const { db, tx, uid, now, caller } = context;
    if (!caller.phone) {
      throw new AppError("permission-denied");
    }
    const draftRef = db.doc(`assisted_drafts/${caller.phone}`);
    const draft = (await tx.get(draftRef)).data();
    const worker = (await tx.get(workerRef(context))).data();
    // Deleting old drafts can take a day longer than the date says.
    if (!draft || toMillis(draft["expireAt"]) <= now.getTime()) {
      throw new AppError("not-found");
    }
    if (worker) {
      throw new AppError("not-allowed-now", { fields: ["hasWorkerProfile"] });
    }
    const fields: WorkerData = Object.fromEntries(PUBLIC.map((field) => [field, draft[field]]));
    tx.create(workerRef(context), { ...newWorker(now), ...fields });
    tx.create(db.doc(`workers/${uid}/private/status`), newWorkerStatus(now));
    tx.set(db.doc(`workers/${uid}/private/contact`), {
      phone: caller.phone,
      whatsappPhone: draft["whatsappPhone"] ?? null,
      updatedAt: now,
      schemaVersion: 1,
    });
    tx.set(db.doc(`workers/${uid}/private/verification`), {
      assistedBy: draft["createdBy"],
      updatedAt: now,
      schemaVersion: 1,
    });
    tx.update(db.doc(`users/${uid}`), { hasWorkerProfile: true, updatedAt: now });
    tx.delete(draftRef);
    return { claimed: true };
  },
};

export const createAssistedDraft = secureCallable(createAssistedDraftOptions);
export const claimAssistedDraft = secureCallable(claimAssistedDraftOptions);
