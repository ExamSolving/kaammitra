"use client";

import { useMutation } from "@tanstack/react-query";
import type { MultiFactorResolver } from "firebase/auth";
import Image from "next/image";
import { useState, type ReactNode } from "react";
import { Button } from "@/components/button";
import { TextField } from "@/components/field";
import { Message } from "@/components/message";
import { errorMessage } from "@/lib/error_message";
import { isEmulator, missingSettings } from "@/lib/firebase";
import { en } from "@/text/en";
import { confirmCode, sendPasswordLink, signIn } from "./api";
import { SecondFactorSetupForm, VerifyEmail } from "./account_setup";
import { CodeField } from "./code_field";
import { LoginError } from "./login_error";
import { useSession, type Session } from "./session";

const text = en.login;

/** Everything a person can see before the portal opens. */
export function LoginScreen({ session }: { session: Exclude<Session, { state: "ready" }> }) {
  const { signOut, refresh } = useSession();
  switch (session.state) {
    case "loading":
      return (
        <main className="grid min-h-dvh place-items-center text-ink-muted" aria-busy>
          {en.loading}
        </main>
      );
    case "not_configured":
      return (
        <LoginFrame title={text.title}>
          <Message kind="warning">{text.notConfigured(missingSettings.join(", "))}</Message>
        </LoginFrame>
      );
    case "signed_out":
      return <SignIn reason={session.reason} />;
    case "verify_email":
      return (
        <LoginFrame title={text.verifyTitle} onSignOut={signOut}>
          <VerifyEmail user={session.user} />
        </LoginFrame>
      );
    case "set_up_second_factor":
      return (
        <LoginFrame title={text.setupTitle} intro={text.setupIntro} onSignOut={signOut}>
          <SecondFactorSetupForm user={session.user} />
        </LoginFrame>
      );
    case "no_access":
      return (
        <LoginFrame title={text.noAccessTitle} onSignOut={signOut}>
          <Message kind="warning">{text.noAccess(session.email)}</Message>
        </LoginFrame>
      );
    case "failed":
      return (
        <LoginFrame title={text.title} onSignOut={signOut}>
          <Message kind="error">{errorMessage(session.error)}</Message>
          <Button onClick={refresh}>{en.retry}</Button>
        </LoginFrame>
      );
  }
}

function LoginFrame({
  title,
  intro,
  onSignOut,
  children,
}: {
  title: string;
  intro?: string;
  onSignOut?: () => Promise<void>;
  children: ReactNode;
}) {
  return (
    <main className="grid min-h-dvh place-items-center bg-navy p-4">
      <div className="w-full max-w-md overflow-hidden rounded-2xl bg-surface shadow-dialog">
        <div className="flex h-1.5" aria-hidden>
          <div className="flex-1 bg-primary" />
          <div className="flex-1 bg-orange" />
        </div>
        <div className="flex flex-col gap-5 p-6 sm:p-8">
          <div className="flex items-center gap-3">
            <Image src="/mark.png" alt="" width={59} height={48} unoptimized priority />
            <Image src="/wordmark.png" alt="KaamMitra" width={165} height={28} unoptimized priority />
          </div>
          <div>
            <h1 className="text-2xl text-navy">{title}</h1>
            {intro && <p className="mt-1 text-ink-muted">{intro}</p>}
          </div>
          {children}
          {onSignOut && (
            <Button kind="quiet" onClick={() => void onSignOut()}>
              {en.nav.signOut}
            </Button>
          )}
          {isEmulator && <p className="text-sm text-warning-text">{text.emulator}</p>}
        </div>
      </div>
    </main>
  );
}

function SignIn({ reason }: { reason?: "idle" | "expired" | "relogin" }) {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [isResetting, setIsResetting] = useState(false);
  const [resolver, setResolver] = useState<MultiFactorResolver | null>(null);
  const login = useMutation({
    mutationFn: () => signIn(email, password),
    onSuccess: setResolver,
  });
  const reset = useMutation({ mutationFn: () => sendPasswordLink(email) });

  if (resolver) {
    return (
      <CodeStep
        resolver={resolver}
        onBack={() => {
          setResolver(null);
          setPassword("");
        }}
      />
    );
  }

  const emailField = (
    <TextField
      label={text.email}
      type="email"
      autoComplete="username"
      required
      value={email}
      onChange={(event) => setEmail(event.target.value)}
    />
  );

  if (isResetting) {
    return (
      <LoginFrame title={text.setPassword} intro={text.setPasswordIntro}>
        <form
          className="flex flex-col gap-5"
          onSubmit={(event) => {
            event.preventDefault();
            reset.mutate();
          }}
        >
          {emailField}
          {reset.isError && <LoginError error={reset.error} />}
          {reset.isSuccess && <Message kind="info">{text.linkSent}</Message>}
          <Button type="submit" isBusy={reset.isPending}>
            {text.sendLink}
          </Button>
          <Button kind="quiet" onClick={() => setIsResetting(false)}>
            {text.back}
          </Button>
        </form>
      </LoginFrame>
    );
  }

  return (
    <LoginFrame title={text.title} intro={text.intro}>
      {reason && !login.isError && (
        <Message kind="info">{reason === "relogin" ? text.errors.relogin : text[reason]}</Message>
      )}
      <form
        className="flex flex-col gap-5"
        onSubmit={(event) => {
          event.preventDefault();
          login.mutate();
        }}
      >
        {emailField}
        <TextField
          label={text.password}
          type="password"
          autoComplete="current-password"
          required
          value={password}
          onChange={(event) => setPassword(event.target.value)}
        />
        {login.isError && <LoginError error={login.error} />}
        <Button type="submit" isBusy={login.isPending}>
          {text.signIn}
        </Button>
        <Button
          kind="quiet"
          onClick={() => {
            reset.reset();
            setIsResetting(true);
          }}
        >
          {text.setPassword}
        </Button>
      </form>
    </LoginFrame>
  );
}

function CodeStep({ resolver, onBack }: { resolver: MultiFactorResolver; onBack: () => void }) {
  const [code, setCode] = useState("");
  const confirm = useMutation({
    mutationFn: () => confirmCode(resolver, code),
    onError: () => setCode(""),
  });
  return (
    <LoginFrame title={text.title} intro={text.codeIntro}>
      <form
        className="flex flex-col gap-5"
        onSubmit={(event) => {
          event.preventDefault();
          confirm.mutate();
        }}
      >
        <CodeField value={code} onChange={setCode} />
        {confirm.isError && <LoginError error={confirm.error} />}
        <Button type="submit" isBusy={confirm.isPending} disabled={code.length !== 6}>
          {text.confirm}
        </Button>
        <Button kind="quiet" onClick={onBack}>
          {text.back}
        </Button>
      </form>
    </LoginFrame>
  );
}
