import type { StaffMember } from "./staff.js";

export interface AuditEntry {
  /** For example "worker.approve". */
  action: string;
  targetType: string;
  targetId: string;
  reason: string;
  before?: Record<string, unknown>;
  after?: Record<string, unknown>;
}

const PRIVATE_FIELDS = new Set([
  "phone",
  "altPhone",
  "whatsappPhone",
  "customerPhone",
  "workerPhone",
  "email",
  "address",
  "addressText",
  "line1",
  "landmark",
  "geo",
]);

/** Replaces private values at any depth. The last 2 digits of a phone stay. */
export function maskPrivate(value: unknown, field = ""): unknown {
  if (PRIVATE_FIELDS.has(field) && value !== null && value !== undefined) {
    return typeof value === "string" && /phone$/i.test(field)
      ? `***${value.slice(-2)}`
      : "***";
  }
  if (Array.isArray(value)) {
    return value.map((item) => maskPrivate(item));
  }
  if (typeof value === "object" && value !== null && isPlainObject(value)) {
    return Object.fromEntries(
      Object.entries(value).map(([key, item]) => [key, maskPrivate(item, key)]),
    );
  }
  return value;
}

function isPlainObject(value: object): value is Record<string, unknown> {
  const prototype: unknown = Object.getPrototypeOf(value);
  return prototype === Object.prototype || prototype === null;
}

export function auditDocument(
  entry: AuditEntry,
  staff: StaffMember,
  requestId: string,
  now: Date,
): Record<string, unknown> {
  return {
    actorId: staff.uid,
    actorName: staff.displayName,
    actorRole: staff.role,
    action: entry.action,
    targetType: entry.targetType,
    targetId: entry.targetId,
    reason: entry.reason,
    before: maskPrivate(entry.before ?? {}),
    after: maskPrivate(entry.after ?? {}),
    requestId,
    at: now,
    schemaVersion: 1,
  };
}
