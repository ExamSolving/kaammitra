import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { firestore } from "../core/callable.js";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import { remindWorkers, startScheduled } from "../subscriptions/lifecycle.js";
import { loadPlaces, syncAllWorkers, syncWorker } from "../workers/worker_listing.js";
import { toMillis } from "../workers/worker_record.js";
import { configRef, entitlementRef } from "./rights.js";

const AT_ONCE = 200;

/**
 * Ends what is over. Rights are compared with the time everywhere, so this job
 * only brings search and photos up to date and tells the worker. Safe to repeat.
 */
export async function endPlans(db: Firestore, now: Date): Promise<{ plans: number; trial: boolean }> {
  const { docs } = await db
    .collection("subscriptions")
    .where("status", "==", "active")
    .where("graceEndsAt", "<=", now)
    .orderBy("graceEndsAt")
    .limit(AT_ONCE)
    .get();
  const places = docs.length > 0 ? await loadPlaces(db) : [];
  let plans = 0;
  for (const { id } of docs) {
    // One by one, so a single broken record cannot stop the others.
    try {
      const uid = await db.runTransaction(async (tx) => {
        const ref = db.doc(`subscriptions/${id}`);
        const period = (await tx.get(ref)).data();
        if (period?.["status"] !== "active" || toMillis(period["graceEndsAt"]) > now.getTime()) {
          return null;
        }
        const workerId = String(period["workerId"]);
        const entitlement = (await tx.get(entitlementRef(db, workerId))).data();
        const user = (await tx.get(db.doc(`users/${workerId}`))).data();
        tx.update(ref, { status: "expired", updatedAt: now });
        if (user && entitlement?.["subscriptionId"] === id) {
          const message: NotificationInput = {
            uid: workerId,
            type: "plan_ended",
            target: { kind: "own_plan", id: workerId },
            state: id,
          };
          tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
        }
        return workerId;
      });
      if (uid) {
        await syncWorker(db, uid, places, now);
        plans += 1;
      }
    } catch (error) {
      logger.error("Plan could not be ended", { id, error });
    }
  }

  const config = (await configRef(db).get()).data()?.["plans"] as Record<string, unknown> | undefined;
  const trial =
    config?.["isOn"] === true && config["trialDone"] === false && toMillis(config["trialUntil"]) <= now.getTime();
  if (trial) {
    await syncAllWorkers(db, now);
    // Only after the work, so an interruption means another try.
    await configRef(db).set({ plans: { trialDone: true } }, { merge: true });
  }
  return { plans, trial };
}

const inIndia = new Intl.DateTimeFormat("en-GB", { hour: "2-digit", hourCycle: "h23", timeZone: "Asia/Kolkata" });

/** Nobody gets a reminder at night. The next hour in the morning sends it. */
export const isDaytime = (now: Date): boolean => {
  const hour = Number(inIndia.format(now));
  return hour >= 9 && hour < 20;
};

export const runSubscriptionLifecycle = onSchedule(
  { schedule: "5 * * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 540, maxInstances: 1 },
  async () => {
    const [db, now] = [firestore(), new Date()];
    // First the plans that follow, so nobody falls back to the free plan between.
    const started = await startScheduled(db, now);
    const ended = await endPlans(db, now);
    const reminders = isDaytime(now) ? await remindWorkers(db, now) : 0;
    logger.info("Plans checked", { started, ...ended, reminders });
  },
);
