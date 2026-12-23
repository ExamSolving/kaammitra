import type { RateLimit } from "./settings.js";

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
/** India has one time zone and no daylight saving. */
const INDIA_OFFSET = 5.5 * HOUR;

export interface RateWindow {
  /** Part of the document ID, so each window counts separately. */
  key: string;
  endsAt: Date;
}

/** A clock hour, or a calendar day in India. */
export function rateWindow(per: RateLimit["per"], now: Date): RateWindow {
  const size = per === "hour" ? HOUR : DAY;
  const local = now.getTime() + INDIA_OFFSET;
  const start = Math.floor(local / size) * size;
  const label = new Date(start).toISOString();
  return {
    key: per === "hour" ? label.slice(0, 13) : label.slice(0, 10),
    endsAt: new Date(start + size - INDIA_OFFSET),
  };
}
