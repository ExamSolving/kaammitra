/** Milliseconds of a saved time, or 0 when there is none. */
export const toMillis = (value: unknown): number =>
  value instanceof Date
    ? value.getTime()
    : typeof value === "object" && value !== null && "toMillis" in value
      ? (value as { toMillis(): number }).toMillis()
      : 0;
