import type { DocumentData } from "firebase/firestore/lite";
import rules from "@shared/contracts/operation_rules.json";
import { toDate } from "@/lib/live";

export const OUTCOMES = rules.disputeOutcomes;

/** An enquiry, and the work that followed from it under the same ID. */
export interface Job {
  id: string;
  customerId: string;
  customerName: string;
  workerId: string;
  workerName: string;
  serviceId: string;
  areaId: string;
  zoneId: string | null;
  /** For example "pending" or "disputed": the state of the work, if there is any. */
  status: string;
  /** The agreed or wanted day, "2027-01-15". */
  date: string;
  slot: string;
  createdAt: Date | null;
}

export interface Enquiry extends Job {
  description: string;
  photoPaths: string[];
  isUrgent: boolean;
  expiresAt: Date | null;
  followedUpAt: Date | null;
  /** Why it was declined or cancelled. */
  reason: string | null;
}

export interface Booking extends Job {
  cancelledBy: string | null;
  cancelReason: string | null;
  cancelledAt: Date | null;
  disputeReason: string | null;
  disputedAt: Date | null;
  amountPaise: number | null;
}

const common = (id: string, data: DocumentData): Omit<Job, "status" | "date"> => ({
  id,
  customerId: data["customerId"],
  customerName: data["customerFirstName"] ?? "",
  workerId: data["workerId"],
  workerName: data["workerName"] ?? "",
  serviceId: data["serviceId"],
  areaId: data["areaId"],
  zoneId: data["zoneId"] ?? null,
  slot: data["timeSlot"],
  createdAt: toDate(data["createdAt"]),
});

export const toEnquiry = (id: string, data: DocumentData): Enquiry => ({
  ...common(id, data),
  status: data["bookingStatus"] ?? data["status"],
  date: data["preferredDate"],
  description: data["description"] ?? "",
  photoPaths: data["photoPaths"] ?? [],
  isUrgent: data["isUrgent"] === true,
  expiresAt: toDate(data["expiresAt"]),
  followedUpAt: toDate(data["followedUpAt"]),
  reason: data["declineReason"] ?? data["cancelReason"] ?? null,
});

export const toBooking = (id: string, data: DocumentData): Booking => ({
  ...common(id, data),
  status: data["status"],
  date: data["scheduledDate"],
  cancelledBy: data["cancelledBy"] ?? null,
  cancelReason: data["cancelReason"] ?? null,
  cancelledAt: toDate(data["cancelledAt"]),
  disputeReason: data["disputeReason"] ?? null,
  disputedAt: toDate(data["disputedAt"]),
  amountPaise: data["finalAmountPaise"] ?? null,
});

const MINUTE = 60_000;
export const minutesSince = (time: Date | null, now = Date.now()): number =>
  time ? Math.floor((now - time.getTime()) / MINUTE) : 0;

/** Waits too long, and nobody of the team has called yet. */
export const needsCall = (
  { createdAt, followedUpAt }: Pick<Enquiry, "createdAt" | "followedUpAt">,
  now = Date.now(),
): boolean => followedUpAt === null && minutesSince(createdAt, now) >= rules.minutesToFollowUp;

/** Urgent work first, then the one that waits longest. */
export const byWaiting = (a: Enquiry, b: Enquiry): number =>
  Number(b.isUrgent) - Number(a.isUrgent) || (a.createdAt?.getTime() ?? 0) - (b.createdAt?.getTime() ?? 0);

export interface Pair {
  key: string;
  first: Booking;
  count: number;
}

/** The same two people again and again can mean invented jobs. */
export function frequentPairs(jobs: Booking[], from = 3): Pair[] {
  const pairs = new Map<string, Pair>();
  for (const job of jobs) {
    const key = `${job.customerId} ${job.workerId}`;
    const pair = pairs.get(key);
    pairs.set(key, { key, first: pair?.first ?? job, count: (pair?.count ?? 0) + 1 });
  }
  return [...pairs.values()].filter(({ count }) => count >= from).sort((a, b) => b.count - a.count);
}
