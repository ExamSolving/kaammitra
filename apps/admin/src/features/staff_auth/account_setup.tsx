"use client";

import { useMutation, useQuery } from "@tanstack/react-query";
import type { User } from "firebase/auth";
import { toDataURL } from "qrcode";
import { useState } from "react";
import { Button } from "@/components/button";
import { Message } from "@/components/message";
import { en } from "@/text/en";
import { finishSecondFactorSetup, isEmailVerified, sendVerification, startSecondFactorSetup } from "./api";
import { CodeField } from "./code_field";
import { LoginError } from "./login_error";
import { useSession } from "./session";

const text = en.login;

/** Normally skipped: the link that sets the password also confirms the email. */
export function VerifyEmail({ user }: { user: User }) {
  const { refresh } = useSession();
  const send = useMutation({ mutationFn: () => sendVerification(user) });
  const check = useMutation({
    mutationFn: () => isEmailVerified(user),
    onSuccess: (isVerified) => isVerified && refresh(),
  });
  return (
    <>
      <p>{text.verifyIntro(user.email ?? "")}</p>
      {send.isError && <LoginError error={send.error} />}
      {send.isSuccess && <Message kind="info">{text.verifySent}</Message>}
      {check.data === false && <Message kind="warning">{text.verifyMissing}</Message>}
      <Button kind={send.isSuccess ? "secondary" : "primary"} isBusy={send.isPending} onClick={() => send.mutate()}>
        {text.verifySend}
      </Button>
      <Button kind={send.isSuccess ? "primary" : "secondary"} isBusy={check.isPending} onClick={() => check.mutate()}>
        {text.verifyDone}
      </Button>
    </>
  );
}

export function SecondFactorSetupForm({ user }: { user: User }) {
  const { refresh } = useSession();
  const [code, setCode] = useState("");
  const setup = useQuery({
    queryKey: ["second_factor_setup", user.uid],
    queryFn: async () => {
      const { secret, link } = await startSecondFactorSetup(user);
      return { secret, picture: await toDataURL(link, { width: 200, margin: 1 }) };
    },
    // A new secret would make the scanned picture useless.
    staleTime: Infinity,
    gcTime: 0,
    retry: false,
  });
  const finish = useMutation({
    mutationFn: async () => {
      if (setup.data) await finishSecondFactorSetup(user, setup.data.secret, code);
    },
    onSuccess: refresh,
    onError: () => setCode(""),
  });

  if (setup.isError) {
    return <LoginError error={setup.error} />;
  }
  return (
    <form
      className="flex flex-col gap-5"
      onSubmit={(event) => {
        event.preventDefault();
        finish.mutate();
      }}
    >
      <ol className="list-decimal space-y-1 pl-5">
        {text.setupSteps.map((step) => (
          <li key={step}>{step}</li>
        ))}
      </ol>
      <div className="mx-auto size-50 rounded-lg bg-canvas">
        {setup.data && (
          <img src={setup.data.picture} alt={text.setupQr} width={200} height={200} />
        )}
      </div>
      {setup.data && (
        <p className="text-sm text-ink-muted">
          {text.setupKey} <code className="break-all text-ink">{setup.data.secret.secretKey}</code>
        </p>
      )}
      <CodeField value={code} onChange={setCode} />
      {finish.isError && <LoginError error={finish.error} />}
      <Button type="submit" isBusy={finish.isPending} disabled={!setup.data || code.length !== 6}>
        {text.confirm}
      </Button>
    </form>
  );
}
