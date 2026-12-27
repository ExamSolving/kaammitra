import { initializeApp } from "firebase/app";
import { initializeAppCheck, ReCaptchaEnterpriseProvider } from "firebase/app-check";
import {
  browserSessionPersistence,
  connectAuthEmulator,
  initializeAuth,
  RecaptchaVerifier,
  signInWithPhoneNumber,
  type Auth,
  type ConfirmationResult,
} from "firebase/auth";
import { connectFirestoreEmulator, getFirestore, type Firestore } from "firebase/firestore/lite";
import { connectFunctionsEmulator, getFunctions, type Functions } from "firebase/functions";
import { firebaseConfig, functionsRegion, recaptchaSiteKey } from "@/config/firebase";

/** True only for `npm run dev`, which uses the emulators on this computer. */
export const isEmulator = process.env.NEXT_PUBLIC_EMULATOR === "1";

interface Firebase {
  auth: Auth;
  db: Firestore;
  functions: Functions;
}

let services: Firebase | undefined;

/** Connects on first use, in the browser. Pages are built without Firebase. */
export function firebase(): Firebase {
  if (!services) {
    const app = initializeApp(isEmulator ? { ...firebaseConfig, apiKey: "local", appId: "local" } : firebaseConfig);
    if (!isEmulator) {
      initializeAppCheck(app, {
        provider: new ReCaptchaEnterpriseProvider(recaptchaSiteKey),
        isTokenAutoRefreshEnabled: true,
      });
    }
    services = {
      // Many share a phone or use a shop's computer: the login ends with the tab.
      auth: initializeAuth(app, { persistence: browserSessionPersistence }),
      db: getFirestore(app),
      functions: getFunctions(app, functionsRegion),
    };
    if (isEmulator) {
      connectAuthEmulator(services.auth, "http://127.0.0.1:9099", { disableWarnings: true });
      connectFirestoreEmulator(services.db, "127.0.0.1", 8080);
      connectFunctionsEmulator(services.functions, "127.0.0.1", 5001);
      services.auth.settings.appVerificationDisabledForTesting = true;
    }
  }
  return services;
}

/** Sends a code by SMS. `boxId` names an empty element for Google's check. */
export async function sendCode(phone: string, boxId: string): Promise<ConfirmationResult> {
  const { auth } = firebase();
  const verifier = new RecaptchaVerifier(auth, boxId, { size: "invisible" });
  try {
    return await signInWithPhoneNumber(auth, phone, verifier);
  } finally {
    // It can be used once only.
    verifier.clear();
  }
}
