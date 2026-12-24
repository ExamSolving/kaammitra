"use client";

import { useQueryClient } from "@tanstack/react-query";
import type { User } from "firebase/auth";
import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { missingSettings } from "@/lib/firebase";
import { toAppError } from "@/lib/backend";
import { endLogin, nextStep, startSession, watchUser, type Staff } from "./api";
import { sessionEnd, type EndReason } from "./session_limits";

export type Session =
  | { state: "loading" }
  | { state: "not_configured" }
  | { state: "signed_out"; reason?: EndReason | "relogin" }
  | { state: "verify_email" | "set_up_second_factor"; user: User }
  | { state: "no_access"; email: string }
  | { state: "failed"; error: unknown }
  | { state: "ready"; staff: Staff };

interface SessionControls {
  session: Session;
  signOut: (reason?: EndReason | "relogin") => Promise<void>;
  /** Looks again, for example after the email was confirmed. */
  refresh: () => void;
}

const SessionContext = createContext<SessionControls | null>(null);

export function useSession(): SessionControls {
  const controls = useContext(SessionContext);
  if (!controls) throw new Error("SessionProvider is missing.");
  return controls;
}

/** For screens behind the login. */
export function useStaff(): Staff {
  const { session } = useSession();
  if (session.state !== "ready") throw new Error("This screen needs a signed-in staff member.");
  return session.staff;
}

export function SessionProvider({ children }: { children: ReactNode }) {
  const queries = useQueryClient();
  const [session, setSession] = useState<Session>({ state: "loading" });
  const [user, setUser] = useState<User | null>();
  const [round, setRound] = useState(0);
  const reason = useRef<EndReason | "relogin">(undefined);

  const signOut = useCallback(
    async (why?: EndReason | "relogin") => {
      reason.current = why;
      await endLogin();
      // The next person at this computer must not see this person's data.
      queries.clear();
    },
    [queries],
  );

  useEffect(() => {
    if (missingSettings.length > 0) {
      setSession({ state: "not_configured" });
      return;
    }
    return watchUser(setUser);
  }, []);

  useEffect(() => {
    if (user === undefined) return;
    if (user === null) {
      setSession({ state: "signed_out", reason: reason.current });
      return;
    }
    reason.current = undefined;
    let isCurrent = true;
    const show = (next: Session) => isCurrent && setSession(next);
    show({ state: "loading" });
    (async () => {
      try {
        const step = await nextStep(user);
        if (step === "sign_in_again") return await signOut("relogin");
        if (step !== "done") return show({ state: step, user });
        show({ state: "ready", staff: await startSession(user) });
      } catch (error) {
        const { code } = toAppError(error);
        if (!isCurrent) return;
        if (code === "permission-denied") show({ state: "no_access", email: user.email ?? "" });
        else if (code === "sign-in-required" || code === "second-factor-required") await signOut("relogin");
        else show({ state: "failed", error });
      }
    })();
    return () => {
      isCurrent = false;
    };
  }, [user, round, signOut]);

  const signedInAt = session.state === "ready" ? session.staff.signedInAt : null;
  useEffect(() => {
    if (signedInAt === null) return;
    let lastActivity = Date.now();
    const check = () => {
      const end = sessionEnd(Date.now(), lastActivity, signedInAt);
      if (end) void signOut(end);
      return end;
    };
    const onActivity = () => {
      // Waking a sleeping laptop also moves the mouse, so check first.
      if (!check()) lastActivity = Date.now();
    };
    const timer = setInterval(check, 15_000);
    const events = ["pointerdown", "pointermove", "keydown", "wheel"] as const;
    events.forEach((name) => window.addEventListener(name, onActivity, { passive: true }));
    return () => {
      clearInterval(timer);
      events.forEach((name) => window.removeEventListener(name, onActivity));
    };
  }, [signedInAt, signOut]);

  const refresh = useCallback(() => setRound((count) => count + 1), []);
  return <SessionContext value={{ session, signOut, refresh }}>{children}</SessionContext>;
}
