const dateTime = new Intl.DateTimeFormat("en-IN", {
  dateStyle: "medium",
  timeStyle: "short",
  timeZone: "Asia/Kolkata",
});

/** India time, whatever the computer is set to. */
export const formatDateTime = (date: Date | null): string => (date ? dateTime.format(date) : "–");
