import {
  getMultiFactorResolver,
  multiFactor,
  onAuthStateChanged,
  reload,
  sendEmailVerification,
  sendPasswordResetEmail,
  signInWithEmailAndPassword,
  signOut,
  TotpMultiFactorGenerator,
  type MultiFactorError,
  type MultiFactorResolver,
  type TotpSecret,
  type User,
} from "firebase/auth";
import { callBackend } from "@/lib/backend";
import { firebase, isEmulator } from "@/lib/firebase";
import type { Role } from "@/lib/permissions";

export interface Staff {
  uid: string;
  email: string;
  displayName: string;
  role: Role;
  /** Empty means every town. */
  zoneIds: string[];
  signedInAt: number;
}

/** What still has to happen after the password was accepted. */
export type LoginStep = "verify_email" | "set_up_second_factor" | "sign_in_again" | "done";

export type LoginProblem = "wrong" | "tooMany" | "disabled" | "code" | "relogin" | "notEnabled" | "offline" | "unexpected";

const PROBLEMS: Record<string, LoginProblem> = {
  "auth/invalid-credential": "wrong",
  "auth/invalid-login-credentials": "wrong",
  "auth/wrong-password": "wrong",
  "auth/user-not-found": "wrong",
  "auth/invalid-email": "wrong",
  "auth/too-many-requests": "tooMany",
  "auth/user-disabled": "disabled",
  "auth/invalid-verification-code": "code",
  "auth/totp-challenge-timeout": "relogin",
  "auth/code-expired": "relogin",
  "auth/requires-recent-login": "relogin",
  "auth/user-token-expired": "relogin",
  "auth/operation-not-allowed": "notEnabled",
  "auth/network-request-failed": "offline",
};

const codeOf = (error: unknown) => (error as { code?: string } | null)?.code ?? "";
export const loginProblem = (error: unknown): LoginProblem => PROBLEMS[codeOf(error)] ?? "unexpected";

export const watchUser = (listener: (user: User | null) => void) =>
  onAuthStateChanged(firebase().auth, listener);

export const endLogin = () => signOut(firebase().auth);

/** Returns a resolver when the code of the authenticator app is needed too. */
export async function signIn(email: string, password: string): Promise<MultiFactorResolver | null> {
  const { auth } = firebase();
  try {
    await signInWithEmailAndPassword(auth, email.trim(), password);
    return null;
  } catch (error) {
    if (codeOf(error) === "auth/multi-factor-auth-required") {
      return getMultiFactorResolver(auth, error as MultiFactorError);
    }
    throw error;
  }
}

export async function confirmCode(resolver: MultiFactorResolver, code: string): Promise<void> {
  const factor = resolver.hints.find((hint) => hint.factorId === TotpMultiFactorGenerator.FACTOR_ID);
  if (!factor) {
    throw new Error("This account has no authenticator app.");
  }
  await resolver.resolveSignIn(TotpMultiFactorGenerator.assertionForSignIn(factor.uid, code));
}

/** Never says whether an account exists, so strangers learn nothing. */
export async function sendPasswordLink(email: string): Promise<void> {
  try {
    await sendPasswordResetEmail(firebase().auth, email.trim());
  } catch (error) {
    if (codeOf(error) !== "auth/user-not-found") throw error;
  }
}

export const sendVerification = (user: User) => sendEmailVerification(user);

export async function isEmailVerified(user: User): Promise<boolean> {
  await reload(user);
  return user.emailVerified;
}

export async function nextStep(user: User): Promise<LoginStep> {
  // The local emulator has no authenticator app.
  if (isEmulator) return "done";
  if (!user.emailVerified) return "verify_email";
  if (multiFactor(user).enrolledFactors.length === 0) return "set_up_second_factor";
  const { signInSecondFactor } = await user.getIdTokenResult();
  return signInSecondFactor ? "done" : "sign_in_again";
}

export interface SecondFactorSetup {
  secret: TotpSecret;
  /** For the QR code. */
  link: string;
}

export async function startSecondFactorSetup(user: User): Promise<SecondFactorSetup> {
  const session = await multiFactor(user).getSession();
  const secret = await TotpMultiFactorGenerator.generateSecret(session);
  return { secret, link: secret.generateQrCodeUrl(user.email ?? "", "KaamMitra Admin") };
}

export async function finishSecondFactorSetup(user: User, secret: TotpSecret, code: string): Promise<void> {
  const assertion = TotpMultiFactorGenerator.assertionForEnrollment(secret, code);
  await multiFactor(user).enroll(assertion, "Authenticator app");
}

/** Checks the staff record and activates an invitation at the first login. */
export async function startSession(user: User): Promise<Staff> {
  const { authTime } = await user.getIdTokenResult();
  const access = await callBackend<{ role: Role; zoneIds: string[] }>("startStaffSession");
  return {
    ...access,
    uid: user.uid,
    email: user.email ?? "",
    displayName: user.displayName ?? "",
    signedInAt: Date.parse(authTime),
  };
}
