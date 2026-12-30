import type { Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";

/** Created on the phone by Notifications.kt. */
export type PushChannel = "jobs" | "updates" | "news";

/** What a phone shows. The data only says which page to open. */
export interface PushMessage {
  token: string;
  title: string;
  body: string;
  data: Record<string, string>;
  /** People can silence each channel in the phone's settings. */
  channel: PushChannel;
}

/** "gone" means that this app was removed or signed out. */
export type PushResult = "sent" | "gone" | "failed";

export interface PushSender {
  send(messages: PushMessage[]): Promise<PushResult[]>;
}

const DAY = 24 * 60 * 60 * 1000;
export const FORGET_AFTER_DAYS = 60;
/** A person has one or two phones. More would be a mistake or misuse. */
const MAX_DEVICES = 5;

/** Google is sometimes busy for a moment. A job request must not get lost then. */
const RETRY_AFTER = [1_000, 4_000];

const channelOf = (kind: string, category: unknown): PushChannel =>
  category === "marketing" || kind === "news" ? "news" : kind.endsWith("_enquiry") ? "jobs" : "updates";

/** Sends again what failed. A phone that has the message already just replaces it. */
async function sendReliably(
  sender: PushSender,
  messages: PushMessage[],
  wait: (ms: number) => Promise<unknown>,
): Promise<PushResult[]> {
  const attempt = async (part: PushMessage[]): Promise<PushResult[]> => {
    try {
      return await sender.send(part);
    } catch (error) {
      logger.warn("Push failed", { error: String(error) });
      return part.map(() => "failed");
    }
  };
  const results = await attempt(messages);
  for (const pause of RETRY_AFTER) {
    const failed = messages.flatMap((_, index) => (results[index] === "failed" ? [index] : []));
    if (failed.length === 0) break;
    await wait(pause);
    const again = await attempt(failed.map((index) => messages[index] as PushMessage));
    failed.forEach((index, position) => (results[index] = again[position] ?? "failed"));
  }
  return results;
}

const millis = (value: unknown): number =>
  typeof value === "object" && value !== null && "toMillis" in value
    ? (value as { toMillis(): number }).toMillis()
    : value instanceof Date
      ? value.getTime()
      : 0;

/**
 * Sends a saved notification to the phones of its owner. A failure changes
 * nothing: the notification is in the app's list anyway.
 */
export async function deliverPush(
  db: Firestore,
  sender: PushSender,
  uid: string,
  notificationId: string,
  notification: Record<string, unknown>,
  now: Date,
  wait: (ms: number) => Promise<unknown> = (ms) => new Promise((done) => setTimeout(done, ms)),
): Promise<PushResult[]> {
  const user = (await db.doc(`users/${uid}`).get()).data();
  if (!user || (notification["category"] === "marketing" && user["marketingOptIn"] !== true)) {
    return [];
  }
  const language = user["language"] === "en" ? "en" : "hi";
  const text = (field: "title" | "body") =>
    (notification[field] as Record<string, string> | undefined)?.[language] ?? "";
  if (text("title") === "") {
    return [];
  }

  const { docs } = await db
    .collection(`users/${uid}/devices`)
    .orderBy("lastSeenAt", "desc")
    .limit(MAX_DEVICES)
    .get();
  const oldest = now.getTime() - FORGET_AFTER_DAYS * DAY;
  const [current, forgotten] = [
    docs.filter((device) => millis(device.data()["lastSeenAt"]) >= oldest),
    docs.filter((device) => millis(device.data()["lastSeenAt"]) < oldest),
  ];

  const target = notification["target"] as { kind: string; id: string };
  const results =
    current.length === 0
      ? []
      : await sendReliably(
          sender,
          current.map((device) => ({
            token: String(device.data()["token"]),
            title: text("title"),
            body: text("body"),
            data: { notificationId, kind: target.kind, id: target.id },
            channel: channelOf(target.kind, notification["category"]),
          })),
          wait,
        );
  const gone = current.filter((_, index) => results[index] === "gone");
  await Promise.all(
    [...forgotten, ...gone].map((device) => db.doc(`users/${uid}/devices/${device.id}`).delete()),
  );
  return results;
}
