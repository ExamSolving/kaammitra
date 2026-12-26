import type { WorkerData } from "../workers/worker_record.js";

export type Stars = 1 | 2 | 3 | 4 | 5;
const STARS = [1, 2, 3, 4, 5] as const;

/**
 * The public totals of a worker after one review was added, removed or both.
 * Everything follows from the number of reviews per star, so rounding never
 * adds up over time.
 */
export function changeTotals(
  worker: WorkerData,
  { remove, add }: { remove: Stars | null; add: Stars | null },
): WorkerData {
  const saved = (worker["ratingBreakdown"] ?? {}) as Record<string, unknown>;
  const ratingBreakdown = Object.fromEntries(
    STARS.map((stars) => {
      const count = typeof saved[stars] === "number" ? saved[stars] : 0;
      return [stars, Math.max(0, count - (stars === remove ? 1 : 0) + (stars === add ? 1 : 0))];
    }),
  );
  const ratingCount = STARS.reduce((sum, stars) => sum + (ratingBreakdown[stars] ?? 0), 0);
  const total = STARS.reduce((sum, stars) => sum + stars * (ratingBreakdown[stars] ?? 0), 0);
  return {
    ratingBreakdown,
    ratingCount,
    ratingAvg: ratingCount === 0 ? 0 : Math.round((total / ratingCount) * 100) / 100,
  };
}

/** What a review adds to the totals. Only published ones count. */
export const countedStars = (review: WorkerData | undefined): Stars | null =>
  review?.["status"] === "published" ? (review["rating"] as Stars) : null;
