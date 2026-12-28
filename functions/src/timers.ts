import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { eraseDueAccounts } from "./accounts/account_deletion.js";
import { firebaseAccountServices } from "./accounts/account_services.js";
import { firestore } from "./core/callable.js";
import { closeForgotten, completeUnanswered, remindWorkers } from "./jobs/booking_jobs.js";
import { deleteOldPhotos, expireOldEnquiries } from "./jobs/enquiry_jobs.js";
import { liftEndedBlocks } from "./operations/account_status.js";
import { countRecentDays } from "./operations/daily_stats.js";
import { runPlanLifecycle } from "./plans/plan_jobs.js";
import { checkAllRatings } from "./reviews/check_ratings.js";
import { syncAllWorkers } from "./workers/worker_listing.js";

/** One piece of work. All are safe to repeat. */
export interface Step {
  name: string;
  /** Hour of the day in India. Without it, the step runs every time. */
  hour?: number;
  run(db: Firestore, now: Date): Promise<unknown>;
}

export const QUARTER_HOUR: Step[] = [{ name: "Enquiries closed", run: expireOldEnquiries }];

export const HOUR: Step[] = [
  { name: "Bookings completed", run: completeUnanswered },
  { name: "Blocks ended", run: liftEndedBlocks },
  { name: "Plans checked", run: runPlanLifecycle },
  { name: "Workers reminded", hour: 9, run: remindWorkers },
  { name: "Forgotten bookings closed", hour: 9, run: closeForgotten },
];

/** The ranking needs the right ratings, so it comes after them. */
export const NIGHT: Step[] = [
  { name: "Days counted", run: countRecentDays },
  { name: "Ratings checked", run: checkAllRatings },
  { name: "Ranking refreshed", run: syncAllWorkers },
  { name: "Old enquiry photos deleted", run: (_, now) => deleteOldPhotos(now) },
  { name: "Accounts erased", run: (db, now) => eraseDueAccounts(db, firebaseAccountServices, now) },
];

const inIndia = new Intl.DateTimeFormat("en-GB", { hour: "2-digit", hourCycle: "h23", timeZone: "Asia/Kolkata" });

/** One after another. A step that fails is reported and stops no other. */
export async function runSteps(steps: Step[], db: Firestore, now: Date): Promise<string[]> {
  const failed: string[] = [];
  for (const { name, hour, run } of steps) {
    if (hour !== undefined && hour !== Number(inIndia.format(now))) {
      continue;
    }
    try {
      logger.info(name, { result: (await run(db, now)) ?? null });
    } catch (error) {
      // An error, so that the alert for errors reports it.
      logger.error("Scheduled work failed", { name, error });
      failed.push(name);
    }
  }
  return failed;
}

const timer = (schedule: string, steps: Step[], timeoutSeconds: number) =>
  onSchedule({ schedule, timeZone: "Asia/Kolkata", timeoutSeconds, maxInstances: 1 }, async () => {
    await runSteps(steps, firestore(), new Date());
  });

export const everyQuarterHour = timer("*/15 * * * *", QUARTER_HOUR, 300);
/** At half past, so workers get their reminder at 9:30. */
export const everyHour = timer("30 * * * *", HOUR, 1800);
export const everyNight = timer("20 0 * * *", NIGHT, 1800);
