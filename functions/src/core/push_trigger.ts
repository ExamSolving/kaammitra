import { getMessaging, type Message } from "firebase-admin/messaging";
import { logger } from "firebase-functions/v2";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { firestore, isEmulator } from "./callable.js";
import { deliverPush, type PushMessage, type PushSender } from "./push.js";

/** An older prompt helps nobody; the list in the app stays. */
const LIFETIME = 24 * 60 * 60 * 1000;

const GONE = ["messaging/registration-token-not-registered", "messaging/invalid-registration-token"];

const toMessage = ({ token, title, body, data, channel }: PushMessage): Message => ({
  token,
  notification: { title, body },
  data,
  android: {
    // "high" also wakes a sleeping phone. Offers can wait until it wakes up.
    priority: channel === "news" ? "normal" : "high",
    ttl: LIFETIME,
    // A repeated message replaces the first one instead of ringing twice.
    notification: {
      // Older versions of the app do not have every channel. Android then uses
      // the one named in the manifest.
      channelId: channel,
      tag: data["notificationId"] ?? "",
      icon: "ic_notification",
      color: "#0B4FC4",
      // Phones before Android 8 have no channels and need these three.
      priority: channel === "news" ? "default" : "high",
      defaultSound: true,
      defaultVibrateTimings: true,
      // Messages about jobs name a person. People decide in the phone's
      // settings whether a locked phone shows such texts.
      visibility: channel === "jobs" ? "private" : "public",
    },
  },
});

const firebaseSender: PushSender = {
  async send(messages) {
    const { responses } = await getMessaging().sendEach(messages.map(toMessage));
    return responses.map(({ success, error }) => {
      if (success) return "sent";
      if (error && GONE.includes(error.code)) return "gone";
      logger.warn("Push failed", { code: error?.code });
      return "failed";
    });
  },
};

/** Google's servers cannot be reached from the local backend. */
const localSender: PushSender = {
  send: async (messages) => {
    messages.forEach(({ title, body }) => logger.info(`Push (only shown here): ${title} – ${body}`));
    return messages.map(() => "sent" as const);
  },
};

/** Whoever saves a notification, the push message follows by itself. */
export const sendPush = onDocumentCreated(
  "users/{uid}/notifications/{notificationId}",
  async ({ data, params }) => {
    if (data) {
      const results = await deliverPush(
        firestore(),
        isEmulator ? localSender : firebaseSender,
        params.uid,
        params.notificationId,
        data.data(),
        new Date(),
      );
      // The first place to look when a message did not arrive.
      logger.info(
        results.length === 0 ? "Push: no signed-in phone, or not wanted" : `Push: ${results.join(", ")}`,
        { uid: params.uid, type: data.get("type") },
      );
    }
  },
);
