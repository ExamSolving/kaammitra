import { parseMobile } from "./worker";

/** What staff type. Texts stay texts until saving. */
export interface DraftForm {
  phone: string;
  displayName: string;
  languages: string[];
  usesWhatsapp: boolean;
  serviceIds: string[];
  years: string;
  visitCharge: string;
  startingPrice: string;
  about: string;
  homeAreaId: string;
  radiusKm: number;
  hasAgreed: boolean;
}

export const EMPTY_DRAFT: DraftForm = {
  phone: "",
  displayName: "",
  languages: ["hi"],
  usesWhatsapp: true,
  serviceIds: [],
  years: "",
  visitCharge: "",
  startingPrice: "",
  about: "",
  homeAreaId: "",
  radiusKm: 5,
  hasAgreed: false,
};

/** Rupees as typed. Null means empty; NaN means not usable. */
function paise(text: string): number | null {
  if (text.trim() === "") return null;
  const rupees = /^\d{1,5}$/.test(text.trim()) ? Number(text) : Number.NaN;
  return rupees <= 10_000 ? rupees * 100 : Number.NaN;
}

export const isPrice = (text: string): boolean => !Number.isNaN(paise(text));

/** The request for createAssistedDraft, or null while something is missing. */
export function draftPayload(form: DraftForm): Record<string, unknown> | null {
  const phone = parseMobile(form.phone);
  const years = /^\d{1,2}$/.test(form.years.trim()) ? Number(form.years) : Number.NaN;
  const visitChargePaise = paise(form.visitCharge);
  const startingPricePaise = paise(form.startingPrice);
  const isComplete =
    phone !== null &&
    form.displayName.trim().length >= 2 &&
    form.languages.length > 0 &&
    form.serviceIds.length > 0 &&
    years <= 60 &&
    !Number.isNaN(visitChargePaise) &&
    !Number.isNaN(startingPricePaise) &&
    form.homeAreaId !== "" &&
    form.hasAgreed;
  return isComplete
    ? {
        action: "save",
        phone,
        displayName: form.displayName.trim(),
        languages: form.languages,
        whatsappPhone: form.usesWhatsapp ? phone : null,
        serviceIds: form.serviceIds,
        experienceYears: years,
        visitChargePaise,
        startingPricePaise,
        about: form.about.trim(),
        homeAreaId: form.homeAreaId,
        radiusKm: form.radiusKm,
        hasAgreed: true,
      }
    : null;
}
