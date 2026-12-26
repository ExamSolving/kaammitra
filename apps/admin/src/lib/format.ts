const dateTime = new Intl.DateTimeFormat("en-IN", {
  dateStyle: "medium",
  timeStyle: "short",
  timeZone: "Asia/Kolkata",
});

/** Whole rupees, as the app shows them. */
export const formatRupees = (paise: number): string => `₹${(paise / 100).toLocaleString("en-IN")}`;

/** India time, whatever the computer is set to. */
export const formatDateTime = (date: Date | null): string => (date ? dateTime.format(date) : "–");

/** The day in India, "2027-01-15". */
export const indiaToday = (now = new Date()): string =>
  new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Kolkata" }).format(now);
