"use client";

import { useState, type ReactNode } from "react";
import type { BadgeKind } from "@/components/badge";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { CheckField, SelectField, TextArea } from "@/components/field";
import { useStaff } from "@/features/staff_auth/session";
import { en } from "@/text/en";
import { useWorkerActions } from "./api";
import { ACCOUNT_REASONS, REVIEW_REASONS, type Decision, type Worker } from "./worker";

const text = en.workers;
type Check = keyof typeof text.checklist;
const CHECKS = Object.keys(text.checklist) as Check[];

interface Words {
  label: string;
  intro: string;
  saved: string;
  isDanger?: boolean;
}

export const DECISIONS: Record<Decision, Words> = {
  approve: { label: text.approve, intro: text.approveIntro, saved: text.approved },
  request_changes: { label: text.requestChanges, intro: text.requestIntro, saved: text.requested },
  reject: { label: text.reject, intro: text.rejectIntro, saved: text.rejected, isDanger: true },
  approve_changes: { label: text.publish, intro: text.publishIntro, saved: text.published },
  refuse_changes: { label: text.refuse, intro: text.refuseIntro, saved: text.refused, isDanger: true },
  suspend: { label: text.suspend, intro: text.suspendIntro, saved: text.suspended, isDanger: true },
  reinstate: { label: text.reinstate, intro: text.reinstateIntro, saved: text.reinstated },
  refuse_appeal: { label: text.refuseAppeal, intro: text.refuseAppealIntro, saved: text.appealRefused, isDanger: true },
  ban: { label: text.ban, intro: text.banIntro, saved: text.banned, isDanger: true },
};

export const VERIFICATION_BADGE: Record<Worker["verification"], BadgeKind> = {
  draft: "neutral",
  submitted: "info",
  changes_requested: "warning",
  approved: "success",
  rejected: "error",
};

/** One window for every decision; only the questions differ. */
export function DecisionDialog({
  decision,
  worker,
  onClose,
}: {
  decision: Decision;
  worker: Worker;
  onClose: () => void;
}) {
  const staff = useStaff();
  const { review, setAccount } = useWorkerActions();
  const [checks, setChecks] = useState<Check[]>([]);
  const [idType, setIdType] = useState("");
  const [method, setMethod] = useState("in_person");
  const [reasonCode, setReasonCode] = useState("");
  const [days, setDays] = useState("3");
  const [message, setMessage] = useState("");
  const [note, setNote] = useState("");
  const words = DECISIONS[decision];

  const isAccount = ["suspend", "ban", "reinstate", "refuse_appeal"].includes(decision);
  const asksReason = !["approve", "approve_changes", "reinstate", "refuse_appeal"].includes(decision);
  const asksMessage = asksReason || decision === "reinstate" || decision === "refuse_appeal";
  const reasons = isAccount ? ACCOUNT_REASONS : REVIEW_REASONS;
  const reasonNames = isAccount ? text.accountReasons : text.reviewReasons;

  const canSave =
    (decision !== "approve" || (checks.length === CHECKS.length && idType !== "")) &&
    (!asksReason || (reasonCode !== "" && (reasonCode !== "other" || message.trim().length >= 3))) &&
    (!isAccount || note.trim().length >= 3);

  const save = () => {
    const base = { action: decision, uid: worker.uid, note: note.trim() };
    const refusal = { ...base, reasonCode, message: message.trim() };
    switch (decision) {
      case "approve":
        return review({ ...base, checklist: Object.fromEntries(checks.map((check) => [check, true])), idType, method });
      case "approve_changes":
        return review({ ...base, seenAt: worker.seenAt });
      case "refuse_changes":
        return review({ ...refusal, seenAt: worker.seenAt });
      case "request_changes":
      case "reject":
        return review(refusal);
      case "suspend":
        return setAccount({ ...refusal, days: days === "" ? null : Number(days) });
      case "ban":
        return setAccount(refusal);
      case "reinstate":
      case "refuse_appeal":
        return setAccount({ ...base, message: message.trim() });
    }
  };

  let questions: ReactNode = null;
  if (decision === "approve") {
    questions = (
      <>
        <fieldset className="flex flex-col gap-3">
          <legend className="sr-only">{text.approve}</legend>
          {CHECKS.map((check) => (
            <CheckField
              key={check}
              label={text.checklist[check]}
              checked={checks.includes(check)}
              onChange={(event) =>
                setChecks(event.target.checked ? [...checks, check] : checks.filter((item) => item !== check))
              }
            />
          ))}
        </fieldset>
        <div className="grid gap-5 sm:grid-cols-2">
          <SelectField label={text.idType} hint={text.idHint} value={idType} onChange={(event) => setIdType(event.target.value)}>
            <Options items={text.idTypes} isOpen />
          </SelectField>
          <SelectField label={text.method} value={method} onChange={(event) => setMethod(event.target.value)}>
            <Options items={text.methods} />
          </SelectField>
        </div>
      </>
    );
  }

  return (
    <Dialog title={`${words.label}: ${worker.displayName}`} onClose={onClose}>
      <ChangeForm
        hasReason={false}
        canSave={canSave}
        isDanger={words.isDanger}
        saveLabel={words.label}
        savedNotice={words.saved}
        onSave={save}
        onClose={onClose}
      >
        <p>{words.intro}</p>
        {questions}
        {asksReason && (
          <SelectField
            label={text.reason}
            hint={text.reasonHint}
            value={reasonCode}
            onChange={(event) => setReasonCode(event.target.value)}
          >
            <Options items={Object.fromEntries(reasons.map((code) => [code, reasonNames[code] ?? code]))} isOpen />
          </SelectField>
        )}
        {decision === "suspend" && (
          <SelectField label={text.length} value={days} onChange={(event) => setDays(event.target.value)}>
            {(staff.role === "moderator" ? [1, 3, 7] : [1, 3, 7, 14, 30, 90]).map((count) => (
              <option key={count} value={count}>
                {text.lengths(count)}
              </option>
            ))}
            {staff.role !== "moderator" && <option value="">{text.openLength}</option>}
          </SelectField>
        )}
        {asksMessage && (
          <TextArea
            label={text.message}
            hint={text.messageHint}
            maxLength={500}
            value={message}
            onChange={(event) => setMessage(event.target.value)}
          />
        )}
        <TextArea
          label={isAccount ? text.evidence : text.note}
          hint={isAccount ? text.evidenceHint : text.noteHint}
          maxLength={500}
          value={note}
          onChange={(event) => setNote(event.target.value)}
        />
      </ChangeForm>
    </Dialog>
  );
}

const Options = ({ items, isOpen = false }: { items: Record<string, string>; isOpen?: boolean }) => (
  <>
    {/* Nothing is chosen in advance, so nobody saves a reason by accident. */}
    {isOpen && <option value="">–</option>}
    {Object.entries(items).map(([value, label]) => (
      <option key={value} value={value}>
        {label}
      </option>
    ))}
  </>
);
