import reasons from "@shared/contracts/worker_reasons.json";
import { firebaseConfig } from "@/config/firebase";
import { isEmulator } from "@/lib/firebase";
import type { Staff } from "@/features/staff_auth/api";
import { can } from "@/lib/permissions";

export type Verification = "draft" | "submitted" | "changes_requested" | "approved" | "rejected";
export type AccountStatus = "active" | "paused" | "suspended" | "banned" | "deleted";
export type QueueKind = "new" | "changes" | "appeal";

export const REVIEW_REASONS: string[] = reasons.review;
export const ACCOUNT_REASONS: string[] = reasons.account;

export interface QueueEntry {
  uid: string;
  kind: QueueKind;
  displayName: string;
  serviceIds: string[];
  homeAreaId: string | null;
  zoneId: string | null;
  since: Date;
}

export interface WorkerRow {
  uid: string;
  displayName: string;
  serviceIds: string[];
  homeAreaId: string | null;
  verification: Verification;
  account: AccountStatus;
  createdAt: Date | null;
}

export interface Worker extends WorkerRow {
  photoPath: string | null;
  about: string;
  experienceYears: number | null;
  languages: string[];
  visitChargePaise: number | null;
  startingPricePaise: number | null;
  radiusKm: number | null;
  /** What the plan lets customers see. */
  shownServiceIds: string[];
  shownPhotos: number;
  workingHours: Record<string, [string, string]>;
  ratingAvg: number;
  ratingCount: number;
  isListed: boolean;
  /** Places where customers find this worker. */
  reachedAreaIds: string[];
  phone: string | null;
  whatsappPhone: string | null;
  reasonCode: string | null;
  message: string | null;
  suspendedUntil: Date | null;
  appeal: { note: string; status: string } | null;
  pendingChanges: Record<string, unknown>;
  /** Sent back with a decision, so nobody publishes something unseen. */
  seenAt: number;
  check: {
    decidedAt: Date | null;
    checkedBy: string | null;
    idType: string | null;
    method: string | null;
    notes: string | null;
    isAssisted: boolean;
  };
  photos: { id: string; path: string; thumbPath: string; serviceId: string }[];
}

export type Decision =
  | "approve"
  | "request_changes"
  | "reject"
  | "approve_changes"
  | "refuse_changes"
  | "suspend"
  | "reinstate"
  | "refuse_appeal"
  | "ban";

/** What makes sense now. The backend checks every decision again. */
export function possibleDecisions(
  worker: Pick<Worker, "verification" | "account" | "pendingChanges" | "appeal">,
  staff: Pick<Staff, "role">,
): Decision[] {
  const mayBan = can(staff.role, "workers.ban");
  if (worker.account === "deleted") return [];
  if (worker.account === "banned") {
    if (!mayBan) return [];
    return worker.appeal?.status === "open" ? ["reinstate", "refuse_appeal"] : ["reinstate"];
  }
  if (worker.account === "suspended") {
    return [
      "reinstate",
      ...(worker.appeal?.status === "open" ? (["refuse_appeal"] as const) : []),
      "suspend",
      ...(mayBan ? (["ban"] as const) : []),
    ];
  }
  return [
    ...(worker.verification === "submitted" ? (["approve", "request_changes", "reject"] as const) : []),
    ...(worker.verification === "approved" && Object.keys(worker.pendingChanges).length > 0
      ? (["approve_changes", "refuse_changes"] as const)
      : []),
    "suspend",
    ...(mayBan ? (["ban"] as const) : []),
  ];
}

/** Empty zoneIds means every town. */
export const looksAfter = (staff: Pick<Staff, "zoneIds">, zoneId: string | null | undefined): boolean =>
  staff.zoneIds.length === 0 || (!!zoneId && staff.zoneIds.includes(zoneId));

const TWO_DAYS = 2 * 24 * 60 * 60 * 1000;
export const isLate = (since: Date, now = Date.now()): boolean => now - since.getTime() > TWO_DAYS;

/** Profile pictures are public files; their names cannot be guessed. */
export function photoUrl(path: string): string {
  const host = isEmulator ? "http://127.0.0.1:9199" : "https://firebasestorage.googleapis.com";
  return `${host}/v0/b/${firebaseConfig.projectId}.firebasestorage.app/o/${encodeURIComponent(path)}?alt=media`;
}

/** "98765 43210", "+91…" or "०९८…" become "+919876543210", or null. */
export function parseMobile(text: string): string | null {
  const digits = text
    .replace(/[\u0966-\u096f]/g, (digit) => String(digit.charCodeAt(0) - 0x966))
    .replace(/[\s()-]/g, "")
    .replace(/^(\+91|0)/, "");
  return /^[6-9]\d{9}$/.test(digits) ? `+91${digits}` : null;
}

export const formatPhone = (phone: string): string => phone.replace(/^\+91(\d{5})(\d{5})$/, "+91 $1 $2");
