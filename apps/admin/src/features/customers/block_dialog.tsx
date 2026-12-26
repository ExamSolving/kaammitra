"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { SelectField, TextArea } from "@/components/field";
import { useStaff } from "@/features/staff_auth/session";
import { en } from "@/text/en";
import { BLOCK_REASONS, blockLengths, useCustomerStatus } from "./api";

const text = en.customers;

export function BlockDialog({ uid, onClose }: { uid: string; onClose: () => void }) {
  const { role } = useStaff();
  const save = useCustomerStatus();
  const [reasonCode, setReasonCode] = useState("");
  const [days, setDays] = useState("7");
  const [note, setNote] = useState("");
  return (
    <Dialog title={text.block} onClose={onClose}>
      <ChangeForm
        isDanger
        hasReason={false}
        canSave={reasonCode !== "" && note.trim().length >= 3}
        saveLabel={text.block}
        savedNotice={text.blocked}
        onSave={() =>
          save({ action: "block", uid, reasonCode, days: days === "" ? null : Number(days), note: note.trim() })
        }
        onClose={onClose}
      >
        <p>{text.blockIntro}</p>
        <SelectField
          label={text.reason}
          hint={text.reasonHint}
          value={reasonCode}
          onChange={(event) => setReasonCode(event.target.value)}
        >
          <option value="">–</option>
          {BLOCK_REASONS.map((code) => (
            <option key={code} value={code}>
              {text.reasons[code] ?? code}
            </option>
          ))}
        </SelectField>
        <SelectField label={text.length} value={days} onChange={(event) => setDays(event.target.value)}>
          {blockLengths(role).map((item) => (
            <option key={item ?? "open"} value={item ?? ""}>
              {item === null ? en.workers.openLength : en.workers.lengths(item)}
            </option>
          ))}
        </SelectField>
        <TextArea
          label={text.evidence}
          hint={text.evidenceHint}
          maxLength={500}
          value={note}
          onChange={(event) => setNote(event.target.value)}
        />
      </ChangeForm>
    </Dialog>
  );
}

export function UnblockDialog({ uid, onClose }: { uid: string; onClose: () => void }) {
  const save = useCustomerStatus();
  return (
    <Dialog title={text.unblock} onClose={onClose}>
      <ChangeForm
        saveLabel={text.unblock}
        savedNotice={text.unblocked}
        onSave={(note) => save({ action: "unblock", uid, note })}
        onClose={onClose}
      >
        <p>{text.unblockIntro}</p>
      </ChangeForm>
    </Dialog>
  );
}
