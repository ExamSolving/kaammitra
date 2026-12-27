import { AppError } from "../core/errors.js";
import type { CallContext } from "../core/secure_call.js";

export const VERIFICATION = [
  "draft",
  "submitted",
  "changes_requested",
  "approved",
  "rejected",
] as const;
export type Verification = (typeof VERIFICATION)[number];

export type WorkerData = Record<string, unknown>;

export const DAYS = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"] as const;

export const workerRef = ({ db, uid }: Pick<CallContext<unknown>, "db" | "uid">) =>
  db.doc(`workers/${uid}`);

/** A suspended or banned worker can look, but not change anything. */
export function requireGoodStanding(worker: WorkerData): void {
  if (worker["accountStatus"] !== "active" && worker["accountStatus"] !== "paused") {
    throw new AppError("account-blocked");
  }
}

/** Reads the caller's own worker record. It must exist already. */
export async function readOwnWorker(context: CallContext<unknown>): Promise<WorkerData> {
  const worker = (await context.tx.get(workerRef(context))).data();
  if (!worker) {
    throw new AppError("not-allowed-now", { fields: ["displayName"] });
  }
  requireGoodStanding(worker);
  return worker;
}

/** Every field exists from the start, so apps never meet a half-made record. */
export function newWorker(now: Date): WorkerData {
  return {
    displayName: "",
    photoPath: null,
    thumbPath: null,
    about: "",
    serviceIds: [],
    primaryServiceId: null,
    experienceYears: null,
    languages: [],
    visitChargePaise: null,
    startingPricePaise: null,
    homeAreaId: null,
    homeAreaName: null,
    centroid: null,
    radiusKm: null,
    photoCount: 0,
    hasWhatsapp: false,
    // What the plan shows of services, radius and photos; see syncWorker.
    shownServiceIds: [],
    reachKm: null,
    shownPhotos: 0,
    searchKeys: [],
    featuredKeys: [],
    availability: "available",
    availableFrom: null,
    workingHours: Object.fromEntries(
      DAYS.filter((day) => day !== "sun").map((day) => [day, ["09:00", "19:00"]]),
    ),
    verificationStatus: "draft",
    accountStatus: "active",
    isListed: false,
    badges: [],
    ratingAvg: 0,
    ratingCount: 0,
    ratingBreakdown: { "1": 0, "2": 0, "3": 0, "4": 0, "5": 0 },
    completedJobs: 0,
    responseRate: null,
    completionRate: null,
    rankScore: 0,
    createdAt: now,
    updatedAt: now,
    schemaVersion: 1,
  };
}

/** The private part that the worker and staff can read. */
export function newWorkerStatus(now: Date): WorkerData {
  return {
    statusReasonCode: null,
    messageToWorker: null,
    suspendedUntil: null,
    wasPaused: false,
    appealNote: null,
    appealStatus: null,
    appealDecidedAt: null,
    pendingChanges: {},
    updatedAt: now,
    schemaVersion: 1,
  };
}

/** Customers can find a worker only if both states are good. */
export const isListable = (worker: WorkerData): boolean =>
  worker["verificationStatus"] === "approved" && worker["accountStatus"] === "active";

/** Milliseconds of a saved time, or 0 when there is none. */
export const toMillis = (value: unknown): number =>
  value instanceof Date
    ? value.getTime()
    : typeof value === "object" && value !== null && "toMillis" in value
      ? (value as { toMillis(): number }).toMillis()
      : 0;

/** Names of the parts that staff need before they can check a profile. */
export function missingParts(worker: WorkerData): string[] {
  const isFilled: Record<string, boolean> = {
    displayName: worker["displayName"] !== "",
    photoPath: typeof worker["photoPath"] === "string",
    serviceIds: Array.isArray(worker["serviceIds"]) && worker["serviceIds"].length > 0,
    experienceYears: typeof worker["experienceYears"] === "number",
    homeAreaId: typeof worker["homeAreaId"] === "string",
  };
  return Object.keys(isFilled).filter((part) => !isFilled[part]);
}
