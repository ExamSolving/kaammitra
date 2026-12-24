import { initializeApp } from "firebase/app";
import { initializeAppCheck, ReCaptchaEnterpriseProvider } from "firebase/app-check";
import { browserSessionPersistence, connectAuthEmulator, initializeAuth, type Auth } from "firebase/auth";
import { connectFirestoreEmulator, getFirestore, type Firestore } from "firebase/firestore/lite";
import { connectFunctionsEmulator, getFunctions, type Functions } from "firebase/functions";
import { firebaseConfig, functionsRegion, recaptchaSiteKey } from "@/config/firebase";

/** True only for `npm run dev`, which uses the emulators on this computer. */
export const isEmulator = process.env.NEXT_PUBLIC_EMULATOR === "1";

/** Names of the values that are still empty in src/config/firebase.ts. */
export const missingSettings: string[] = isEmulator
  ? []
  : Object.entries({
      apiKey: firebaseConfig.apiKey,
      appId: firebaseConfig.appId,
      recaptchaSiteKey,
    })
      .filter(([, value]) => value === "")
      .map(([name]) => name);

interface Firebase {
  auth: Auth;
  db: Firestore;
  functions: Functions;
}

let services: Firebase | undefined;

/** Connects on first use, in the browser. Pages are built without Firebase. */
export function firebase(): Firebase {
  if (!services) {
    const app = initializeApp(
      isEmulator ? { ...firebaseConfig, apiKey: "local", appId: "local" } : firebaseConfig,
    );
    if (!isEmulator) {
      initializeAppCheck(app, {
        provider: new ReCaptchaEnterpriseProvider(recaptchaSiteKey),
        isTokenAutoRefreshEnabled: true,
      });
    }
    services = {
      // The login ends when the tab is closed.
      auth: initializeAuth(app, { persistence: browserSessionPersistence }),
      db: getFirestore(app),
      functions: getFunctions(app, functionsRegion),
    };
    if (isEmulator) {
      connectAuthEmulator(services.auth, "http://127.0.0.1:9099", { disableWarnings: true });
      connectFirestoreEmulator(services.db, "127.0.0.1", 8080);
      connectFunctionsEmulator(services.functions, "127.0.0.1", 5001);
    }
  }
  return services;
}
