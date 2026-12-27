"use client";

import type { ConfirmationResult } from "firebase/auth";
import { useState, type FormEvent } from "react";
import { Button } from "@/components/button";
import { Card, Note, TextField } from "@/components/ui";
import { AppError, toAppError } from "@/lib/backend";
import { sendCode } from "@/lib/firebase";
import { parseMobile } from "@/lib/format";
import { useText } from "@/text/text";

export function SignIn() {
  const { text, explain } = useText();
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [sent, setSent] = useState<{ to: string; confirmation: ConfirmationResult } | null>(null);
  const [isBusy, setIsBusy] = useState(false);
  const [error, setError] = useState("");
  const [phoneError, setPhoneError] = useState("");

  const describe = (failure: unknown): string => {
    const name = (failure as { code?: string } | null)?.code ?? "";
    if (/invalid-verification-code|code-expired/.test(name)) return text.codeWrong;
    if (/too-many|quota/.test(name)) return explain(new AppError("too-many-requests"));
    if (/network-request-failed/.test(name)) return explain(new AppError("offline"));
    return explain(toAppError(failure));
  };

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setError("");
    const mobile = parseMobile(phone);
    setPhoneError(mobile ? "" : text.phoneError);
    if (!mobile) return;
    setIsBusy(true);
    try {
      // After the right code the page notices the login by itself.
      if (sent) await sent.confirmation.confirm(code.trim());
      else setSent({ to: mobile, confirmation: await sendCode(mobile, "human-check") });
    } catch (failure) {
      setError(describe(failure));
    }
    setIsBusy(false);
  };

  return (
    <Card>
      <form id="sign-in" className="flex flex-col gap-4" onSubmit={(event) => void submit(event)}>
        <div>
          <h2 className="text-2xl text-navy">{text.signInTitle}</h2>
          <p className="mt-1 text-ink-muted">{sent ? text.codeSent(sent.to) : text.signInText}</p>
        </div>
        {sent ? (
          <TextField
            key="code"
            label={text.code}
            inputMode="numeric"
            autoComplete="one-time-code"
            maxLength={6}
            autoFocus
            value={code}
            onChange={(event) => setCode(event.target.value)}
          />
        ) : (
          <TextField
            key="phone"
            label={text.phone}
            hint={text.phoneHint}
            error={phoneError}
            type="tel"
            autoComplete="tel"
            value={phone}
            onChange={(event) => setPhone(event.target.value)}
          />
        )}
        {error && <Note kind="error">{error}</Note>}
        <Button type="submit" isBusy={isBusy} disabled={sent !== null && code.trim().length !== 6}>
          {sent ? text.signIn : text.sendCode}
        </Button>
        {sent && (
          <Button
            kind="quiet"
            onClick={() => {
              setSent(null);
              setCode("");
              setError("");
            }}
          >
            {text.otherNumber}
          </Button>
        )}
        <div id="human-check" />
      </form>
    </Card>
  );
}
