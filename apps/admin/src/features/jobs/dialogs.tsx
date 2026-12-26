"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { SelectField, TextArea } from "@/components/field";
import { Message } from "@/components/message";
import { PhoneLink } from "@/components/phone_link";
import { errorMessage } from "@/lib/error_message";
import { en } from "@/text/en";
import { useJobCall, usePhones } from "./api";
import { OUTCOMES, type Job } from "./job";

const text = en.jobs;

/** Both numbers, for a call. */
export function Phones({ job }: { job: Job }) {
  const { data, error } = usePhones(job.customerId, job.workerId);
  if (error) return <Message kind="error">{errorMessage(error)}</Message>;
  return (
    <dl className="grid grid-cols-[auto_1fr] gap-x-5 gap-y-2">
      <dt className="text-ink-muted">{text.worker}</dt>
      <dd>
        {job.workerName || en.formerUser} {data && <PhoneLink phone={data.worker} />}
      </dd>
      <dt className="text-ink-muted">{text.customer}</dt>
      <dd>
        {job.customerName || en.formerUser} {data && <PhoneLink phone={data.customer} />}
      </dd>
    </dl>
  );
}

/** Call first, then write down what came out of it. */
export function CallDialog({ job, onClose }: { job: Job; onClose: () => void }) {
  const call = useJobCall();
  const [note, setNote] = useState("");
  return (
    <Dialog title={text.call} onClose={onClose}>
      <ChangeForm
        hasReason={false}
        canSave={note.trim().length >= 3}
        saveLabel={text.callSave}
        savedNotice={text.callSaved}
        onSave={() => call("noteFollowUp", { enquiryId: job.id, note: note.trim() })}
        onClose={onClose}
      >
        <p>{text.callIntro}</p>
        <Phones job={job} />
        <TextArea
          label={text.callNote}
          hint={text.noteHint}
          maxLength={500}
          value={note}
          onChange={(event) => setNote(event.target.value)}
        />
      </ChangeForm>
    </Dialog>
  );
}

export function DecideDialog({ job, onClose }: { job: Job; onClose: () => void }) {
  const call = useJobCall();
  const [outcome, setOutcome] = useState("");
  const [note, setNote] = useState("");
  return (
    <Dialog title={text.decide} onClose={onClose}>
      <ChangeForm
        hasReason={false}
        canSave={outcome !== "" && note.trim().length >= 3}
        saveLabel={text.decide}
        savedNotice={text.decided}
        onSave={() => call("resolveBookingDispute", { bookingId: job.id, outcome, note: note.trim() })}
        onClose={onClose}
      >
        <p>{text.decideIntro}</p>
        <Phones job={job} />
        <SelectField label={text.outcome} value={outcome} onChange={(event) => setOutcome(event.target.value)}>
          <option value="">–</option>
          {OUTCOMES.map((code) => (
            <option key={code} value={code}>
              {text.outcomes[code] ?? code}
            </option>
          ))}
        </SelectField>
        <TextArea
          label={text.decideNote}
          hint={text.noteHint}
          maxLength={500}
          value={note}
          onChange={(event) => setNote(event.target.value)}
        />
      </ChangeForm>
    </Dialog>
  );
}
