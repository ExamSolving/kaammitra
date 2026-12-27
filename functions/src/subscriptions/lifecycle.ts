import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { notificationDocument, notificationPath, type NotificationInput } from "../core/notifications.js";
import type { NotificationType } from "../core/notification_texts.js";
import { toMillis } from "../core/time.js";
import { REFUND_RULES } from "../payments/refund_rules.js";
import { PLAN_RULES } from "../plans/plan_rules.js";
import { entitlementRef } from "../plans/rights.js";
import { loadPlaces, syncWorker } from "../workers/worker_listing.js";
import { DAY, entitlementOf, moveScheduled } from "./periods.js";

const AT_ONCE = 200;

const ownPlan = (uid: string, type: NotificationType, state: string): NotificationInput => ({
  uid,
  type,
  target: { kind: "own_plan", id: uid },
  state,
});

/** Starts smaller plans whose turn has come. Safe to repeat. */
export async function startScheduled(db: Firestore, now: Date): Promise<number> {
  const { docs } = await db
    .collection("subscriptions")
    .where("status", "==", "scheduled")
    .where("startsAt", "<=", now)
    .orderBy("startsAt")
    .limit(AT_ONCE)
    .get();
  const places = docs.length > 0 ? await loadPlaces(db) : [];
  let started = 0;
  for (const { id } of docs) {
    try {
      const uid = await db.runTransaction(async (tx) => {
        const ref = db.doc(`subscriptions/${id}`);
        const period = (await tx.get(ref)).data();
        if (period?.["status"] !== "scheduled" || toMillis(period["startsAt"]) > now.getTime()) {
          return null;
        }
        const workerId = String(period["workerId"]);
        const entitlement = (await tx.get(entitlementRef(db, workerId))).data();
        const user = (await tx.get(db.doc(`users/${workerId}`))).data();
        const before = db.doc(`subscriptions/${String(entitlement?.["subscriptionId"])}`);
        const earlier = entitlement ? (await tx.get(before)).data() : undefined;
        const validUntil = toMillis(entitlement?.["validUntil"]);
        if (validUntil > now.getTime()) {
          // The plan before it was extended, for example as a gift.
          moveScheduled({ db, tx }, { id, data: period }, new Date(validUntil), now);
          return null;
        }
        // A job that failed for days must not cost paid days.
        const isLate = now.getTime() - toMillis(period["startsAt"]) > PLAN_RULES.graceDays * DAY;
        const length = toMillis(period["endsAt"]) - toMillis(period["startsAt"]);
        const endsAt = isLate ? new Date(now.getTime() + length) : new Date(toMillis(period["endsAt"]));
        const running = {
          ...period,
          status: "active",
          ...(isLate && { startsAt: now, valueFrom: now }),
          endsAt,
          graceEndsAt: new Date(endsAt.getTime() + PLAN_RULES.graceDays * DAY),
        };
        if (earlier?.["status"] === "active") {
          tx.update(before, { status: "expired", updatedAt: now });
        }
        tx.set(ref, { ...running, updatedAt: now });
        tx.set(entitlementRef(db, workerId), entitlementOf(id, running, period["name"], now));
        if (user) {
          const message = ownPlan(workerId, "plan_started", `${id}_start`);
          tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
        }
        return workerId;
      });
      if (uid) {
        await syncWorker(db, uid, places, now);
        started += 1;
      }
    } catch (error) {
      logger.error("Scheduled plan could not be started", { id, error });
    }
  }
  return started;
}

/** Which reminder is due, or null. After a break only the most urgent one. */
export function dueReminder(endsAt: Date, sent: readonly number[], now: Date): number | null {
  const left = (endsAt.getTime() - now.getTime()) / DAY;
  const due = REFUND_RULES.reminderDays.filter((days) => left <= days);
  const next = due.at(-1);
  return next === undefined || sent.some((days) => days <= next) ? null : next;
}

const REMINDERS: Record<(typeof REFUND_RULES.reminderDays)[number], NotificationType> = {
  7: "plan_ending",
  3: "plan_ending",
  1: "plan_ending_tomorrow",
  0: "plan_grace",
};

/** 7, 3 and 1 days before the end, and at the end. Not when a plan follows. */
export async function remindWorkers(db: Firestore, now: Date): Promise<number> {
  const { docs } = await db
    .collection("subscriptions")
    .where("status", "==", "active")
    .where("endsAt", "<=", new Date(now.getTime() + REFUND_RULES.reminderDays[0] * DAY))
    .orderBy("endsAt")
    .limit(1000)
    .get();
  let count = 0;
  for (const { id } of docs) {
    try {
      const isSent = await db.runTransaction(async (tx) => {
        const ref = db.doc(`subscriptions/${id}`);
        const period = (await tx.get(ref)).data();
        if (period?.["status"] !== "active" || toMillis(period["graceEndsAt"]) <= now.getTime()) {
          return false;
        }
        const sent = (period["remindersSent"] ?? []) as number[];
        const days = dueReminder(new Date(toMillis(period["endsAt"])), sent, now);
        if (days === null) {
          return false;
        }
        const uid = String(period["workerId"]);
        const waiting = await tx.get(
          db.collection("subscriptions").where("workerId", "==", uid).where("status", "==", "scheduled").limit(1),
        );
        const user = (await tx.get(db.doc(`users/${uid}`))).data();
        tx.update(ref, { remindersSent: [...sent, days], updatedAt: now });
        if (!user || waiting.docs.length > 0) {
          return false;
        }
        const type = REMINDERS[days as keyof typeof REMINDERS];
        const message = ownPlan(uid, type, `${id}_${days}`);
        tx.set(db.doc(notificationPath(message)), notificationDocument(message, now));
        return true;
      });
      count += isSent ? 1 : 0;
    } catch (error) {
      logger.error("Reminder failed", { id, error });
    }
  }
  return count;
}
