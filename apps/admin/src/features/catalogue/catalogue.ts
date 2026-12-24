import type { CatalogueArea, CatalogueLocality, CatalogueZone } from "@shared/catalogue/localities.mjs";

export interface Label {
  en: string;
  hi: string;
}

export interface Service {
  id: string;
  name: Label;
  iconKey: string;
  keywords: string[];
  /** Kept as saved. Module M11 uses them. */
  commonProblems: Label[];
  sortOrder: number;
  isActive: boolean;
}

/** An item, and whether it is in the database or only inside the app. */
export type Stored<Item> = Item & { isOnline: boolean };

/** What phones show: the app's own list, replaced by what is saved online. */
export function mergeLists<Item extends { id: string }>(inApp: Item[], online: Item[]): Stored<Item>[] {
  const items = new Map<string, Stored<Item>>();
  inApp.forEach((item) => items.set(item.id, { ...item, isOnline: false }));
  online.forEach((item) => items.set(item.id, { ...item, isOnline: true }));
  return [...items.values()];
}

/** "bijli, बिजली," becomes ["bijli", "बिजली"], without repeats. */
export const splitWords = (text: string): string[] => [
  ...new Set(text.split(/[,;\n]/).map((word) => word.trim()).filter(Boolean)),
];

/** Reads two numbers as Google Maps copies them, or returns null. */
export function parsePosition(text: string): CatalogueLocality["centroid"] | null {
  const match = /^\s*\(?\s*(\d{1,2}(?:\.\d+)?)\s*,\s*(\d{2,3}(?:\.\d+)?)\s*\)?\s*$/.exec(text);
  if (!match) return null;
  const latitude = Number(match[1]);
  const longitude = Number(match[2]);
  // Roughly India, as in the backend. Catches swapped numbers.
  return latitude >= 6 && latitude <= 38 && longitude >= 68 && longitude <= 98
    ? { latitude, longitude }
    : null;
}

export const isHindi = (text: string): boolean => /\p{Script=Devanagari}/u.test(text);

export interface ImportPlan {
  zones: CatalogueZone[];
  localities: { area: CatalogueLocality; isNew: boolean }[];
  unchanged: number;
}

/**
 * Compares a file with what is saved online. A town that is already online
 * keeps its name, because the file has no Hindi names for towns.
 */
export function planImport(file: CatalogueArea[], online: CatalogueArea[]): ImportPlan {
  const saved = new Map(online.map((area) => [area.id, area]));
  const plan: ImportPlan = { zones: [], localities: [], unchanged: 0 };
  for (const area of file) {
    const before = saved.get(area.id);
    if (area.type === "zone") {
      if (!before) plan.zones.push(area);
    } else if (before && fingerprint(before) === fingerprint(area)) {
      plan.unchanged += 1;
    } else {
      plan.localities.push({ area, isNew: !before });
    }
  }
  return plan;
}

function fingerprint(area: CatalogueArea): string {
  return area.type === "zone"
    ? area.id
    : JSON.stringify([
        area.name.en,
        area.name.hi,
        area.zoneId,
        area.aliases,
        area.pincodes,
        area.centroid.latitude,
        area.centroid.longitude,
        area.isActive,
      ]);
}
