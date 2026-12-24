import { getAuth, type UserRecord } from "firebase-admin/auth";

/** The login accounts behind staff records. Every method is safe to repeat. */
export interface StaffAccounts {
  /** `isClaimed` means that somebody proved to own this account. */
  findByEmail(email: string): Promise<{ uid: string; isClaimed: boolean } | null>;
  /** Creates or repairs the login. The person sets the password by email. */
  save(uid: string, email: string, displayName: string): Promise<void>;
  remove(uid: string): Promise<void>;
  /** Disabling also ends every open session. */
  setDisabled(uid: string, isDisabled: boolean): Promise<void>;
  /** Removes the authenticator app and ends every open session. */
  resetSecondFactor(uid: string): Promise<void>;
}

const hasCode = (error: unknown, code: string) =>
  typeof error === "object" && error !== null && "code" in error && error.code === code;

/** Runs a lookup and turns "no such user" into null. */
async function orNull(lookup: Promise<UserRecord>): Promise<UserRecord | null> {
  try {
    return await lookup;
  } catch (error) {
    if (hasCode(error, "auth/user-not-found")) {
      return null;
    }
    throw error;
  }
}

export const firebaseStaffAccounts: StaffAccounts = {
  async findByEmail(email) {
    const user = await orNull(getAuth().getUserByEmail(email));
    return user && { uid: user.uid, isClaimed: user.emailVerified || !!user.phoneNumber };
  },

  async save(uid, email, displayName) {
    const profile = { email, displayName, disabled: false };
    if (await orNull(getAuth().getUser(uid))) {
      await getAuth().updateUser(uid, profile);
    } else {
      await getAuth().createUser({ uid, ...profile });
    }
  },

  async remove(uid) {
    if (await orNull(getAuth().getUser(uid))) {
      await getAuth().deleteUser(uid);
    }
  },

  async setDisabled(uid, isDisabled) {
    await getAuth().updateUser(uid, { disabled: isDisabled });
    if (isDisabled) {
      await getAuth().revokeRefreshTokens(uid);
    }
  },

  async resetSecondFactor(uid) {
    await getAuth().updateUser(uid, { multiFactor: { enrolledFactors: null } });
    await getAuth().revokeRefreshTokens(uid);
  },
};
