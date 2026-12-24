"use client";

import { useMutation } from "@tanstack/react-query";
import { useState, type ReactNode } from "react";
import { errorMessage } from "@/lib/error_message";
import { en } from "@/text/en";
import { Button } from "./button";
import { TextField } from "./field";
import { Message } from "./message";
import { useNotice } from "./notice";

interface ChangeFormProps {
  /**
   * Changes the data. An error stays in the form and nothing is lost. It may
   * return a notice that replaces `savedNotice`.
   */
  onSave: (reason: string) => Promise<string | void>;
  onClose: () => void;
  saveLabel?: string;
  savedNotice: string;
  isDanger?: boolean;
  canSave?: boolean;
  /** Off when the fields of the form already say why. */
  hasReason?: boolean;
  children?: ReactNode;
}

/** Every change needs a reason, which goes to the audit log. */
export function ChangeForm({
  onSave,
  onClose,
  saveLabel = en.save,
  savedNotice,
  isDanger = false,
  canSave = true,
  hasReason = true,
  children,
}: ChangeFormProps) {
  const [reason, setReason] = useState("");
  const notify = useNotice();
  const save = useMutation({
    mutationFn: () => onSave(reason.trim()),
    onSuccess: (notice) => {
      notify(notice || savedNotice);
      onClose();
    },
  });

  return (
    <form
      className="flex flex-col gap-5"
      onSubmit={(event) => {
        event.preventDefault();
        save.mutate();
      }}
    >
      {children}
      {hasReason && (
        <TextField
          label={en.reasonLabel}
          hint={en.reasonHint}
          required
          minLength={3}
          maxLength={200}
          value={reason}
          onChange={(event) => setReason(event.target.value)}
        />
      )}
      {save.isError && <Message kind="error">{errorMessage(save.error)}</Message>}
      <div className="flex justify-end gap-3">
        <Button kind="secondary" onClick={onClose}>
          {en.cancel}
        </Button>
        <Button
          type="submit"
          kind={isDanger ? "danger" : "primary"}
          isBusy={save.isPending}
          disabled={!canSave || (hasReason && reason.trim().length < 3)}
        >
          {save.isPending ? en.saving : saveLabel}
        </Button>
      </div>
    </form>
  );
}
