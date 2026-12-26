import type { DocumentReference, Transaction } from "firebase-admin/firestore";
import { z } from "zod";
import { AppError } from "../core/errors.js";
import { secureCallable } from "../core/callable.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";

/** Used until app_config/public exists. */
const FIRST_LEGAL_VERSIONS = { privacy: 1, terms: 1 };

const versions = z.strictObject({
  privacy: z.int().min(1).max(1000),
  terms: z.int().min(1).max(1000),
});
const language = z.enum(["hi", "en"]);

type Versions = z.output<typeof versions>;

/**
 * Letters of any script. Digits and links are refused, so nobody can put a
 * phone number into a public name.
 */
export const personName = z
  .string()
  .trim()
  .min(2)
  .max(60)
  .regex(/^[\p{L}\p{M}][\p{L}\p{M} .'\u200c\u200d-]*$/u);

const bootstrapInput = z.strictObject({
  displayName: personName,
  language,
  activeMode: z.enum(["customer", "worker"]),
  acceptedVersions: versions,
  /** The service is for people aged 18 or over. */
  isAdult: z.literal(true),
});

export const bootstrapUserOptions: UserCallOptions<typeof bootstrapInput> = {
  name: "bootstrapUser",
  access: "user",
  allowMissingProfile: true,
  input: bootstrapInput,
  rateLimit: "bootstrapUser",
  handler: async (context) => {
    const { caller, db, input, now, tx, uid, user } = context;
    if (user) {
      // The same person on a second phone keeps the existing profile.
      return { created: false };
    }
    if (!caller.phone) {
      // Staff sign in with email and must never become customers this way.
      throw new AppError("permission-denied");
    }
    await requireCurrentVersions(context, input.acceptedVersions);
    const deletion = (await tx.get(db.doc(`deletion_requests/${uid}`))).data();
    if (deletion?.["status"] === "processing" || deletion?.["status"] === "completed") {
      // The login of a deleted account can stay valid for up to an hour.
      throw new AppError("account-blocked");
    }

    const ref = db.doc(`users/${uid}`);
    tx.create(ref, {
      phone: caller.phone,
      displayName: input.displayName,
      photoPath: null,
      language: input.language,
      activeMode: input.activeMode,
      homeAreaId: null,
      defaultAddressId: null,
      hasWorkerProfile: false,
      accountStatus: "active",
      marketingOptIn: false,
      acceptedVersions: input.acceptedVersions,
      counters: { openEnquiries: 0, lateCancels: 0 },
      lastActiveAt: now,
      createdAt: now,
      updatedAt: now,
      schemaVersion: 1,
    });
    saveConsents(tx, ref, input.acceptedVersions, input.language, now);
    return { created: true };
  },
};

const consentInput = z.strictObject({ acceptedVersions: versions, language });

export const recordConsentOptions: UserCallOptions<typeof consentInput> = {
  name: "recordConsent",
  access: "user",
  input: consentInput,
  rateLimit: "recordConsent",
  handler: async (context) => {
    const { db, input, now, tx, uid } = context;
    await requireCurrentVersions(context, input.acceptedVersions);
    const ref = db.doc(`users/${uid}`);
    tx.update(ref, { acceptedVersions: input.acceptedVersions, updatedAt: now });
    saveConsents(tx, ref, input.acceptedVersions, input.language, now);
    return { acceptedVersions: input.acceptedVersions };
  },
};

/** Nobody can accept a text that was replaced or that does not exist yet. */
async function requireCurrentVersions(
  { db, tx }: Pick<CallContext<unknown>, "db" | "tx">,
  accepted: Versions,
): Promise<void> {
  const config = (await tx.get(db.doc("app_config/public"))).data();
  const saved = versions.safeParse(config?.["legalVersions"]);
  const current = saved.success ? saved.data : FIRST_LEGAL_VERSIONS;
  if (accepted.privacy !== current.privacy || accepted.terms !== current.terms) {
    throw new AppError("not-allowed-now");
  }
}

function saveConsents(
  tx: Transaction,
  user: DocumentReference,
  accepted: Versions,
  shownIn: z.output<typeof language>,
  now: Date,
): void {
  for (const noticeId of ["privacy", "terms"] as const) {
    const version = accepted[noticeId];
    tx.set(user.collection("consents").doc(`${noticeId}_${version}`), {
      noticeId,
      version,
      language: shownIn,
      acceptedAt: now,
      withdrawnAt: null,
      isAdult: true,
      schemaVersion: 1,
    });
  }
}

export const bootstrapUser = secureCallable(bootstrapUserOptions);
export const recordConsent = secureCallable(recordConsentOptions);
