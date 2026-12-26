import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { z } from "zod";
import { firestore, secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { coversZone } from "../core/staff.js";
import { indiaDate } from "../jobs/job_time.js";
import { OPERATION_RULES } from "./operation_rules.js";

const DAY = 24 * 60 * 60 * 1000;
/** Every town together. */
export const ALL_ZONES = "all";
/** An enquiry can get its answer some days later, so older days change too. */
const DAYS_AGAIN = 7;

type Data = Record<string, unknown>;

/** The columns of the table and of the file, in this order. */
export const STAT_FIELDS = [
  "newCustomers",
  "newWorkers",
  "listedWorkers",
  "contacts",
  "enquiries",
  "accepted",
  "declined",
  "expired",
  "completed",
  "cancelled",
  "disputed",
  "reviews",
  "reports",
] as const;
type Counts = Record<(typeof STAT_FIELDS)[number], number>;

const noCounts = (): Counts => Object.fromEntries(STAT_FIELDS.map((field) => [field, 0])) as Counts;

/**
 * Counts one day for each town. Enquiries are counted on the day they were
 * sent, with the answer they have now. Work is counted on the day it ended.
 */
export async function countDay(db: Firestore, date: string, now: Date): Promise<void> {
  const from = new Date(`${date}T00:00:00+05:30`);
  const to = new Date(from.getTime() + DAY);
  const inDay = async (collection: string, field: string): Promise<Data[]> => {
    const { docs } = await db.collection(collection).where(field, ">=", from).where(field, "<", to).get();
    return docs.map((doc) => doc.data());
  };
  const [areas, users, workers, contacts, enquiries, completed, cancelled, disputed, reviews, reports] =
    await Promise.all([
      db.collection("service_areas").where("type", "==", "locality").get(),
      inDay("users", "createdAt"),
      inDay("workers", "createdAt"),
      inDay("worker_contacts", "createdAt"),
      inDay("enquiries", "createdAt"),
      inDay("bookings", "completedAt"),
      inDay("bookings", "cancelledAt"),
      inDay("bookings", "disputedAt"),
      inDay("reviews", "createdAt"),
      inDay("reports", "createdAt"),
    ]);
  const zoneOf = new Map(areas.docs.map((area) => [area.id, String(area.data()["zoneId"])]));
  const zones = new Map<string, Counts>([[ALL_ZONES, noCounts()]]);
  for (const zoneId of zoneOf.values()) zones.set(zoneId, noCounts());

  const add = (field: keyof Counts, items: Data[]) => {
    for (const item of items) {
      const zoneId = item["zoneId"] ?? zoneOf.get(String(item["homeAreaId"]));
      zones.get(ALL_ZONES)![field] += 1;
      const zone = zones.get(String(zoneId));
      if (zone) zone[field] += 1;
    }
  };
  add("newCustomers", users);
  add("newWorkers", workers);
  add("contacts", contacts);
  add("enquiries", enquiries);
  for (const status of ["accepted", "declined", "expired"] as const) {
    add(status, enquiries.filter((item) => item["status"] === status));
  }
  add("completed", completed.filter((item) => item["status"] === "completed"));
  add("cancelled", cancelled);
  add("disputed", disputed);
  add("reviews", reviews);
  add("reports", reports);

  // Nobody knows later how many workers were visible, so it is saved only on
  // the day itself and in the night after it.
  const isRecent = now.getTime() - to.getTime() < DAY / 4;
  if (isRecent) {
    const listed = await db.collection("workers").where("isListed", "==", true).get();
    add("listedWorkers", listed.docs.map((doc) => doc.data()));
  }
  await Promise.all(
    [...zones].map(async ([zoneId, counts]) => {
      const { listedWorkers, ...rest } = counts;
      await db.doc(`stats/daily_${date}_${zoneId}`).set(
        { date, zoneId, ...rest, ...(isRecent && { listedWorkers }), updatedAt: now, schemaVersion: 1 },
        { merge: true },
      );
    }),
  );
}

/** Today and the days before it. */
export async function countRecentDays(db: Firestore, now: Date): Promise<void> {
  for (let back = 0; back <= DAYS_AGAIN; back += 1) {
    await countDay(db, indiaDate(new Date(now.getTime() - back * DAY)), now);
  }
}

export const refreshStatsOptions: StaffCallOptions<z.ZodObject> = {
  name: "refreshStats",
  access: "staff",
  permission: "analytics.view",
  input: z.strictObject({}),
  rateLimit: "refreshStats",
  // It changes nothing that anybody entered.
  requiresAudit: false,
  handler: async ({ afterCommit, db, now }) => {
    afterCommit(() => countRecentDays(db, now), { isRequired: true });
    return { counted: true };
  },
};

const exportInput = z
  .strictObject({ from: z.iso.date(), to: z.iso.date(), zoneId: z.string().max(80) })
  .refine(({ from, to }) => from <= to && Date.parse(to) - Date.parse(from) < OPERATION_RULES.maxExportDays * DAY, {
    path: ["to"],
  });

/** Totals as a table for Excel. No names or numbers of people. */
export const exportReportOptions: StaffCallOptions<typeof exportInput> = {
  name: "exportReport",
  access: "staff",
  permission: "reports.export",
  input: exportInput,
  handler: async (context) => {
    const { input, db, tx, staff } = context;
    if (staff.zoneIds.length > 0 && (input.zoneId === ALL_ZONES || !coversZone(staff, input.zoneId))) {
      throw new AppError("permission-denied", { fields: ["zoneId"] });
    }
    const { docs } = await tx.get(
      db
        .collection("stats")
        .where("zoneId", "==", input.zoneId)
        .where("date", ">=", input.from)
        .where("date", "<=", input.to)
        .orderBy("date"),
    );
    const lines = docs.map((doc) => {
      const data = doc.data();
      return [data["date"], ...STAT_FIELDS.map((field) => data[field] ?? "")].join(",");
    });
    context.audit({
      action: "report.export",
      targetType: "stats",
      targetId: input.zoneId,
      reason: `${input.from} – ${input.to}`,
      after: { days: lines.length },
    });
    return { csv: [["date", ...STAT_FIELDS].join(","), ...lines].join("\r\n"), days: lines.length };
  },
};

export const refreshStats = secureCallable(refreshStatsOptions, { timeoutSeconds: 300 });
export const exportReport = secureCallable(exportReportOptions);
export const aggregateDailyStats = onSchedule(
  { schedule: "20 0 * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 540, maxInstances: 1 },
  async () => {
    await countRecentDays(firestore(), new Date());
    logger.info("Days counted");
  },
);
