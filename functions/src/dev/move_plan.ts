import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { toMillis } from "../core/time.js";
import { endPlans } from "../plans/plan_jobs.js";
import { DAY } from "../subscriptions/periods.js";
import { remindWorkers, startScheduled } from "../subscriptions/lifecycle.js";

/**
 * Makes the plans of one worker look some days older, then runs the hourly
 * job. So reminders, grace and the end can be seen without waiting for weeks.
 */
async function main(): Promise<void> {
  const [phone = "", count = ""] = process.argv.slice(2);
  const digits = phone.replace(/\D/g, "").slice(-10);
  const days = Number(count);
  if (digits.length !== 10 || !Number.isInteger(days) || days < 0 || days > 400) {
    throw new Error("Use: bash scripts/move_plan.sh 9000020001 23");
  }
  initializeApp();
  const db = getFirestore();
  const now = new Date();
  const { uid } = await getAuth().getUserByPhoneNumber(`+91${digits}`);
  const earlier = (data: Record<string, unknown>, fields: string[]) =>
    Object.fromEntries(
      fields.flatMap((field) => (data[field] ? [[field, new Date(toMillis(data[field]) - days * DAY)]] : [])),
    );

  const batch = db.batch();
  const { docs } = await db.collection("subscriptions").where("workerId", "==", uid).get();
  for (const item of docs) {
    if (["active", "scheduled", "replaced"].includes(String(item.get("status")))) {
      batch.update(item.ref, earlier(item.data(), ["startsAt", "endsAt", "graceEndsAt", "valueFrom"]));
    }
  }
  const rights = await db.doc(`workers/${uid}/private/entitlement`).get();
  if (!rights.exists) {
    console.log("This worker has no plan yet.");
    return;
  }
  batch.update(rights.ref, earlier(rights.data()!, ["validUntil", "graceUntil"]));
  await batch.commit();

  const started = await startScheduled(db, now);
  const ended = await endPlans(db, now);
  const reminders = await remindWorkers(db, now);
  const after = (await rights.ref.get()).data()!;
  const left = (toMillis(after["validUntil"]) - now.getTime()) / DAY;
  console.log(`${days} days later: ${reminders} reminder(s), ${started} plan(s) started, ${ended.plans} ended.`);
  console.log(`Plan now: ${after["tier"]}, ${left > 0 ? `${left.toFixed(1)} days left` : `over for ${(-left).toFixed(1)} days`}.`);
}

main().catch((error: unknown) => {
  console.error(String(error));
  process.exitCode = 1;
});
