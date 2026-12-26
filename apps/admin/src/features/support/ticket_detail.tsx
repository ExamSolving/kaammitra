"use client";

import Link from "next/link";
import { useState } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { TextArea } from "@/components/field";
import { Message } from "@/components/message";
import { useNotice } from "@/components/notice";
import { PhoneLink } from "@/components/phone_link";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useSupportCall, useTicket, type TicketMessage } from "./api";
import { TICKET_STATUS } from "./support_screen";

const text = en.support;
type Action = "reply" | "note" | "close";

export function TicketDetail({ id }: { id: string }) {
  const { data, error } = useTicket(id);
  if (error) return <Message kind="error">{errorMessage(error)}</Message>;
  if (data === undefined) return <p aria-busy>{en.loading}</p>;
  if (!data) return <Message kind="warning">{en.errors["not-found"]}</Message>;
  const { ticket, messages } = data;
  return (
    <div className="flex max-w-3xl flex-col gap-5">
      <div className="flex flex-wrap items-center gap-3">
        <h2 className="text-2xl text-navy">
          {ticket.number} · {text.categories[ticket.category] ?? ticket.category}
        </h2>
        <Badge kind={TICKET_STATUS[ticket.status]}>{text.status[ticket.status]}</Badge>
      </div>
      <p>
        {ticket.userName} · <PhoneLink phone={ticket.phone} />
      </p>
      <ol className="flex flex-col gap-3">
        {messages.map((message) => (
          <Bubble key={message.id} message={message} name={ticket.userName} />
        ))}
      </ol>
      {ticket.isClosed ? <p className="text-ink-muted">{text.isClosed}</p> : <Answer ticketId={id} />}
      <Link href="/support" className="font-semibold text-primary">
        ← {text.back}
      </Link>
    </div>
  );
}

const Bubble = ({ message, name }: { message: TicketMessage; name: string }) => (
  <li
    className={`w-fit max-w-[85%] rounded-xl border px-4 py-3 ${
      message.isInternal
        ? "self-end border-amber bg-warning-soft"
        : message.isStaff
          ? "self-end border-primary bg-primary-soft"
          : "border-border bg-surface"
    }`}
  >
    <p className="text-sm text-ink-muted">
      {message.isInternal ? text.internal : message.isStaff ? text.team : name} · {formatDateTime(message.at)}
    </p>
    <p className="whitespace-pre-wrap">{message.text}</p>
  </li>
);

export function Answer({ ticketId }: { ticketId: string }) {
  const call = useSupportCall();
  const notify = useNotice();
  const [words, setWords] = useState("");
  const [busy, setBusy] = useState<Action | null>(null);
  const [error, setError] = useState<unknown>(null);

  const send = async (action: Action) => {
    setBusy(action);
    setError(null);
    try {
      await call("answerSupportTicket", { action, ticketId, text: words.trim() });
      setWords("");
      notify(text.saved[action]);
    } catch (failure) {
      setError(failure);
    }
    setBusy(null);
  };

  return (
    <div className="flex flex-col gap-3">
      <TextArea
        label={text.answer}
        hint={text.answerHint}
        maxLength={1000}
        rows={4}
        value={words}
        onChange={(event) => setWords(event.target.value)}
      />
      {error !== null && <Message kind="error">{errorMessage(error)}</Message>}
      <div className="flex flex-wrap gap-3">
        {(["reply", "close", "note"] as const).map((action) => (
          <Button
            key={action}
            kind={action === "reply" ? "primary" : "secondary"}
            isBusy={busy === action}
            disabled={busy !== null || words.trim().length < 2}
            onClick={() => void send(action)}
          >
            {text.actions[action]}
          </Button>
        ))}
      </div>
    </div>
  );
}
