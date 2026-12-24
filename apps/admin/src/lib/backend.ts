import { httpsCallable } from "firebase/functions";
import errorCodes from "@shared/contracts/error_codes.json";
import { firebase } from "./firebase";

export type ErrorCode = keyof typeof errorCodes | "offline";

/** An error that `errorMessage` can explain. */
export class AppError extends Error {
  constructor(
    readonly code: ErrorCode,
    /** Names of the wrong fields, for example "name.hi". */
    readonly fields: string[] = [],
    /** Technical code of an unknown error, for support. Never private data. */
    readonly reference = "",
  ) {
    super(code);
    this.name = "AppError";
  }
}

/** Every change goes through a Cloud Function. The browser never writes data. */
export async function callBackend<Result = unknown>(
  name: string,
  payload: Record<string, unknown> = {},
): Promise<Result> {
  try {
    const call = httpsCallable<unknown, Result>(firebase().functions, name);
    const { data } = await call({ requestId: crypto.randomUUID(), payload });
    return data;
  } catch (error) {
    throw toAppError(error);
  }
}

/** Turns errors of Cloud Functions and Firestore into an AppError. */
export function toAppError(error: unknown): AppError {
  if (error instanceof AppError) {
    return error;
  }
  const { code = "", details } = (error ?? {}) as {
    code?: string;
    details?: { code?: string; fields?: string[] };
  };
  if (details?.code && details.code in errorCodes) {
    return new AppError(details.code as ErrorCode, details.fields, code);
  }
  if (typeof navigator !== "undefined" && !navigator.onLine) {
    return new AppError("offline");
  }
  const status = code.replace(/^.*\//, "");
  if (status === "unavailable") return new AppError("offline");
  if (status === "permission-denied") return new AppError("permission-denied");
  if (status === "unauthenticated") return new AppError("sign-in-required");
  return new AppError("unexpected", [], /^[a-z/-]{1,60}$/.test(code) ? code : "");
}
