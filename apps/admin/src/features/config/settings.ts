export interface Settings {
  maintenance: boolean;
  minVersion: string;
  /** 10 digits, or empty. */
  supportPhone: string;
  appCheckMode: "enforce" | "monitor";
  limits: Record<string, number>;
  catalogueVersion: number;
  legalVersions: { privacy: number; terms: number };
}

export interface SettingsChange {
  public?: { maintenance?: boolean; minVersion?: string; supportPhone?: string | null };
  private?: { appCheckMode?: "enforce" | "monitor"; limits?: Record<string, number> };
}

type Data = Record<string, unknown> | undefined;

/** Uses the same strict defaults as the backend when something is missing. */
export function toSettings(shared: Data, hidden: Data, defaults: Record<string, { max: number }>): Settings {
  const saved = (hidden?.["limits"] ?? {}) as Record<string, unknown>;
  const legal = (shared?.["legalVersions"] ?? {}) as Record<string, number>;
  return {
    maintenance: shared?.["maintenance"] === true,
    minVersion: String(shared?.["minVersion"] ?? "0.1.0"),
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
export const isPhone = (text: string) => /^(\d{10})?$/.test(text);
