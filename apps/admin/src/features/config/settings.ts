export interface Settings {
  maintenance: boolean;
  minVersion: string;
  /** The newest version that people can get in Google Play. */
  latestVersion: string;
  /** One point on each line. */
  whatsNew: { en: string; hi: string };
  /** 10 digits, or empty. */
  supportPhone: string;
  appCheckMode: "enforce" | "monitor";
  limits: Record<string, number>;
  catalogueVersion: number;
  legalVersions: { privacy: number; terms: number };
}

export interface SettingsChange {
  public?: {
    maintenance?: boolean;
    minVersion?: string;
    latestVersion?: string;
    whatsNew?: { en: string; hi: string };
    supportPhone?: string | null;
  };
  private?: { appCheckMode?: "enforce" | "monitor"; limits?: Record<string, number> };
}

/** Lower than every release, so nobody is blocked. */
export const NO_VERSION = "0.0.0";

type Data = Record<string, unknown> | undefined;

/** Uses the same strict defaults as the backend when something is missing. */
export function toSettings(shared: Data, hidden: Data, defaults: Record<string, { max: number }>): Settings {
  const saved = (hidden?.["limits"] ?? {}) as Record<string, unknown>;
  const legal = (shared?.["legalVersions"] ?? {}) as Record<string, number>;
  const news = (shared?.["whatsNew"] ?? {}) as Record<string, string>;
  return {
    maintenance: shared?.["maintenance"] === true,
    minVersion: String(shared?.["minVersion"] ?? NO_VERSION),
    latestVersion: String(shared?.["latestVersion"] ?? "0.1.0"),
    whatsNew: { en: news["en"] ?? "", hi: news["hi"] ?? "" },
    supportPhone: String(shared?.["supportPhone"] ?? "").replace(/^\+91/, ""),
    appCheckMode: hidden?.["appCheckMode"] === "monitor" ? "monitor" : "enforce",
    limits: Object.fromEntries(
      Object.entries(defaults).map(([name, { max }]) => {
        const value = saved[name];
        return [name, typeof value === "number" ? value : max];
      }),
    ),
    catalogueVersion: Number(shared?.["catalogueVersion"] ?? 0),
    legalVersions: { privacy: legal["privacy"] ?? 1, terms: legal["terms"] ?? 1 },
  };
}

/** Only what differs, so two people cannot overwrite each other's settings. */
export function settingsChange(before: Settings, after: Settings): SettingsChange {
  const shared: SettingsChange["public"] = {
    ...(before.maintenance !== after.maintenance && { maintenance: after.maintenance }),
    ...(before.minVersion !== after.minVersion && { minVersion: after.minVersion }),
    ...(before.latestVersion !== after.latestVersion && { latestVersion: after.latestVersion }),
    ...((before.whatsNew.en !== after.whatsNew.en || before.whatsNew.hi !== after.whatsNew.hi) && {
      whatsNew: { en: after.whatsNew.en.trim(), hi: after.whatsNew.hi.trim() },
    }),
    ...(before.supportPhone !== after.supportPhone && {
      supportPhone: after.supportPhone ? `+91${after.supportPhone}` : null,
    }),
  };
  const limits = Object.fromEntries(
    Object.entries(after.limits).filter(([name, max]) => before.limits[name] !== max),
  );
  const hidden: SettingsChange["private"] = {
    ...(before.appCheckMode !== after.appCheckMode && { appCheckMode: after.appCheckMode }),
    ...(Object.keys(limits).length > 0 && { limits }),
  };
  return {
    ...(Object.keys(shared).length > 0 && { public: shared }),
    ...(Object.keys(hidden).length > 0 && { private: hidden }),
  };
}

export const isVersion = (text: string) => /^\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(text);

/** Compares as numbers, so 0.10.0 is higher than 0.9.0. */
export function isHigher(one: string, other: string): boolean {
  const right = other.split(".").map(Number);
  const difference = one.split(".").map((part, index) => Number(part) - (right[index] ?? 0));
  return (difference.find((value) => value !== 0) ?? 0) > 0;
}

/** Everybody below the newest version must update, or only those who could not use the app before. */
export function forceUpdate(before: Settings, draft: Settings, isForced: boolean): string {
  if (isForced) return draft.latestVersion;
  return isHigher(draft.latestVersion, before.minVersion) ? before.minVersion : NO_VERSION;
}

export const isPhone = (text: string) => /^(\d{10})?$/.test(text);
