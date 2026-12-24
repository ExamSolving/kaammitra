import type { Firestore, Transaction } from "firebase-admin/firestore";
import type { WorkerData } from "./worker_record.js";

/** What staff have to decide about a worker. At most one thing at a time. */
export type QueueKind = "new" | "changes" | "appeal";

export function queueKind(worker: WorkerData, status: WorkerData): QueueKind | null {
  if (worker["accountStatus"] === "suspended" || worker["accountStatus"] === "banned") {
    return status["appealStatus"] === "open" ? "appeal" : null;
  }
  if (worker["verificationStatus"] === "submitted") {
    return "new";
  }
  const pending = (status["pendingChanges"] ?? {}) as WorkerData;
  return worker["verificationStatus"] === "approved" && Object.keys(pending).length > 0
    ? "changes"
    : null;
}

/**
 * Keeps `worker_reviews/{uid}` in step with the worker. Reads now, and returns
 * the function that writes after all other reads.
 */
export async function prepareQueue(
  { db, tx }: { db: Firestore; tx: Transaction },
  uid: string,
  homeAreaId: unknown,
): Promise<(worker: WorkerData, status: WorkerData, now: Date) => void> {
  const ref = db.doc(`worker_reviews/${uid}`);
  const zoneId = await zoneOf({ db, tx }, homeAreaId);
  const saved = (await tx.get(ref)).data();
  return (worker, status, now) => {
    const kind = queueKind(worker, status);
    if (kind) {
      tx.set(ref, {
        kind,
        displayName: worker["displayName"],
        serviceIds: worker["serviceIds"],
        homeAreaId: worker["homeAreaId"],
        zoneId,
        // Correcting a detail must not cost the place in the queue.
        since: saved?.["kind"] === kind ? saved["since"] : now,
        schemaVersion: 1,
      });
    } else if (saved) {
      tx.delete(ref);
    }
  };
}

/** The town of a locality, or null when the worker has not chosen one yet. */
export async function zoneOf(
  { db, tx }: { db: Firestore; tx: Transaction },
  areaId: unknown,
): Promise<string | null> {
  if (typeof areaId !== "string") {
    return null;
  }
  const zoneId: unknown = (await tx.get(db.doc(`service_areas/${areaId}`))).data()?.["zoneId"];
  return typeof zoneId === "string" ? zoneId : null;
}
