import { useQuery, useQueryClient } from "@tanstack/react-query";
import { collection, getDocs, type Timestamp } from "firebase/firestore/lite";
import { sendPasswordLink } from "@/features/staff_auth/api";
import { callBackend, toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import { ROLES, type Role } from "@/lib/permissions";

export type StaffStatus = "invited" | "active" | "disabled";
export type StaffAction = "disable" | "enable" | "reset_second_factor";

export interface StaffMember {
  uid: string;
  email: string;
  displayName: string;
  role: Role;
  zoneIds: string[];
  status: StaffStatus;
  lastLoginAt: Date | null;
}

export type Access = Pick<StaffMember, "displayName" | "role" | "zoneIds">;

async function loadStaff(): Promise<StaffMember[]> {
  try {
    const { docs } = await getDocs(collection(firebase().db, "admin_users"));
    return docs
      .map((doc): StaffMember => {
        const data = doc.data();
        return {
          uid: doc.id,
          email: data["email"] ?? "",
          displayName: data["displayName"] ?? "",
          role: data["role"],
          zoneIds: data["zoneIds"] ?? [],
          status: data["status"],
          lastLoginAt: (data["lastLoginAt"] as Timestamp | null | undefined)?.toDate() ?? null,
        };
      })
      .sort(
        (a, b) =>
          ROLES.indexOf(b.role) - ROLES.indexOf(a.role) || a.displayName.localeCompare(b.displayName),
      );
  } catch (error) {
    throw toAppError(error);
  }
}

export const useStaffList = (enabled = true) =>
  useQuery({ queryKey: ["admin_users"], queryFn: loadStaff, enabled });

export function useManageStaff() {
  const queries = useQueryClient();
  const send = async (input: Record<string, unknown>) => {
    await callBackend("manageStaff", input);
    await queries.invalidateQueries({ queryKey: ["admin_users"] });
  };
  return {
    /** Tells whether the email with the password link was sent too. */
    invite: async (email: string, access: Access, reason: string): Promise<{ isMailSent: boolean }> => {
      await send({ action: "invite", email, ...access, reason });
      try {
        await sendPasswordLink(email);
        return { isMailSent: true };
      } catch {
        return { isMailSent: false };
      }
    },
    update: (uid: string, access: Access, reason: string) => send({ action: "update", uid, ...access, reason }),
    act: (uid: string, action: StaffAction, reason: string) => send({ action, uid, reason }),
  };
}
