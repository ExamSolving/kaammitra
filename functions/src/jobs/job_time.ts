import { ENQUIRY_RULES, type TimeSlot } from "./enquiry_rules.js";

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
/** India has one time zone and no daylight saving. */
const INDIA_OFFSET = 5.5 * HOUR;
const OPENS = 7 * HOUR;
const CLOSES = 21 * HOUR;

/** The day in India as yyyy-mm-dd. */
export const indiaDate = (time: Date): string =>
  new Date(time.getTime() + INDIA_OFFSET).toISOString().slice(0, 10);

/** Counts only the hours between 7 am and 9 pm in India. */
export function addWorkingHours(start: Date, hours: number): Date {
  let local = start.getTime() + INDIA_OFFSET;
  let left = hours * HOUR;
  for (;;) {
    const midnight = Math.floor(local / DAY) * DAY;
    const from = Math.max(local, midnight + OPENS);
    const closes = midnight + CLOSES;
    if (from + left <= closes) {
      return new Date(from + left - INDIA_OFFSET);
    }
    left -= Math.max(0, closes - from);
    local = midnight + DAY;
  }
}

const atHour = (date: string, hour: number): Date =>
  new Date(`${date}T${String(hour).padStart(2, "0")}:00:00+05:30`);

export const slotStart = (date: string, slot: TimeSlot): Date =>
  atHour(date, ENQUIRY_RULES.slots[slot].from);
export const slotEnd = (date: string, slot: TimeSlot): Date =>
  atHour(date, ENQUIRY_RULES.slots[slot].to);

/** An answer after the wanted time helps nobody. */
export function answerDeadline(now: Date, date: string, slot: TimeSlot): Date {
  const usual = addWorkingHours(now, ENQUIRY_RULES.workingHoursToAnswer);
  const end = slotEnd(date, slot);
  return usual < end ? usual : end;
}

/** True for a day and time that can still be reached, at most two weeks ahead. */
export function isPossibleTime(now: Date, date: string, slot: TimeSlot): boolean {
  const end = slotEnd(date, slot).getTime();
  const last = indiaDate(new Date(now.getTime() + ENQUIRY_RULES.daysAhead * DAY));
  return !Number.isNaN(end) && end - now.getTime() >= HOUR && date <= last;
}
