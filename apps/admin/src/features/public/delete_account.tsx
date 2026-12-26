"use client";

import type { ConfirmationResult } from "firebase/auth";
import { useState, type FormEvent } from "react";
import { Button } from "@/components/button";
import { TextField } from "@/components/field";
import { Message } from "@/components/message";
import { parseMobile } from "@/features/workers/worker";
import { missingSettings } from "@/lib/firebase";
import { requestDeletion, sendCode } from "@/lib/public_firebase";
import { publicText } from "./text";

const text = publicText;

export function explain(error: unknown): string {
  const code = (error as { code?: string } | null)?.code ?? "";
  if (/invalid-verification-code|code-expired/.test(code)) return text.errors.code;
  // The backend knows no profile, or it is on hold or already deleted.
  if (code === "profile-required") return text.errors.noAccount;
  return /too-many/.test(code) ? text.errors.tooMany : text.errors.other;
}

/** Google Play asks for a way to delete an account without the app. */
export function DeleteAccountForm() {
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [sent, setSent] = useState<ConfirmationResult | null>(null);
  const [state, setState] = useState<"ready" | "busy" | "done">("ready");
  const [error, setError] = useState("");

  if (missingSettings.length > 0) return null;
  if (state === "done") {
    return (
      <Message kind="info">
        <p lang="hi">{text.done.hi}</p>
        <p>{text.done.en}</p>
      </Message>
    );
  }

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    const mobile = parseMobile(phone);
    if (!mobile) {
      setError(text.phoneError);
      return;
    }
    setError("");
    setState("busy");
    try {
      if (sent) {
        await requestDeletion(sent, code.trim());
        setState("done");
        return;
      }
      setSent(await sendCode(mobile, "check"));
    } catch (failure) {
      setError(explain(failure));
    }
    setState("ready");
  };

  return (
    <form className="flex flex-col gap-4" onSubmit={(event) => void submit(event)}>
      <TextField
        label={text.phone}
        hint={text.phoneHint}
        type="tel"
        autoComplete="tel"
        disabled={sent !== null}
        value={phone}
        onChange={(event) => setPhone(event.target.value)}
      />
      {sent && (
        <TextField
          label={text.code}
          inputMode="numeric"
          autoComplete="one-time-code"
          maxLength={6}
          value={code}
          onChange={(event) => setCode(event.target.value)}
        />
      )}
      {error && <Message kind="error">{error}</Message>}
      <Button
        type="submit"
        kind={sent ? "danger" : "primary"}
        isBusy={state === "busy"}
        disabled={sent !== null && code.trim().length !== 6}
        className="whitespace-normal!"
      >
        {sent ? text.confirm : text.sendCode}
      </Button>
      <div id="check" />
    </form>
  );
}
