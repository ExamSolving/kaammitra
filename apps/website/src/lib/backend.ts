import { httpsCallable } from "firebase/functions";
import errorCodes from "@shared/contracts/error_codes.json";
import { firebase } from "./firebase";

export type ErrorCode = keyof typeof errorCodes | "offline";

/** An error that `errorText` can explain. */
export class AppError extends Error {
  constructor(
    readonly code: ErrorCode,
    /** What was wrong, for example "linkUsed". */
    readonly fields: string[] = [],
  ) {
    super(code);
    this.name = "AppError";
  }
}

/** Every change goes through a Cloud Function. The browser never writes data. */
export async function callBackend<Result>(name: string, payload: Record<string, unknown>): Promise<Result> {
  try {
    const call = httpsCallable<unknown, Result>(firebase().functions, name);
    return (await call({ requestId: crypto.randomUUID(), payload })).data;
  } catch (error) {
    throw toAppError(error);
  }
}

export function toAppError(error: unknown): AppError {
  if (error instanceof AppError) return error;
  const { code = "", details } = (error ?? {}) as { code?: string; details?: { code?: string; fields?: string[] } };
  if (details?.code && details.code in errorCodes) {
    return new AppError(details.code as ErrorCode, details.fields);
  }
  const status = code.replace(/^.*\//, "");
  if ((typeof navigator !== "undefined" && !navigator.onLine) || status === "unavailable") return new AppError("offline");
  return new AppError(status === "unauthenticated" ? "sign-in-required" : "unexpected");
}
