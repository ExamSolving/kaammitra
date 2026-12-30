import type { JobData } from "./enquiry_record.js";
import { BOOKING_RULES } from "./booking_rules.js";
import type { TimeSlot } from "./enquiry_rules.js";
import { slotEnd } from "./job_time.js";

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

/** Every field exists from the start. See change_booking.ts for the changes. */
export function newBooking(enquiryId: string, enquiry: JobData, now: Date): JobData {
  return {
    ...Object.fromEntries(COPIED.map((field) => [field, enquiry[field]])),
    // Missing in enquiries from before 30 December 2026.
    serviceName: enquiry["serviceName"] ?? null,
    enquiryId,
    scheduledDate: enquiry["preferredDate"],
    rescheduleProposal: null,
    rescheduleCount: 0,
    status: "confirmed",
    cancelledAt: null,
    cancelledBy: null,
    cancelReason: null,
    isLateCancel: false,
    finalAmountPaise: null,
    startedAt: null,
    workerDoneAt: null,
    completedAt: null,
    autoCompleteAt: null,
    completionType: null,
    disputedAt: null,
    disputeReason: null,
    reviewId: null,
    createdAt: now,
    updatedAt: now,
    schemaVersion: 1,
  };
}

/** Some days after the work, or after now when that is later. */
export function visibleUntil(now: Date, date: string, slot: TimeSlot): Date {
  const end = Math.max(now.getTime(), slotEnd(date, slot).getTime());
  return new Date(end + BOOKING_RULES.contactDays * 24 * 60 * 60 * 1000);
}

/** The history, for staff. */
export const newBookingEvent = (
  event: { type: string; actorId: string; actorRole: string; note?: string | null },
  now: Date,
): JobData => ({ ...event, note: event.note ?? null, at: now });

/** Phone numbers and address, for the two people of this job only. */
export function newBookingContact(
  enquiry: JobData,
  customer: JobData,
  worker: JobData | undefined,
  address: JobData,
  now: Date,
): JobData {
  return {
    participants: enquiry["participants"],
    customerPhone: customer["phone"] ?? null,
    workerPhone: worker?.["phone"] ?? null,
    line1: address["line1"],
    landmark: address["landmark"],
    areaId: address["areaId"],
    pincode: address["pincode"],
    geo: address["geo"] ?? null,
    visibleUntil: visibleUntil(now, String(enquiry["preferredDate"]), enquiry["timeSlot"] as TimeSlot),
    createdAt: now,
    schemaVersion: 1,
  };
}
