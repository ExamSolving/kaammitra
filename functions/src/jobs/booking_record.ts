import type { JobData } from "./enquiry_record.js";
import type { TimeSlot } from "./enquiry_rules.js";
import { slotEnd } from "./job_time.js";

const CONTACT_DAYS = 7;

const COPIED = [
  "customerId",
  "workerId",
  "participants",
  "customerFirstName",
  "workerName",
  "serviceId",
  "areaId",
  "zoneId",
  "timeSlot",
] as const;

/** Every field exists from the start. Module M12 changes the state. */
export function newBooking(enquiryId: string, enquiry: JobData, now: Date): JobData {
  return {
    ...Object.fromEntries(COPIED.map((field) => [field, enquiry[field]])),
    enquiryId,
    scheduledDate: enquiry["preferredDate"],
    rescheduleProposal: null,
    status: "confirmed",
    cancelledBy: null,
    cancelReason: null,
    isLateCancel: false,
    finalAmountPaise: null,
    startedAt: null,
    workerDoneAt: null,
    completedAt: null,
    autoCompleteAt: null,
    completionType: null,
    reviewId: null,
    createdAt: now,
    updatedAt: now,
    schemaVersion: 1,
  };
}

/** Phone numbers and address, for the two people of this job only. */
export function newBookingContact(
  enquiry: JobData,
  customer: JobData,
  worker: JobData | undefined,
  address: JobData,
  now: Date,
): JobData {
  const end = slotEnd(String(enquiry["preferredDate"]), enquiry["timeSlot"] as TimeSlot);
  return {
    participants: enquiry["participants"],
    customerPhone: customer["phone"] ?? null,
    workerPhone: worker?.["phone"] ?? null,
    line1: address["line1"],
    landmark: address["landmark"],
    areaId: address["areaId"],
    pincode: address["pincode"],
    geo: address["geo"] ?? null,
    visibleUntil: new Date(end.getTime() + CONTACT_DAYS * 24 * 60 * 60 * 1000),
    createdAt: now,
    schemaVersion: 1,
  };
}
