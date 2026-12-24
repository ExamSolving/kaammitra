/**
 * From the Firebase console: Project settings > Your apps > Web app. These
 * values are not secret; every website that uses Firebase shows them. Rules and
 * Cloud Functions protect the data.
 */
export const firebaseConfig: Record<
  "apiKey" | "appId" | "authDomain" | "projectId" | "messagingSenderId",
  string
> = {
  apiKey: "AIzaSyBLM_u2jnBxddUoqdAkHWkodu6qBUtd9Gk",
  appId: "1:851550097836:web:7fe98f75c8530a36f02a09",
  authDomain: "kaammitra-c4b5f.firebaseapp.com",
  projectId: "kaammitra-c4b5f",
  messagingSenderId: "851550097836",
};

/** The site key (not the secret key) of reCAPTCHA Enterprise, for App Check. */
export const recaptchaSiteKey: string =
  "6Lfq8E4uAAAAADMzy4EprSkwc_0PZAIsHlQesXFT";

export const functionsRegion = "asia-south1";
