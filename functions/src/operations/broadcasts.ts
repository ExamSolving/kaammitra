import type { Firestore, QueryDocumentSnapshot } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { z } from "zod";
import { firestore, isEmulator, secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { coversZone } from "../core/staff.js";
import { indiaDate } from "../jobs/job_time.js";
import { indianMobile, publicText } from "../workers/worker_fields.js";
import { OPERATION_RULES } from "./operation_rules.js";

const RULES = OPERATION_RULES.broadcast;
const DAY = 24 * 60 * 60 * 1000;
const KEEP_DAYS = 90;
const AT_ONCE = 200;

type Data = Record<string, unknown>;

const both = (max: number) =>
  z.strictObject({ en: publicText(max).min(3), hi: publicText(max).min(3).regex(/[\u0900-\u097f]/) });
const words = { title: both(RULES.maxTitle), body: both(RULES.maxBody) };

const broadcastInput = z.discriminatedUnion("action", [
  /** To one phone first, to see how it looks. */
  z.strictObject({ action: z.literal("test"), ...words, phone: indianMobile }),
  z.strictObject({
    action: z.literal("send"),
    ...words,
    mode: z.enum(["all", "customer", "worker"]),
    /** Empty means every town. */
    zoneIds: z.array(z.string().max(80)).max(50),
    reason: z.string().trim().min(3).max(200),
  }),
]);

/** The words come from staff, everything else is like other messages. */
const newsDocument = (id: string, { title, body }: Data, now: Date): Data => ({
  type: "news",
  title,
  body,
  target: { kind: "news", id },
  params: {},
  category: "marketing",
  readAt: null,
  createdAt: now,
  expireAt: new Date(now.getTime() + KEEP_DAYS * DAY),
  schemaVersion: 1,
});

/**
 * News for people who switched on "Offers and news". At most one a day, never
 * at night.
 */
export const sendBroadcastOptions = (
  checksTime = !isEmulator,
): StaffCallOptions<typeof broadcastInput> => ({
  name: "sendBroadcast",
  access: "staff",
  permission: "broadcasts.send",
  input: broadcastInput,
  handler: async (context) => {
    const { input, db, tx, now, staff, requestId } = context;
    const { title, body } = input;
    if (input.action === "test") {
      const { docs } = await tx.get(db.collection("users").where("phone", "==", input.phone).limit(1));
      const user = docs[0]?.data();
      if (!docs[0] || user?.["accountStatus"] !== "active") {
        throw new AppError("not-found", { fields: ["phone"] });
      }
      if (user["marketingOptIn"] !== true) {
        throw new AppError("not-allowed-now", { fields: ["marketingOptIn"] });
      }
      const id = `test_${requestId}`;
      tx.set(db.doc(`users/${docs[0].id}/notifications/news_${id}`), newsDocument(id, { title, body }, now));
      context.audit({
        action: "broadcast.test",
        targetType: "users",
        targetId: docs[0].id,
        reason: title.en,
      });
      return { status: "sent" };
    }

    const hour = new Date(now.getTime() + 5.5 * 60 * 60 * 1000).getUTCHours();
    if (checksTime && (hour < RULES.fromHour || hour >= RULES.toHour)) {
      throw new AppError("not-allowed-now", { fields: ["hour"] });
    }
    const isEverywhere = input.zoneIds.length === 0;
    if (staff.zoneIds.length > 0 && (isEverywhere || !input.zoneIds.every((zoneId) => coversZone(staff, zoneId)))) {
      throw new AppError("permission-denied", { fields: ["zoneId"] });
    }
    // The day is the ID, so there can never be a second one.
    const id = indiaDate(now);
    const ref = db.doc(`broadcasts/${id}`);
    if ((await tx.get(ref)).data()) {
      throw new AppError("not-allowed-now", { fields: ["broadcastToday"] });
    }
    tx.create(ref, {
      title,
      body,
      audience: { mode: input.mode, zoneIds: input.zoneIds },
      status: "sending",
      sentCount: 0,
      createdBy: { uid: staff.uid, name: staff.displayName },
      createdAt: now,
      sentAt: null,
      schemaVersion: 1,
    });
    context.audit({
      action: "broadcast.send",
      targetType: "broadcasts",
      targetId: id,
      reason: input.reason,
      after: { title: title.en, mode: input.mode, zoneIds: input.zoneIds },
    });
    return { status: "sending", broadcastId: id };
  },
});

/** Writes the message into every list; the push message follows by itself. */
export async function deliverBroadcast(db: Firestore, id: string, now: Date): Promise<number> {
  const ref = db.doc(`broadcasts/${id}`);
  const broadcast = (await ref.get()).data();
  if (broadcast?.["status"] !== "sending") {
    return 0;
  }
  const { mode, zoneIds } = broadcast["audience"] as { mode: string; zoneIds: string[] };
  const zones = new Map<string, unknown>();
  if (zoneIds.length > 0) {
    const areas = await db.collection("service_areas").where("type", "==", "locality").get();
    areas.docs.forEach((area) => zones.set(area.id, area.data()["zoneId"]));
  }
  const isMeant = (user: Data) =>
    user["accountStatus"] === "active" &&
    (mode === "all" || user["activeMode"] === mode) &&
    (zoneIds.length === 0 || zoneIds.includes(String(zones.get(String(user["homeAreaId"])))));

  const everybody = db.collection("users").where("marketingOptIn", "==", true).orderBy("createdAt");
  let sentCount = 0;
  let last: QueryDocumentSnapshot | undefined;
  do {
    const { docs } = await (last ? everybody.startAfter(last) : everybody).limit(AT_ONCE).get();
    const people = docs.filter((user) => isMeant(user.data()));
    await Promise.all(
      people.map((user) =>
        db.doc(`users/${user.id}/notifications/news_${id}`).set(newsDocument(id, broadcast, now)),
      ),
    );
    sentCount += people.length;
    last = docs.length < AT_ONCE ? undefined : docs.at(-1);
  } while (last);
  await ref.update({ status: "sent", sentCount, sentAt: new Date() });
  return sentCount;
}

export const sendBroadcast = secureCallable(sendBroadcastOptions());
export const deliverNews = onDocumentCreated(
  { document: "broadcasts/{broadcastId}", timeoutSeconds: 540, maxInstances: 1 },
  async ({ params }) => {
    const db = firestore();
    try {
      logger.info("News sent", { count: await deliverBroadcast(db, params.broadcastId, new Date()) });
    } catch (error) {
      logger.error("News could not be sent", { id: params.broadcastId, error });
      await db.doc(`broadcasts/${params.broadcastId}`).update({ status: "failed" });
    }
  },
);
