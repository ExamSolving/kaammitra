const MINUTE = 60 * 1000;
export const IDLE_LIMIT = 30 * MINUTE;
export const SESSION_LIMIT = 12 * 60 * MINUTE;

export type EndReason = "idle" | "expired";

/** Compares clock times, so a laptop that was asleep is signed out too. */
export function sessionEnd(now: number, lastActivity: number, signedInAt: number): EndReason | null {
  if (now - signedInAt >= SESSION_LIMIT) return "expired";
  if (now - lastActivity >= IDLE_LIMIT) return "idle";
  return null;
}
