import type { Firestore, Transaction } from "firebase-admin/firestore";
import { toMillis } from "../core/time.js";
import { entitlementRef } from "../plans/rights.js";
import { entitlementOf, moveScheduled, readPeriods } from "./periods.js";

type Data = Record<string, unknown>;

/**
 * Prepares to end a refunded period. The plan from before comes back if it
 * would still run, with its own end. Returns the writes, or null when there is
 * nothing to end any more.
 */
export async function prepareTakeBack(
  { db, tx }: { db: Firestore; tx: Transaction },
  subscriptionId: string,
  now: Date,
): Promise<{ uid: string; write(): void } | null> {
  const ref = db.doc(`subscriptions/${subscriptionId}`);
  const period = (await tx.get(ref)).data();
  if (!period || !["active", "scheduled"].includes(String(period["status"]))) {
    return null;
  }
  const uid = String(period["workerId"]);
  if (period["status"] === "scheduled") {
    return { uid, write: () => void tx.update(ref, { status: "cancelled", updatedAt: now }) };
  }
  const { entitlement, scheduled } = await readPeriods({ db, tx }, uid, now);
  if (entitlement?.["subscriptionId"] !== subscriptionId) {
    return null;
  }

  let earlier: { id: string; data: Data } | null = null;
  let id = subscriptionId;
  // A chain of renewals is short. The limit only stops a damaged one.
  for (let step = 0; step < 20; step += 1) {
    const { docs } = await tx.get(db.collection("subscriptions").where("replacedBy", "==", id).limit(1));
    const found = docs[0];
    if (!found) {
      break;
    }
    const data = found.data();
    if (data["status"] === "replaced" && toMillis(data["graceEndsAt"]) > now.getTime()) {
      earlier = { id: found.id, data };
      break;
    }
    id = found.id;
  }
  const plan = earlier ? (await tx.get(db.doc(`plans/${String(earlier.data["planId"])}`))).data() : undefined;

  return {
    uid,
    write() {
      tx.update(ref, { status: "cancelled", endsAt: now, graceEndsAt: now, updatedAt: now });
      if (earlier) {
        tx.update(db.doc(`subscriptions/${earlier.id}`), { status: "active", replacedBy: null, updatedAt: now });
        const name = earlier.data["name"] ?? plan?.["name"] ?? entitlement["name"];
        tx.set(entitlementRef(db, uid), entitlementOf(earlier.id, earlier.data, name, now));
      } else {
        tx.update(entitlementRef(db, uid), { validUntil: now, graceUntil: now, updatedAt: now });
      }
      const end = Math.max(now.getTime(), toMillis(earlier?.data["endsAt"]));
      moveScheduled({ db, tx }, scheduled, new Date(end), now);
    },
  };
}
