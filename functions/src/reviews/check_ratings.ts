import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { firestore } from "../core/callable.js";
import type { WorkerData } from "../workers/worker_record.js";
import { changeTotals, countedStars } from "./rating_totals.js";

const DAY = 24 * 60 * 60 * 1000;
/** Totals change only together with a review, so older ones need no new look. */
const LOOK_BACK_DAYS = 3;
const TOTALS = ["ratingBreakdown", "ratingCount", "ratingAvg"] as const;

/**
 * Counts the published reviews again for every worker whose reviews changed in
 * the last days. A difference would be a mistake in our code: it is repaired
 * and reported.
 */
export async function repairRatings(
  db: Firestore,
  now: Date,
): Promise<{ checked: number; repaired: string[] }> {
  const changed = await db
    .collection("reviews")
    .where("updatedAt", ">=", new Date(now.getTime() - LOOK_BACK_DAYS * DAY))
    .get();
  const workerIds = new Set(changed.docs.map((review) => String(review.data()["workerId"])));
  const repaired: string[] = [];
  for (const workerId of workerIds) {
    if (await repairWorker(db, workerId)) {
      repaired.push(workerId);
    }
  }
  return { checked: workerIds.size, repaired };
}

async function repairWorker(db: Firestore, workerId: string): Promise<boolean> {
  const ref = db.doc(`workers/${workerId}`);
  return db.runTransaction(async (tx) => {
    const worker = (await tx.get(ref)).data();
    const reviews = await tx.get(
      db.collection("reviews").where("workerId", "==", workerId).where("status", "==", "published"),
    );
    if (!worker) {
      return false;
    }
    let right: WorkerData = changeTotals({}, { remove: null, add: null });
    for (const review of reviews.docs) {
      right = changeTotals(right, { remove: null, add: countedStars(review.data()) });
    }
    if (TOTALS.every((field) => isSame(worker[field], right[field]))) {
      return false;
    }
    // Changes the ranking through syncWorkerListing.
    tx.update(ref, right);
    return true;
  });
}

/** Firestore gives the fields of a group back in any order. */
function isSame(saved: unknown, right: unknown): boolean {
  if (typeof right !== "object" || right === null) {
    return saved === right;
  }
  const group = (saved ?? {}) as Record<string, unknown>;
  return Object.entries(right).every(([key, value]) => group[key] === value);
}

export const checkRatings = onSchedule(
  { schedule: "50 2 * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 540, maxInstances: 1 },
  async () => {
    const { checked, repaired } = await repairRatings(firestore(), new Date());
    logger.info("Ratings checked", { checked });
    if (repaired.length > 0) {
      // An error, so that the alert for errors reports it.
      logger.error("Ratings were wrong and are repaired", { workers: repaired });
    }
  },
);
