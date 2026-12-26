import type { JobData } from "./enquiry_record.js";

/** Rates are shown and ranked only after this many, so one case says little. */
const RATE_FROM = 5;

type Counted = "answered" | "missed" | "completed" | "lateCancels" | "noShowClaims";

const read = (stats: JobData | undefined, field: Counted): number =>
  typeof stats?.[field] === "number" ? stats[field] : 0;

const rate = (good: number, bad: number): number | null =>
  good + bad >= RATE_FROM ? Math.round((good / (good + bad)) * 100) / 100 : null;

/**
 * Counts one event. `stats` is the private record; `worker` holds the public
 * values that follow from it and change the ranking.
 */
export function countForWorker(
  saved: JobData | undefined,
  field: Counted,
  now: Date,
): { stats: JobData; worker: JobData } {
  const stats: JobData = {
    answered: read(saved, "answered"),
    missed: read(saved, "missed"),
    completed: read(saved, "completed"),
    lateCancels: read(saved, "lateCancels"),
    // Only one side of the story, so it is for staff and never for the ranking.
    noShowClaims: read(saved, "noShowClaims"),
    updatedAt: now,
    schemaVersion: 1,
  };
  stats[field] = read(saved, field) + 1;
  const responseRate = rate(read(stats, "answered"), read(stats, "missed"));
  const completionRate = rate(read(stats, "completed"), read(stats, "lateCancels"));
  return {
    stats,
    worker: {
      ...(responseRate !== null && { responseRate }),
      ...(completionRate !== null && { completionRate }),
      ...(field === "completed" && { completedJobs: read(stats, "completed") }),
    },
  };
}
