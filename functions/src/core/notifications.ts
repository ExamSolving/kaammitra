import { jobText, type JobAbout } from "./job_texts.js";
import { NOTIFICATION_TEXTS, type NotificationType } from "./notification_texts.js";

export interface NotificationInput {
  uid: string;
  type: NotificationType;
  target: { kind: string; id: string };
  /** Makes the ID unique for this step, so one event cannot notify twice. */
  state: string;
  /** IDs only. */
  params?: Record<string, string | number>;
  category?: "transactional" | "marketing";
  /** With this, a message about a job names the person, the service and the time. */
  about?: JobAbout | undefined;
}

const KEEP_DAYS = 90;

export function notificationPath(input: NotificationInput): string {
  return `users/${input.uid}/notifications/${input.type}_${input.target.id}_${input.state}`;
}

/** The record in the app's list. The push message follows, see push_trigger.ts. */
export function notificationDocument(
  input: NotificationInput,
  now: Date,
): Record<string, unknown> {
  const { en, hi } = jobText(input.type, input.about) ?? NOTIFICATION_TEXTS[input.type];
  return {
    type: input.type,
    // Saved in both languages, so apps show new kinds of messages at once.
    title: { en: en.title, hi: hi.title },
    body: { en: en.body, hi: hi.body },
    params: input.params ?? {},
    target: input.target,
    category: input.category ?? "transactional",
    readAt: null,
    createdAt: now,
    expireAt: new Date(now.getTime() + KEEP_DAYS * 24 * 60 * 60 * 1000),
    schemaVersion: 1,
  };
}
