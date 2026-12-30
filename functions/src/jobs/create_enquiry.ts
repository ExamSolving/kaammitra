import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { blockBetween } from "../support/blocks.js";
import { zoneOf } from "../workers/review_queue.js";
import { publicText } from "../workers/worker_fields.js";
import { toMillis } from "../workers/worker_record.js";
import {
  expiryMessages,
  lockPath,
  openCount,
  prepareEnding,
  toWorker,
  withOpenCount,
} from "./enquiry_record.js";
import { ENQUIRY_RULES } from "./enquiry_rules.js";
import { answerDeadline, isPossibleTime } from "./job_time.js";

const DAY = 24 * 60 * 60 * 1000;

const enquiryInput = z.strictObject({
  workerId: z.string().regex(/^[A-Za-z0-9_-]{3,128}$/),
  serviceId: z.string().regex(/^[a-z][a-z0-9_]{2,40}$/),
  description: publicText(ENQUIRY_RULES.maxDescription).min(ENQUIRY_RULES.minDescription),
  /** From saveEnquiryPhoto. */
  photoIds: z.array(z.string().regex(/^[A-Za-z0-9-]{16,64}$/)).max(ENQUIRY_RULES.maxPhotos),
  preferredDate: z.iso.date(),
  timeSlot: z.enum(["morning", "afternoon", "evening"]),
  isUrgent: z.boolean(),
  /** One of the customer's saved addresses. */
  addressId: z.enum(["1", "2", "3", "4", "5"]),
  /** Started with "book again". Older apps do not send it. */
  isRepeat: z.boolean().default(false),
});

export const createEnquiryOptions: UserCallOptions<typeof enquiryInput> = {
  name: "createEnquiry",
  access: "user",
  input: enquiryInput,
  handler: async (context) => {
    const { input, db, tx, uid, now, user } = context;
    const { workerId, serviceId, preferredDate, timeSlot } = input;
    if (workerId === uid) {
      throw new AppError("not-allowed-now", { fields: ["workerId"] });
    }
    if (!isPossibleTime(now, preferredDate, timeSlot)) {
      throw new AppError("invalid-input", { fields: ["preferredDate"] });
    }

    // A second request for the same work leads to the first one.
    const lock = (await tx.get(db.doc(lockPath({ customerId: uid, workerId, serviceId })))).data();
    const earlierId = lock ? String(lock["enquiryId"]) : null;
    const earlier = earlierId ? (await tx.get(db.doc(`enquiries/${earlierId}`))).data() : undefined;
    let endEarlier: (() => void) | null = null;
    if (earlierId && earlier?.["status"] === "pending") {
      if (toMillis(earlier["expiresAt"]) > now.getTime()) {
        return { enquiryId: earlierId, isExisting: true };
      }
      // Its time is over, only the regular clean-up has not run yet.
      const { end } = await prepareEnding(context, earlierId, earlier);
      endEarlier = () => {
        end({ now, status: "expired", actorId: "system", actorRole: "system" });
        expiryMessages(earlier, earlierId).forEach(context.notify);
      };
    }

    const open = openCount(user) - (endEarlier ? 1 : 0);
    if (open >= ENQUIRY_RULES.maxOpen) {
      throw new AppError("not-allowed-now", { fields: ["openEnquiries"] });
    }
    const worker = (await tx.get(db.doc(`workers/${workerId}`))).data();
    const block = await blockBetween(context, uid, workerId);
    if (block === "own") {
      throw new AppError("not-allowed-now", { fields: ["blocked"] });
    }
    // Records from before the plans have no shown services yet.
    const shown = (worker?.["shownServiceIds"] ?? worker?.["serviceIds"] ?? []) as string[];
    if (block || worker?.["isListed"] !== true || !shown.includes(serviceId)) {
      throw new AppError("not-found");
    }
    const address = (await tx.get(db.doc(`users/${uid}/addresses/${input.addressId}`))).data();
    if (!address) {
      throw new AppError("invalid-input", { fields: ["addressId"] });
    }
    const areaId = String(address["areaId"]);
    if (!((worker["searchKeys"] ?? []) as string[]).includes(`${serviceId}|${areaId}`)) {
      throw new AppError("not-allowed-now", { fields: ["areaId"] });
    }
    const zoneId = await zoneOf(context, areaId);
    const serviceName = (await tx.get(db.doc(`services/${serviceId}`))).data()?.["name"] ?? null;
    await context.takeLimit("createEnquiry", {
      isHalf: now.getTime() - toMillis(user?.["createdAt"]) < DAY,
    });

    endEarlier?.();
    const ref = db.collection("enquiries").doc();
    const enquiryId = ref.path.slice("enquiries/".length);
    const expiresAt = answerDeadline(now, preferredDate, timeSlot);
    const enquiry = {
      customerId: uid,
      workerId,
      participants: [uid, workerId],
      customerFirstName: String(user?.["displayName"]).split(" ")[0],
      workerName: worker["displayName"],
      serviceId,
      /** For the messages to both people. */
      serviceName,
      areaId,
      zoneId,
      description: input.description,
      // Only the customer's own folder, whatever the app sends.
      photoPaths: input.photoIds.map((photoId) => `enquiries/${uid}/${photoId}.jpg`),
      preferredDate,
      timeSlot,
      isUrgent: input.isUrgent,
      status: "pending",
      declineReason: null,
      cancelReason: null,
      expiresAt,
      respondedAt: null,
      bookingId: null,
      /** A copy of the booking's state, for the lists. */
      bookingStatus: null,
      source: input.isRepeat ? "repeat" : "profile",
      createdAt: now,
      updatedAt: now,
      schemaVersion: 1,
    };
    tx.create(ref, enquiry);
    // Staff can search every collection named "private", so this has its own
    // name. Nobody but the customer may see the address before an answer.
    tx.create(db.doc(`enquiries/${enquiryId}/customer_only/address`), {
      customerId: uid,
      line1: address["line1"],
      landmark: address["landmark"],
      areaId,
      pincode: address["pincode"],
      geo: address["geo"] ?? null,
      createdAt: now,
      schemaVersion: 1,
    });
    tx.create(db.doc(`enquiries/${enquiryId}/events/created`), {
      type: "created",
      actorId: uid,
      actorRole: "customer",
      at: now,
      note: null,
    });
    tx.set(db.doc(lockPath(enquiry)), { enquiryId, expireAt: expiresAt });
    tx.update(db.doc(`users/${uid}`), withOpenCount(user, open + 1));
    context.notify({
      ...toWorker(enquiry, enquiryId),
      type: input.isUrgent ? "enquiry_urgent" : "enquiry_received",
      state: "created",
    });
    return { enquiryId, isExisting: false };
  },
};

export const createEnquiry = secureCallable(createEnquiryOptions);
