import { getMessaging, type Message } from "firebase-admin/messaging";
import { logger } from "firebase-functions/v2";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { firestore, isEmulator } from "./callable.js";
import { deliverPush, type PushMessage, type PushSender } from "./push.js";

/** The channel is created in MainActivity.kt. */
const CHANNEL = "updates";
/** An older prompt helps nobody; the list in the app stays. */
const LIFETIME = 24 * 60 * 60 * 1000;

const GONE = ["messaging/registration-token-not-registered", "messaging/invalid-registration-token"];

const toMessage = ({ token, title, body, data }: PushMessage): Message => ({
  token,
  notification: { title, body },
  data,
  android: {
    priority: "high",
    ttl: LIFETIME,
    // A repeated message replaces the first one instead of ringing twice.
    notification: { channelId: CHANNEL, tag: data["notificationId"] ?? "" },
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
      await deliverPush(
        firestore(),
        isEmulator ? localSender : firebaseSender,
        params.uid,
        params.notificationId,
        data.data(),
        new Date(),
      );
    }
  },
);
