import { createHash } from "node:crypto";
import type { Firestore, Transaction } from "firebase-admin/firestore";
import { toMillis, type WorkerData } from "../workers/worker_record.js";

const YEAR = 365 * 24 * 60 * 60 * 1000;
const KEEP_YEARS = 3;

/** The number itself is not kept, only a value to compare with. */
const path = (phone: string): string =>
  `restricted_phones/${createHash("sha256").update(phone).digest("hex")}`;

/**
 * Deleting an account must not lift a suspension. Null when the worker was in
 * good standing.
 */
export function restriction(
  phone: string,
  worker: WorkerData,
  status: WorkerData | undefined,
  now: Date,
): { path: string; data: WorkerData } | null {
  if (worker["accountStatus"] !== "suspended" && worker["accountStatus"] !== "banned") {
    return null;
  }
  const until = worker["accountStatus"] === "suspended" ? toMillis(status?.["suspendedUntil"]) : 0;
  return {
    path: path(phone),
    data: {
      kind: worker["accountStatus"],
      createdAt: now,
      expireAt: until > 0 ? new Date(until) : new Date(now.getTime() + KEEP_YEARS * YEAR),
      schemaVersion: 1,
    },
  };
}

export async function isRestricted(
  { db, tx, now }: { db: Firestore; tx: Transaction; now: Date },
  phone: string,
): Promise<boolean> {
  const saved = (await tx.get(db.doc(path(phone)))).data();
  return saved !== undefined && toMillis(saved["expireAt"]) > now.getTime();
}
