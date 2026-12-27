import { createHash } from "node:crypto";
import type { Firestore, Transaction } from "firebase-admin/firestore";
import { z } from "zod";
import { auditDocument, type AuditEntry } from "./audit.js";
import { AppError } from "./errors.js";
import {
  notificationDocument,
  notificationPath,
  type NotificationInput,
} from "./notifications.js";
import { rateWindow } from "./rate_limit.js";
import type { LimitedAction, Settings } from "./settings.js";
import { toMillis } from "./time.js";
import { hasPermission, readStaff, type Permission, type StaffMember } from "./staff.js";

/** What a function receives after every check has passed. */
export interface CallContext<Input> {
  uid: string;
  caller: Caller;
  input: Input;
  now: Date;
  requestId: string;
  /** Null only for staff calls and when a missing profile is allowed. */
  user: Record<string, unknown> | null;
  db: Firestore;
  /** Do all reads before the first write; Firestore requires it. */
  tx: Transaction;
  notify(input: NotificationInput): void;
  /**
   * Counts towards a limit only in some cases. Functions that always count use
   * the option `rateLimit`. Like every read, it comes before the first write.
   */
  takeLimit(action: LimitedAction, options?: { isHalf: boolean }): Promise<void>;
  /**
   * Runs once after saving, for example a push message. Failure is only logged,
   * unless the task is required: then the caller sees an error and can repeat
   * the action, so the action must be safe to repeat.
   */
  afterCommit(task: () => Promise<void>, options?: { isRequired: boolean }): void;
}

export interface StaffContext<Input> extends CallContext<Input> {
  staff: StaffMember;
  /** Saved together with the change, so neither can exist alone. */
  audit(entry: AuditEntry): void;
}

type JsonObject = Record<string, unknown>;

/** Somebody with a pay link instead of a login. */
export interface LinkContext<Input> extends CallContext<Input> {
  link: { id: string; data: Record<string, unknown> };
}

interface CommonOptions<Schema extends z.ZodType> {
  name: string;
  input: Schema;
  rateLimit?: LimitedAction;
  /**
   * Work with another service after everything is saved, whose result the
   * caller needs. It also runs when a request is repeated, so it must find out
   * by itself what is already done.
   */
  finish?(output: JsonObject, deps: Dependencies): Promise<JsonObject>;
}

export interface UserCallOptions<Schema extends z.ZodType> extends CommonOptions<Schema> {
  access: "user";
  /** Only for the function that creates the profile. */
  allowMissingProfile?: boolean;
  /** May run more than once if Firestore retries. Do not call other services. */
  handler(context: CallContext<z.output<Schema>>): Promise<JsonObject>;
}

export interface StaffCallOptions<Schema extends z.ZodType> extends CommonOptions<Schema> {
  access: "staff";
  /** Null only for calls about the caller's own staff account. */
  permission: Permission | null;
  /** Also lets invited people in, who have not finished their first login. */
  acceptsInvited?: boolean;
  /** Set to false only for calls that change nothing. */
  requiresAudit?: boolean;
  handler(context: StaffContext<z.output<Schema>>): Promise<JsonObject>;
}

/** The input must have a `token`. Its worker counts as the caller. */
export interface LinkCallOptions<Schema extends z.ZodType> extends CommonOptions<Schema> {
  access: "link";
  handler(context: LinkContext<z.output<Schema>>): Promise<JsonObject>;
}

export type SecureCallOptions<Schema extends z.ZodType> =
  | LinkCallOptions<Schema>
  | UserCallOptions<Schema>
  | StaffCallOptions<Schema>;

export interface Caller {
  uid: string;
  /** The verified number of a phone login, or null for staff. */
  phone: string | null;
  /** Seconds since 1970, from the login token. */
  authTime: number;
  hasSecondFactor: boolean;
}

export interface IncomingCall {
  data: unknown;
  caller: Caller | null;
  isAppVerified: boolean;
}

export interface Dependencies {
  db: Firestore;
  loadSettings(now: Date): Promise<Settings>;
  now(): Date;
  /** The local emulator has no App Check and no second factor. */
  isEmulator: boolean;
  warn(message: string, details: JsonObject): void;
}

const STAFF_SESSION_SECONDS = 12 * 60 * 60;
const REQUEST_KEY_HOURS = 24;

const NO_LOGIN: Caller = { uid: "", phone: null, authTime: 0, hasSecondFactor: false };

/** Only this is saved of a pay link, so nobody can read a working one. */
export const hashToken = (token: string): string => createHash("sha256").update(token).digest("hex");

const envelope = z.strictObject({
  requestId: z.string().regex(/^[A-Za-z0-9-]{16,64}$/),
  payload: z.unknown(),
});

/** Runs every safety step in a fixed order, then the function itself. */
export async function runSecureCall<Schema extends z.ZodType>(
  options: SecureCallOptions<Schema>,
  call: IncomingCall,
  deps: Dependencies,
): Promise<JsonObject> {
  const now = deps.now();

  // 1. Who is calling? Checked first, so strangers never cause a database read.
  const caller = options.access === "link" ? NO_LOGIN : call.caller;
  if (!caller) {
    throw new AppError("sign-in-required");
  }

  // 2. Is this our app?
  const settings = await deps.loadSettings(now);
  if (!call.isAppVerified && !deps.isEmulator) {
    if (settings.appCheckMode === "enforce") {
      throw new AppError("app-not-verified");
    }
    deps.warn("Unverified app", { name: options.name });
  }
  if (options.access === "staff") {
    if (now.getTime() / 1000 - caller.authTime > STAFF_SESSION_SECONDS) {
      throw new AppError("sign-in-required");
    }
    if (!caller.hasSecondFactor && !deps.isEmulator) {
      throw new AppError("second-factor-required");
    }
  }

  // 3. Is the request well formed?
  const { requestId, payload } = parse(envelope, call.data);
  const input = parse(options.input, payload ?? {});
  const inputHash = createHash("sha256")
    .update(stableJson({ name: options.name, input }))
    .digest("hex");

  let afterCommit: { task: () => Promise<void>; isRequired: boolean }[] = [];

  const result = await deps.db.runTransaction(async (tx) => {
    // Firestore may run this block again, so nothing may carry over.
    afterCommit = [];
    const { db } = deps;
    let uid = caller.uid;
    let link: LinkContext<unknown>["link"] | null = null;
    if (options.access === "link") {
      link = await openLink(tx, db, (input as { token: string }).token, now);
      uid = String(link.data["workerId"]);
    }

    // 4. Is the account in good standing, and allowed to do this?
    let user: JsonObject | null = null;
    let staff: StaffMember | null = null;
    if (options.access === "staff") {
      staff = readStaff(
        uid,
        (await tx.get(db.doc(`admin_users/${uid}`))).data(),
        options.acceptsInvited ? ["active", "invited"] : ["active"],
      );
      if (!staff || (options.permission && !hasPermission(staff.role, options.permission))) {
        throw new AppError("permission-denied");
      }
    } else {
      user = (await tx.get(db.doc(`users/${uid}`))).data() ?? null;
      if (!user && !(options.access === "user" && options.allowMissingProfile)) {
        throw new AppError("profile-required");
      }
      if (user && user["accountStatus"] !== "active") {
        throw new AppError("account-blocked");
      }
    }

    // 5. Was this request already handled?
    const keyRef = db.doc(`request_keys/${link?.id ?? uid}_${requestId}`);
    const earlier = (await tx.get(keyRef)).data();
    if (earlier) {
      if (earlier["inputHash"] !== inputHash) {
        throw new AppError("request-conflict");
      }
      return earlier["result"] as JsonObject;
    }

    // 6. Is the caller within the limit?
    const saveCount = options.rateLimit
      ? await checkRateLimit(tx, db, options.rateLimit, link?.id ?? uid, settings, now)
      : null;

    // 7. Do the work.
    const writes: (() => void)[] = [];
    let audits = 0;
    const context: CallContext<z.output<Schema>> = {
      uid,
      caller,
      input,
      now,
      requestId,
      user,
      db,
      tx,
      notify: (item) =>
        writes.push(() =>
          tx.create(db.doc(notificationPath(item)), notificationDocument(item, now)),
        ),
      takeLimit: async (action, { isHalf } = { isHalf: false }) => {
        writes.push(await checkRateLimit(tx, db, action, uid, settings, now, isHalf));
      },
      afterCommit: (task, { isRequired } = { isRequired: false }) =>
        afterCommit.push({ task, isRequired }),
    };

    let output: JsonObject;
    if (options.access === "staff") {
      const member = staff as StaffMember;
      output = await options.handler({
        ...context,
        staff: member,
        audit: (entry) => {
          audits += 1;
          writes.push(() =>
            tx.create(
              db.collection("audit_logs").doc(),
              auditDocument(entry, member, requestId, now),
            ),
          );
        },
      });
      if (audits === 0 && options.requiresAudit !== false) {
        throw new Error(`${options.name} changed data without an audit entry.`);
      }
    } else if (options.access === "link") {
      output = await options.handler({ ...context, link: link as LinkContext<unknown>["link"] });
    } else {
      output = await options.handler(context);
    }

    // 8. Save the records together with the change itself.
    writes.forEach((write) => write());
    saveCount?.();
    tx.create(keyRef, {
      action: options.name,
      inputHash,
      result: output,
      expireAt: new Date(now.getTime() + REQUEST_KEY_HOURS * 60 * 60 * 1000),
    });
    return output;
  });

  let isIncomplete = false;
  for (const { task, isRequired } of afterCommit) {
    try {
      await task();
    } catch (error) {
      // The change is already saved, so an optional task must not look like a
      // failure of the whole call.
      deps.warn("Follow-up failed", { name: options.name, error: String(error) });
      isIncomplete ||= isRequired;
    }
  }
  if (isIncomplete) {
    throw new AppError("unexpected");
  }
  return options.finish ? options.finish(result, deps) : result;
}

/** A wrong, old or stopped link looks the same as one that never existed. */
async function openLink(tx: Transaction, db: Firestore, token: string, now: Date) {
  const id = hashToken(token);
  const data = (await tx.get(db.doc(`pay_links/${id}`))).data();
  if (!data || data["revokedAt"] || toMillis(data["expiresAt"]) <= now.getTime()) {
    throw new AppError("not-found");
  }
  return { id, data };
}

async function checkRateLimit(
  tx: Transaction,
  db: Firestore,
  action: LimitedAction,
  uid: string,
  settings: Settings,
  now: Date,
  /** New accounts start with half of some limits. */
  isHalf = false,
): Promise<() => void> {
  const limit = settings.limits[action];
  const max = isHalf ? Math.ceil(limit.max / 2) : limit.max;
  const window = rateWindow(limit.per, now);
  const ref = db.doc(`rate_limits/${action}_${uid}_${window.key}`);
  const saved: unknown = (await tx.get(ref)).data()?.["count"];
  const count = typeof saved === "number" ? saved : 0;
  if (count >= max) {
    throw new AppError("too-many-requests", {
      retryAfterSeconds: Math.ceil((window.endsAt.getTime() - now.getTime()) / 1000),
    });
  }
  return () => tx.set(ref, { count: count + 1, expireAt: window.endsAt });
}

function parse<Schema extends z.ZodType>(schema: Schema, value: unknown): z.output<Schema> {
  const result = schema.safeParse(value);
  if (result.success) {
    return result.data;
  }
  const fields = result.error.issues.flatMap((issue) =>
    issue.code === "unrecognized_keys"
      ? issue.keys.map((key) => [...issue.path, key].join("."))
      : [issue.path.join(".")],
  );
  throw new AppError("invalid-input", {
    fields: [...new Set(fields.filter((field) => field !== ""))].slice(0, 20),
  });
}

/** The same content always gives the same text, whatever the key order. */
function stableJson(value: unknown): string {
  return JSON.stringify(value, (_key, item: unknown) =>
    typeof item === "object" && item !== null && !Array.isArray(item)
      ? Object.fromEntries(
          Object.entries(item).sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)),
        )
      : item,
  );
}
