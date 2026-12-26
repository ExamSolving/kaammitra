export const STAFF_ROLES = ["moderator", "admin", "super_admin"] as const;
export type StaffRole = (typeof STAFF_ROLES)[number];

/**
 * The lowest role that holds each permission. The admin portal reads the same
 * list from packages/contracts/staff_permissions.json. This follows the matrix in
 * docs/planning/FIREBASE_SECURITY_PLAN.md section 4. Limits inside a permission
 * (for example a moderator's 7-day suspension) belong to the function itself.
 */
export const LOWEST_ROLE = {
  "workers.review": "moderator",
  "workers.suspend": "moderator",
  "workers.ban": "super_admin",
  "customers.view": "moderator",
  "customers.block": "moderator",
  "catalogue.edit": "admin",
  "enquiries.view": "moderator",
  "bookings.view": "moderator",
  "bookings.resolve": "moderator",
  "reviews.moderate": "moderator",
  "reports.resolve": "moderator",
  "accounts.delete": "super_admin",
  "analytics.view": "moderator",
  "broadcasts.send": "admin",
  "reports.export": "admin",
  "payments.view": "admin",
  "payments.link": "moderator",
  "payments.refund": "admin",
  "payments.reconcile": "admin",
  "promotions.edit": "admin",
  "plans.edit": "super_admin",
  "staff.manage": "super_admin",
  "config.edit": "super_admin",
  "audit.view": "moderator",
} as const satisfies Record<string, StaffRole>;

export type Permission = keyof typeof LOWEST_ROLE;

export type StaffStatus = "invited" | "active" | "disabled";

export interface StaffMember {
  uid: string;
  /** Copied to the audit log, which stays readable after a person has left. */
  displayName: string;
  role: StaffRole;
  status: StaffStatus;
  /** Empty means every zone. */
  zoneIds: string[];
}

export function hasPermission(role: StaffRole, permission: Permission): boolean {
  return STAFF_ROLES.indexOf(role) >= STAFF_ROLES.indexOf(LOWEST_ROLE[permission]);
}

export function coversZone(staff: StaffMember, zoneId: string): boolean {
  return staff.zoneIds.length === 0 || staff.zoneIds.includes(zoneId);
}

/** Returns null for a missing or damaged record, and for any other status. */
export function readStaff(
  uid: string,
  data: Record<string, unknown> | undefined,
  accepted: readonly StaffStatus[] = ["active"],
): StaffMember | null {
  const role = STAFF_ROLES.find((item) => item === data?.["role"]);
  const status = accepted.find((item) => item === data?.["status"]);
  if (!data || !role || !status || !Array.isArray(data["zoneIds"])) {
    return null;
  }
  return {
    uid,
    displayName: typeof data["displayName"] === "string" ? data["displayName"] : "",
    role,
    status,
    zoneIds: data["zoneIds"].filter((zone): zone is string => typeof zone === "string"),
  };
}
