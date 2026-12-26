import type { Firestore, Transaction } from "firebase-admin/firestore";
import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";

export const userId = z.string().regex(/^[A-Za-z0-9_-]{3,128}$/);

/**
 * "own" when `uid` blocked the other person, "other" the other way round.
 * Nobody is told that somebody blocked them.
 */
export async function blockBetween(
  { db, tx }: { db: Firestore; tx: Transaction },
  uid: string,
  otherUid: string,
): Promise<"own" | "other" | null> {
  const [own, other] = await Promise.all(
    [`users/${uid}/blocks/${otherUid}`, `users/${otherUid}/blocks/${uid}`].map(
      async (path) => (await tx.get(db.doc(path))).data(),
    ),
  );
  return own ? "own" : other ? "other" : null;
}

/** Workers are known by their public name, everybody else by the first name. */
export function publicName(
  user: Record<string, unknown> | undefined,
  worker: Record<string, unknown> | undefined,
): string {
  return worker?.["verificationStatus"] === "approved"
    ? String(worker["displayName"])
    : String(user?.["displayName"] ?? "").split(" ")[0]!;
}

/** Reads now; the returned function saves the block. */
export async function prepareBlock(
  { db, tx, uid, now }: CallContext<unknown>,
  otherUid: string,
  source: "report" | "block",
): Promise<() => void> {
  if (otherUid === uid) {
    throw new AppError("not-allowed-now", { fields: ["userId"] });
  }
  const user = (await tx.get(db.doc(`users/${otherUid}`))).data();
  const worker = (await tx.get(db.doc(`workers/${otherUid}`))).data();
  if (!user) {
    throw new AppError("not-found");
  }
  return () =>
    tx.set(db.doc(`users/${uid}/blocks/${otherUid}`), {
      // Also a field, so that it can be found when that account is deleted.
      otherUid,
      name: publicName(user, worker),
      source,
      createdAt: now,
      schemaVersion: 1,
    });
}

const blockInput = z.strictObject({ userId, isBlocked: z.boolean() });

/**
 * Stops new enquiries and new looks at phone numbers between two people, in
 * both directions. Work that was agreed before stays as it is.
 */
export const blockUserOptions: UserCallOptions<typeof blockInput> = {
  name: "blockUser",
  access: "user",
  input: blockInput,
  rateLimit: "blockUser",
  handler: async (context) => {
    const { input, db, tx, uid } = context;
    if (input.isBlocked) {
      (await prepareBlock(context, input.userId, "block"))();
    } else {
      tx.delete(db.doc(`users/${uid}/blocks/${input.userId}`));
    }
    return { isBlocked: input.isBlocked };
  },
};

export const blockUser = secureCallable(blockUserOptions);
