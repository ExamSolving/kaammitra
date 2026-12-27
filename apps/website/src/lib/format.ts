export type Language = "hi" | "en";

/** Rupees as in the app. Paise only when there are some. */
export const formatRupees = (paise: number): string =>
  `₹${(paise / 100).toLocaleString("en-IN", { minimumFractionDigits: paise % 100 ? 2 : 0 })}`;

/** India time, whatever the computer is set to. Digits stay 0 to 9. */
export const formatDate = (date: Date, language: Language): string =>
  new Intl.DateTimeFormat(`${language}-IN-u-nu-latn`, { dateStyle: "long", timeZone: "Asia/Kolkata" }).format(date);

/** "98765 43210", "+91…" or "0…" becomes "+919876543210". Null when it is no Indian mobile number. */
export function parseMobile(text: string): string | null {
  const digits = text.replace(/[\s()-]/g, "").replace(/^(\+91|0091|91(?=\d{10}$)|0)/, "");
  return /^[6-9]\d{9}$/.test(digits) ? `+91${digits}` : null;
}
