export interface NotificationInput {
  uid: string;
  /** For example "enquiry_received". The app holds the translated text. */
  type: string;
  target: { kind: string; id: string };
  /** Makes the ID unique for this step, so one event cannot notify twice. */
  state: string;
  /** IDs only. This can appear on a lock screen, so no private details. */
  params?: Record<string, string | number>;
  category?: "transactional" | "marketing";
}

const KEEP_DAYS = 90;

export function notificationPath(input: NotificationInput): string {
  return `users/${input.uid}/notifications/${input.type}_${input.target.id}_${input.state}`;
}

/** Module M10 adds the push message. The record here is the reliable part. */
export function notificationDocument(
  input: NotificationInput,
  now: Date,
): Record<string, unknown> {
  return {
    type: input.type,
    params: input.params ?? {},
    target: input.target,
    category: input.category ?? "transactional",
    readAt: null,
    createdAt: now,
    expireAt: new Date(now.getTime() + KEEP_DAYS * 24 * 60 * 60 * 1000),
    schemaVersion: 1,
  };
}
