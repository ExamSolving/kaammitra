import { initializeApp } from "firebase/app";
import { initializeAppCheck, ReCaptchaEnterpriseProvider } from "firebase/app-check";
import {
  connectAuthEmulator,
  initializeAuth,
  inMemoryPersistence,
  RecaptchaVerifier,
  signInWithPhoneNumber,
  type Auth,
  type ConfirmationResult,
} from "firebase/auth";
import { connectFunctionsEmulator, getFunctions, httpsCallable, type Functions } from "firebase/functions";
import { firebaseConfig, functionsRegion, recaptchaSiteKey } from "@/config/firebase";
import { toAppError } from "./backend";
import { isEmulator } from "./firebase";

let services: { auth: Auth; functions: Functions } | undefined;

/**
 * A connection of its own for people without the app. It never touches a staff
 * login in the same browser, and forgets everything when the page is closed.
 */
function connect() {
  if (!services) {
    const app = initializeApp(
      isEmulator ? { ...firebaseConfig, apiKey: "local", appId: "local" } : firebaseConfig,
      "public",
    );
    if (!isEmulator) {
      initializeAppCheck(app, { provider: new ReCaptchaEnterpriseProvider(recaptchaSiteKey) });
    }
    services = {
      auth: initializeAuth(app, { persistence: inMemoryPersistence }),
      functions: getFunctions(app, functionsRegion),
    };
    if (isEmulator) {
      connectAuthEmulator(services.auth, "http://127.0.0.1:9099", { disableWarnings: true });
      connectFunctionsEmulator(services.functions, "127.0.0.1", 5001);
      services.auth.settings.appVerificationDisabledForTesting = true;
    }
  }
  return services;
}

/** Sends a code by SMS. `boxId` names an empty element for Google's check. */
export async function sendCode(phone: string, boxId: string): Promise<ConfirmationResult> {
  const { auth } = connect();
  const verifier = new RecaptchaVerifier(auth, boxId, { size: "invisible" });
  try {
    return await signInWithPhoneNumber(auth, phone, verifier);
  } finally {
    // It can be used once only.
    verifier.clear();
  }
}

/** Signs in with the code, asks for the deletion and signs out again. */
export async function requestDeletion(confirmation: ConfirmationResult, code: string): Promise<void> {
  const { auth, functions } = connect();
  if (!auth.currentUser) {
    await confirmation.confirm(code);
  }
  try {
    await httpsCallable(functions, "requestAccountDeletion")({
      requestId: crypto.randomUUID(),
      payload: { action: "request", source: "website" },
    });
  } catch (error) {
    throw toAppError(error);
  }
  await auth.signOut();
}
