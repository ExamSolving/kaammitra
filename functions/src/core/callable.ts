import { getApps, initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onCall, type CallableFunction, type CallableOptions } from "firebase-functions/v2/https";
import type { z } from "zod";
import { AppError, toHttpsError } from "./errors.js";
import { runSecureCall, type Dependencies, type SecureCallOptions } from "./secure_call.js";
import { settingsLoader } from "./settings.js";

export const isEmulator = process.env["FUNCTIONS_EMULATOR"] === "true";

let dependencies: Dependencies | undefined;

function getDependencies(): Dependencies {
  if (!dependencies) {
    if (getApps().length === 0) {
      initializeApp();
    }
    const db = getFirestore();
    dependencies = {
      db,
      loadSettings: settingsLoader(db),
      now: () => new Date(),
      isEmulator,
      warn: (message, details) => logger.warn(message, details),
    };
  }
  return dependencies;
}

/** The only way to publish a function that apps can call. */
export function secureCallable<Schema extends z.ZodType>(
  options: SecureCallOptions<Schema>,
  /** Only for functions that need more than the usual memory or time. */
  runtime: Pick<CallableOptions, "memory" | "timeoutSeconds" | "concurrency"> = {},
): CallableFunction<unknown, Promise<Record<string, unknown>>> {
  return onCall(runtime, async (request) => {
    const startedAt = Date.now();
    const auth = request.auth;
    try {
      const result = await runSecureCall(
        options,
        {
          data: request.data,
          isAppVerified: request.app !== undefined,
          caller: auth
            ? {
                uid: auth.uid,
                phone: auth.token.phone_number ?? null,
                authTime: auth.token.auth_time,
                hasSecondFactor: auth.token.firebase.sign_in_second_factor !== undefined,
              }
            : null,
        },
        getDependencies(),
      );
      logger.info("Call finished", { name: options.name, ms: Date.now() - startedAt });
      return result;
    } catch (error) {
      if (error instanceof AppError) {
        logger.info("Call refused", { name: options.name, code: error.code });
      } else {
        logger.error("Call failed", { name: options.name, uid: auth?.uid, error });
      }
      throw toHttpsError(error);
    }
  });
}
