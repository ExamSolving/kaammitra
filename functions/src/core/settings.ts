import type { Firestore } from "firebase-admin/firestore";

export interface RateLimit {
  max: number;
  per: "hour" | "day";
}

/** Starting limits from the security plan. app_config/private can change them. */
export const DEFAULT_LIMITS = {
  bootstrapUser: { max: 10, per: "day" },
  recordConsent: { max: 20, per: "day" },
  createEnquiry: { max: 10, per: "day" },
  getWorkerContact: { max: 15, per: "day" },
  createReport: { max: 5, per: "day" },
  uploadImage: { max: 40, per: "day" },
  saveWorkerProfile: { max: 40, per: "day" },
  submitWorkerProfile: { max: 5, per: "day" },
  setWorkerAvailability: { max: 30, per: "day" },
  requestReinstatement: { max: 3, per: "day" },
  submitReview: { max: 10, per: "day" },
  replyToReview: { max: 20, per: "day" },
  previewPromotion: { max: 10, per: "hour" },
  createPurchaseOrder: { max: 10, per: "hour" },
  /** Also every look of the page at an open payment. */
  confirmPayment: { max: 120, per: "hour" },
  createSupportTicket: { max: 5, per: "day" },
  replySupportTicket: { max: 30, per: "day" },
  blockUser: { max: 30, per: "day" },
  refreshStats: { max: 20, per: "hour" },
  coreCheck: { max: 30, per: "hour" },
} as const satisfies Record<string, RateLimit>;

export type LimitedAction = keyof typeof DEFAULT_LIMITS;

export interface Settings {
  /** "monitor" only records unverified apps. Use it for one week at most. */
  appCheckMode: "monitor" | "enforce";
  limits: Record<LimitedAction, RateLimit>;
}

/** Missing or damaged values fall back to the strict defaults. */
export function readSettings(data: Record<string, unknown> | undefined): Settings {
  const changed = data?.["limits"];
  const limits: Record<LimitedAction, RateLimit> = { ...DEFAULT_LIMITS };
  if (typeof changed === "object" && changed !== null) {
    for (const action of Object.keys(DEFAULT_LIMITS) as LimitedAction[]) {
      const max = (changed as Record<string, unknown>)[action];
      if (typeof max === "number" && Number.isInteger(max) && max >= 0) {
        limits[action] = { max, per: DEFAULT_LIMITS[action].per };
      }
    }
  }
  return {
    appCheckMode: data?.["appCheckMode"] === "monitor" ? "monitor" : "enforce",
    limits,
  };
}

const CACHE_MS = 5 * 60 * 1000;

/** Reads the settings at most once every five minutes per running instance. */
export function settingsLoader(db: Firestore): (now: Date) => Promise<Settings> {
  let cached: { value: Settings; until: number } | undefined;
  return async (now) => {
    if (!cached || cached.until <= now.getTime()) {
      const snapshot = await db.doc("app_config/private").get();
      cached = { value: readSettings(snapshot.data()), until: now.getTime() + CACHE_MS };
    }
    return cached.value;
  };
}
