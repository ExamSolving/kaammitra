import { AppError } from "../core/errors.js";
import type { StaffContext } from "../core/secure_call.js";
import { coversZone } from "../core/staff.js";
import { prepareQueue, zoneOf } from "./review_queue.js";
import { newWorkerStatus, type WorkerData } from "./worker_record.js";

/** Each has a message to the worker. */
type WorkerDecision =
  | "approved"
  | "changes_requested"
  | "rejected"
  | "changes_approved"
  | "changes_refused"
  | "suspended"
  | "banned"
  | "reinstated"
  | "appeal_refused";

/** Everything staff decisions need, read before the first write. */
export async function openWorker(context: StaffContext<unknown>, uid: string) {
  const { db, tx, staff } = context;
  const ref = db.doc(`workers/${uid}`);
  const statusRef = db.doc(`workers/${uid}/private/status`);
  const verificationRef = db.doc(`workers/${uid}/private/verification`);
  const [worker, status, verification] = await Promise.all(
    [ref, statusRef, verificationRef].map(async (item) => (await tx.get(item)).data()),
  );
  if (!worker) {
    throw new AppError("not-found");
  }
  await requireZone(context, worker["homeAreaId"]);
  const saveQueue = await prepareQueue(context, uid, worker["homeAreaId"]);

  return {
    worker,
    status: status ?? {},
    verification: verification ?? {},
    staff,
    /** Saves all parts together, with the queue, the audit log and a message. */
    save(changes: {
      worker?: WorkerData;
      status: WorkerData;
      verification?: WorkerData;
      action: WorkerDecision;
      reason: string;
      /** Extra values for the audit log, never private ones. */
      details?: WorkerData;
    }): void {
      const { now, requestId } = context;
      const after = { ...worker, ...changes.worker };
      const statusAfter = { ...status, ...changes.status };
      if (changes.worker) {
        tx.update(ref, { ...changes.worker, updatedAt: now });
      }
      // Not merged: an empty group of pending changes must replace the old one.
      if (status) {
        tx.update(statusRef, { ...changes.status, updatedAt: now });
      } else {
        tx.set(statusRef, { ...newWorkerStatus(now), ...changes.status });
      }
      if (changes.verification) {
        tx.set(
          verificationRef,
          { ...changes.verification, updatedAt: now, schemaVersion: 1 },
          { merge: true },
        );
      }
      saveQueue(after, statusAfter, now);
      context.audit({
        action: `worker.${changes.action}`,
        targetType: "workers",
        targetId: uid,
        reason: changes.reason,
        before: summary(worker, worker),
        after: { ...summary(after, worker), ...changes.details },
      });
      context.notify({
        uid,
        type: `worker_${changes.action}`,
        target: { kind: "worker", id: uid },
        // Each decision is its own event; the same request never repeats it.
        state: requestId,
      });
    },
  };
}

/** Moderators can be limited to some towns. */
export async function requireZone(context: StaffContext<unknown>, areaId: unknown): Promise<void> {
  if (context.staff.zoneIds.length === 0) {
    return;
  }
  const zoneId = await zoneOf(context, areaId);
  if (zoneId === null || !coversZone(context.staff, zoneId)) {
    throw new AppError("permission-denied", { fields: ["zoneId"] });
  }
}

/** The states, and every other public value that this decision changed. */
function summary(record: WorkerData, before: WorkerData): WorkerData {
  const always = ["verificationStatus", "accountStatus", "isListed"];
  const reviewed = ["displayName", "serviceIds", "photoPath"];
  return Object.fromEntries(
    [...always, ...reviewed.filter((field) => field in before)].map((field) => [
      field,
      record[field] ?? null,
    ]),
  );
}
