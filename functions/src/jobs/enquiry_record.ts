import type { Firestore, Transaction } from "firebase-admin/firestore";
import type { NotificationInput } from "../core/notifications.js";

export type JobData = Record<string, unknown>;

export interface Database {
  db: Firestore;
  tx: Transaction;
}

/** The two sides open different pages, so each has its own kind. */
export const toWorker = (enquiry: JobData, enquiryId: string) => ({
  uid: String(enquiry["workerId"]),
  target: { kind: "received_enquiry", id: enquiryId },
});
export const toCustomer = (enquiry: JobData, enquiryId: string) => ({
  uid: String(enquiry["customerId"]),
  target: { kind: "sent_enquiry", id: enquiryId },
});

export const lockPath = (enquiry: JobData): string =>
  `enquiry_locks/${String(enquiry["customerId"])}_${String(enquiry["workerId"])}_${String(enquiry["serviceId"])}`;

export const openCount = (user: JobData | null | undefined): number => {
  const count = (user?.["counters"] as JobData | undefined)?.["openEnquiries"];
  return typeof count === "number" && count > 0 ? count : 0;
};
export const withOpenCount = (user: JobData | null | undefined, openEnquiries: number) => ({
  counters: { lateCancels: 0, ...(user?.["counters"] as JobData | undefined), openEnquiries },
});

/** Shown only after this many, so that one missed request says little. */
const RATE_FROM = 5;

interface Ending {
  now: Date;
  status: "accepted" | "declined" | "expired" | "cancelled";
  actorId: string;
  actorRole: "customer" | "worker" | "system";
  changes?: JobData;
}

/**
 * Reads everything needed to close an enquiry. The returned function writes:
 * the state, the history, the free place for another enquiry, and how often
 * the worker answers.
 */
export async function prepareEnding({ db, tx }: Database, enquiryId: string, enquiry: JobData) {
  const customerRef = db.doc(`users/${String(enquiry["customerId"])}`);
  const workerRef = db.doc(`workers/${String(enquiry["workerId"])}`);
  const statsRef = db.doc(`workers/${String(enquiry["workerId"])}/private/stats`);
  const [customer, worker, stats] = await Promise.all(
    [customerRef, workerRef, statsRef].map(async (ref) => (await tx.get(ref)).data()),
  );

  return {
    customer,
    worker,
    end({ now, status, actorId, actorRole, changes }: Ending): void {
      tx.update(db.doc(`enquiries/${enquiryId}`), { ...changes, status, updatedAt: now });
      tx.set(db.doc(`enquiries/${enquiryId}/events/${status}`), {
        type: status,
        actorId,
        actorRole,
        at: now,
        note: changes?.["declineReason"] ?? changes?.["cancelReason"] ?? null,
      });
      tx.delete(db.doc(lockPath(enquiry)));
      if (customer) {
        tx.update(customerRef, withOpenCount(customer, Math.max(0, openCount(customer) - 1)));
      }
      // A cancelled request says nothing about the worker.
      if (status !== "cancelled" && worker) {
        const answered = Number(stats?.["answered"] ?? 0) + (status === "expired" ? 0 : 1);
        const missed = Number(stats?.["missed"] ?? 0) + (status === "expired" ? 1 : 0);
        tx.set(statsRef, { answered, missed, updatedAt: now, schemaVersion: 1 });
        if (answered + missed >= RATE_FROM) {
          // Changes the ranking through syncWorkerListing.
          tx.update(workerRef, {
            responseRate: Math.round((answered / (answered + missed)) * 100) / 100,
          });
        }
      }
    },
  };
}

/** What both sides hear when nobody answered in time. */
export const expiryMessages = (enquiry: JobData, enquiryId: string): NotificationInput[] => [
  { ...toCustomer(enquiry, enquiryId), type: "enquiry_expired", state: "expired" },
  { ...toWorker(enquiry, enquiryId), type: "enquiry_missed", state: "expired" },
];
