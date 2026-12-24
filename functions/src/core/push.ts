import type { Firestore } from "firebase-admin/firestore";

/** What a phone shows. The data only says which page to open. */
export interface PushMessage {
  token: string;
  title: string;
  body: string;
  data: Record<string, string>;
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
      : await sender.send(
          current.map((device) => ({
            token: String(device.data()["token"]),
            title: text("title"),
            body: text("body"),
            data: { notificationId, kind: target.kind, id: target.id },
          })),
        );
  const gone = current.filter((_, index) => results[index] === "gone");
  await Promise.all(
    [...forgotten, ...gone].map((device) => db.doc(`users/${uid}/devices/${device.id}`).delete()),
  );
  return results;
}
