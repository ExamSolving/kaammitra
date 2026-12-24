import { createHash } from "node:crypto";
import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions, StaffContext } from "../core/secure_call.js";
import { STAFF_ROLES } from "../core/staff.js";
import { firebaseStaffAccounts, type StaffAccounts } from "./staff_accounts.js";

const uid = z.string().regex(/^[A-Za-z0-9_-]{3,128}$/);
const reason = z.string().trim().min(3).max(200);
const access = {
  displayName: z.string().trim().min(2).max(60),
  role: z.enum(STAFF_ROLES),
  /** Empty means every zone. Only moderators can be limited. */
  zoneIds: z.array(z.string().regex(/^[a-z]{2}(_[a-z0-9]+){1,8}$/)).max(20),
  reason,
};

const manageInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("invite"),
    email: z.string().trim().toLowerCase().pipe(z.email().max(254)),
    ...access,
  }),
  z.strictObject({ action: z.literal("update"), uid, ...access }),
  z.strictObject({ action: z.enum(["disable", "enable", "reset_second_factor"]), uid, reason }),
]);

type ManageInput = z.output<typeof manageInput>;
type Access = Extract<ManageInput, { action: "invite" | "update" }>;

/** The same email always gives the same ID, so inviting twice is harmless. */
export const staffUid = (email: string): string =>
  `s_${createHash("sha256").update(email).digest("hex").slice(0, 24)}`;

export const manageStaffOptions = (
  accounts: StaffAccounts,
): StaffCallOptions<typeof manageInput> => ({
  name: "manageStaff",
  access: "staff",
  permission: "staff.manage",
  input: manageInput,
  handler: async (context) => {
    const { input, db, tx, now, staff, audit } = context;
    const target = input.action === "invite" ? staffUid(input.email) : input.uid;
    // This also guarantees that one active Super Admin always remains.
    if (target === staff.uid) {
      throw new AppError("not-allowed-now", { fields: ["uid"] });
    }
    const ref = db.doc(`admin_users/${target}`);
    const before = (await tx.get(ref)).data();
    if (input.action !== "invite" && !before) {
      throw new AppError("not-found");
    }

    const save = (changes: Record<string, unknown>) => {
      const after = { ...before, ...changes, updatedAt: now };
      tx.set(ref, after);
      audit({
        action: `staff.${input.action}`,
        targetType: "admin_users",
        targetId: target,
        reason: input.reason,
        before: summary(before),
        after: summary(after),
      });
    };
    const finish = (task: () => Promise<void>) => context.afterCommit(task, { isRequired: true });

    switch (input.action) {
      case "invite": {
        if (before && before["status"] !== "invited") {
          throw new AppError("not-allowed-now", { fields: ["email"] });
        }
        await requireZones(context, input);
        // Anyone can open an unconfirmed account with somebody else's address.
        // Such an account must not block the real person.
        const other = await accounts.findByEmail(input.email);
        const isTaken = other !== null && other.uid !== target;
        if (isTaken && other.isClaimed) {
          throw new AppError("not-allowed-now", { fields: ["email"] });
        }
        save({
          email: input.email,
          displayName: input.displayName,
          role: input.role,
          zoneIds: input.zoneIds,
          status: "invited",
          mfaEnrolled: false,
          invitedBy: staff.uid,
          lastLoginAt: null,
          createdAt: before?.["createdAt"] ?? now,
          schemaVersion: 1,
        });
        finish(async () => {
          if (isTaken) {
            await accounts.remove(other.uid);
          }
          await accounts.save(target, input.email, input.displayName);
        });
        break;
      }
      case "update":
        await requireZones(context, input);
        save({ displayName: input.displayName, role: input.role, zoneIds: input.zoneIds });
        break;
      case "disable":
        save({ status: "disabled" });
        finish(() => accounts.setDisabled(target, true));
        break;
      case "enable":
        save({ status: before?.["mfaEnrolled"] === true ? "active" : "invited" });
        finish(() => accounts.setDisabled(target, false));
        break;
      case "reset_second_factor":
        // A disabled person stays disabled.
        save({
          mfaEnrolled: false,
          ...(before?.["status"] === "active" && { status: "invited" }),
        });
        finish(() => accounts.resetSecondFactor(target));
        break;
    }
    return { uid: target };
  },
});

async function requireZones(
  { db, tx }: StaffContext<ManageInput>,
  { role, zoneIds }: Access,
): Promise<void> {
  const zones = await Promise.all(
    zoneIds.map(async (id) => (await tx.get(db.doc(`service_areas/${id}`))).data()),
  );
  if (
    (role !== "moderator" && zoneIds.length > 0) ||
    zones.some((zone) => zone?.["type"] !== "zone")
  ) {
    throw new AppError("invalid-input", { fields: ["zoneIds"] });
  }
}

function summary(record: Record<string, unknown> | undefined): Record<string, unknown> {
  return record
    ? {
        displayName: record["displayName"],
        role: record["role"],
        zoneIds: record["zoneIds"],
        status: record["status"],
      }
    : {};
}

const sessionInput = z.strictObject({});

/**
 * Called after each login. The first login with a second factor turns an
 * invitation into an active account.
 */
export const startStaffSessionOptions: StaffCallOptions<typeof sessionInput> = {
  name: "startStaffSession",
  access: "staff",
  permission: null,
  acceptsInvited: true,
  requiresAudit: false,
  input: sessionInput,
  handler: async ({ staff, tx, db, now, audit }) => {
    const isFirst = staff.status === "invited";
    tx.update(db.doc(`admin_users/${staff.uid}`), {
      lastLoginAt: now,
      ...(isFirst && { status: "active", mfaEnrolled: true, updatedAt: now }),
    });
    if (isFirst) {
      audit({
        action: "staff.activate",
        targetType: "admin_users",
        targetId: staff.uid,
        reason: "First login with a second factor",
        before: { status: "invited" },
        after: { status: "active" },
      });
    }
    return { role: staff.role, zoneIds: staff.zoneIds };
  },
};

export const manageStaff = secureCallable(manageStaffOptions(firebaseStaffAccounts));
export const startStaffSession = secureCallable(startStaffSessionOptions);
