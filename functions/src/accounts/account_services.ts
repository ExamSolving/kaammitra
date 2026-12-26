import { getAuth } from "firebase-admin/auth";
import { getStorage } from "firebase-admin/storage";

/** What belongs to an account outside the database. Safe to repeat. */
export interface AccountServices {
  deleteLogin(uid: string): Promise<void>;
  deleteFolder(path: string): Promise<void>;
}

export const firebaseAccountServices: AccountServices = {
  async deleteLogin(uid) {
    try {
      await getAuth().deleteUser(uid);
    } catch (error) {
      if ((error as { code?: string }).code !== "auth/user-not-found") {
        throw error;
      }
    }
  },
  async deleteFolder(path) {
    const [files] = await getStorage()
      .bucket(`${process.env["GCLOUD_PROJECT"] ?? ""}.firebasestorage.app`)
      .getFiles({ prefix: path });
    for (const file of files) {
      await file.delete({ ignoreNotFound: true });
    }
  },
};
