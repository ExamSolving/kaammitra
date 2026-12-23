export const STAFF_ROLES = ["moderator", "admin", "super_admin"] as const;
export type StaffRole = (typeof STAFF_ROLES)[number];

/**
 * The lowest role that holds each permission. This follows the matrix in
 * docs/planning/FIREBASE_SECURITY_PLAN.md section 4. Limits inside a permission
 * (for example a moderator's 7-day suspension) belong to the function itself.
 */
const LOWEST_ROLE = {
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

export interface StaffMember {
  uid: string;
  role: StaffRole;
  /** Empty means every zone. */
  zoneIds: string[];
}

export function hasPermission(role: StaffRole, permission: Permission): boolean {
  return STAFF_ROLES.indexOf(role) >= STAFF_ROLES.indexOf(LOWEST_ROLE[permission]);
}

export function coversZone(staff: StaffMember, zoneId: string): boolean {
  return staff.zoneIds.length === 0 || staff.zoneIds.includes(zoneId);
}

/** Returns null for a missing, damaged or disabled staff record. */
export function readStaff(
  uid: string,
  data: Record<string, unknown> | undefined,
): StaffMember | null {
  const role = STAFF_ROLES.find((item) => item === data?.["role"]);
  if (!data || !role || data["status"] !== "active" || !Array.isArray(data["zoneIds"])) {
    return null;
  }
  return {
    uid,
    role,
    zoneIds: data["zoneIds"].filter((zone): zone is string => typeof zone === "string"),
  };
}
