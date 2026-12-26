"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { SelectField, TextArea } from "@/components/field";
import { en } from "@/text/en";
import { useResolveReport } from "./api";
import { OUTCOMES } from "./report";

const text = en.reports;

export function CloseDialog({ reportId, onClose }: { reportId: string; onClose: () => void }) {
  const resolve = useResolveReport();
  const [outcome, setOutcome] = useState("");
  const [note, setNote] = useState("");
  return (
    <Dialog title={text.close} onClose={onClose}>
      <ChangeForm
        hasReason={false}
        canSave={outcome !== "" && note.trim().length >= 3}
        saveLabel={text.close}
        savedNotice={text.closed}
        onSave={() => resolve({ action: "close", reportId, outcome, note: note.trim() })}
        onClose={onClose}
      >
        <p>{text.closeIntro}</p>
        <SelectField label={text.outcome} value={outcome} onChange={(event) => setOutcome(event.target.value)}>
          <option value="">–</option>
          {OUTCOMES.map((code) => (
            <option key={code} value={code}>
              {text.outcomes[code] ?? code}
            </option>
          ))}
        </SelectField>
        <TextArea
          label={text.note}
          hint={text.noteHint}
          maxLength={500}
          value={note}
          onChange={(event) => setNote(event.target.value)}
        />
      </ChangeForm>
    </Dialog>
  );
}
