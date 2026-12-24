export interface CatalogueZone {
  id: string;
  type: "zone";
  name: { en: string; hi: string };
  parentId: string;
  isActive: boolean;
}

export interface CatalogueLocality {
  id: string;
  type: "locality";
  name: { en: string; hi: string };
  zoneId: string;
  aliases: string[];
  pincodes: string[];
  centroid: { latitude: number; longitude: number };
  isActive: boolean;
}

export type CatalogueArea = CatalogueZone | CatalogueLocality;

export const COLUMNS: string[];
/** ID of the district that contains every zone. */
export const DISTRICT: string;
/** "Padrauna Town" becomes "padrauna_town". */
export function slug(text: string): string;
export function convert(text: string): {
  problems: string[];
  areas: CatalogueArea[];
  rows: string[][];
};
