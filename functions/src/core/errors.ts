import { HttpsError, type FunctionsErrorCode } from "firebase-functions/v2/https";

/** Must match packages/contracts/error_codes.json; a test checks this. */
export const ERROR_CODES = {
  "sign-in-required": "unauthenticated",
  "app-not-verified": "permission-denied",
  "second-factor-required": "permission-denied",
  "profile-required": "failed-precondition",
  "account-blocked": "permission-denied",
  "permission-denied": "permission-denied",
  "invalid-input": "invalid-argument",
  "too-many-requests": "resource-exhausted",
  "request-conflict": "already-exists",
  "not-found": "not-found",
  "not-allowed-now": "failed-precondition",
  unexpected: "internal",
} as const satisfies Record<string, FunctionsErrorCode>;

export type ErrorCode = keyof typeof ERROR_CODES;

export interface ErrorDetails {
  /** Names of the wrong fields. Never their values. */
  fields?: string[];
  retryAfterSeconds?: number;
}

/** An expected refusal. The app turns the code into Hindi or English text. */
export class AppError extends Error {
  constructor(
    readonly code: ErrorCode,
    readonly details: ErrorDetails = {},
  ) {
    super(code);
    this.name = "AppError";
  }
}

/** Callers only ever see a known code, never an internal message. */
export function toHttpsError(error: unknown): HttpsError {
  const known = error instanceof AppError ? error : new AppError("unexpected");
  return new HttpsError(ERROR_CODES[known.code], known.code, {
    code: known.code,
    ...known.details,
  });
}
