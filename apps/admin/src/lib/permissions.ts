import permissions from "@shared/contracts/staff_permissions.json";

export const ROLES = ["moderator", "admin", "super_admin"] as const;
export type Role = (typeof ROLES)[number];
export type Permission = keyof typeof permissions;

/** Decides what is shown. Rules and Cloud Functions decide what is allowed. */
export const can = (role: Role, permission: Permission): boolean =>
  ROLES.indexOf(role) >= ROLES.indexOf(permissions[permission] as Role);

/** Moderators may read only their own entries in the audit log. */
export const seesWholeAuditLog = (role: Role): boolean => role !== "moderator";
