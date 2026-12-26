"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge, type BadgeKind } from "@/components/badge";
import { Button } from "@/components/button";
import { ChangeForm } from "@/components/change_form";
import { DataTable, type Column } from "@/components/data_table";
import { Dialog } from "@/components/dialog";
import { Page } from "@/components/page";
import { PhoneLink } from "@/components/phone_link";
import { Tabs } from "@/components/tabs";
import { useStaff } from "@/features/staff_auth/session";
import { formatDateTime } from "@/lib/format";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";
import { isOverdue, useDeletionRequests, useSupportCall, useTickets, type DeletionRequest, type Ticket } from "./api";
import { TicketDetail } from "./ticket_detail";

const text = en.support;
export const TICKET_STATUS: Record<Ticket["status"], BadgeKind> = {
  open: "warning",
  waiting_user: "info",
  resolved: "neutral",
};

export function SupportScreen() {
  const params = useSearchParams();
  const id = params.get("id");
  const tab = (Object.keys(text.tabs) as (keyof typeof text.tabs)[]).find((item) => item === params.get("tab")) ?? "open";
  return (
    <Page title={text.title} intro={text.intro} permission="reports.resolve">
      {id ? (
        <TicketDetail key={id} id={id} />
      ) : (
        <>
          <Tabs label={text.title} names={text.tabs} current={tab} href={(item) => `/support?tab=${item}`} />
          {tab === "deletions" ? <Deletions /> : <Tickets key={tab} isClosed={tab === "closed"} />}
        </>
      )}
    </Page>
  );
}

function Tickets({ isClosed }: { isClosed: boolean }) {
  const list = useTickets(isClosed);
  const columns: Column<Ticket>[] = [
    {
      header: text.question,
      className: "min-w-60",
      cell: (ticket) => (
        <>
          <Link href={`/support?id=${encodeURIComponent(ticket.id)}`} className="font-semibold text-primary underline">
            {ticket.number} · {text.categories[ticket.category] ?? ticket.category}
          </Link>
          <span className="block text-ink-muted">{ticket.firstText}</span>
        </>
      ),
    },
    { header: text.person, cell: ({ userName }) => userName },
    {
      header: text.state,
      cell: (ticket) => (
        <>
          <Badge kind={TICKET_STATUS[ticket.status]}>{text.status[ticket.status]}</Badge>{" "}
          {isOverdue(ticket) && <Badge kind="error">{text.overdue}</Badge>}
        </>
      ),
    },
    { header: text.assignedTo, cell: ({ assignedTo }) => assignedTo ?? "–" },
    { header: text.date, cell: ({ createdAt }) => <span className="whitespace-nowrap">{formatDateTime(createdAt)}</span> },
  ];
  return (
    <DataTable
      caption={text.title}
      columns={columns}
      // The team's turn first, and there the oldest.
      rows={
        isClosed
          ? list.data
          : list.data?.toSorted(
              (a, b) =>
                Number(b.status === "open") - Number(a.status === "open") ||
                (a.dueAt?.getTime() ?? 0) - (b.dueAt?.getTime() ?? 0),
            )
      }
      rowKey={({ id }) => id}
      empty={isClosed ? text.emptyClosed : text.empty}
      error={list.error}
      onRetry={() => void list.refetch()}
    />
  );
}

export function Deletions() {
  const me = useStaff();
  const call = useSupportCall();
  const list = useDeletionRequests();
  const [open, setOpen] = useState<DeletionRequest | null>(null);
  const columns: Column<DeletionRequest>[] = [
    { header: text.person, cell: ({ userName }) => userName },
    { header: text.phone, cell: ({ phone }) => <PhoneLink phone={phone} /> },
    {
      header: text.requested,
      cell: ({ requestedAt, via }) => (
        <>
          {formatDateTime(requestedAt)}
          <span className="block text-sm text-ink-muted">{text.via[via]}</span>
        </>
      ),
    },
    {
      header: text.deleteOn,
      cell: ({ scheduledFor, blockedReason, status }) => (
        <>
          {formatDateTime(scheduledFor)}
          {status === "processing" && <Badge kind="error">{text.interrupted}</Badge>}
          {blockedReason && <Badge kind="warning">{text.blocked[blockedReason] ?? blockedReason}</Badge>}
        </>
      ),
    },
    ...(can(me.role, "accounts.delete")
      ? [
          {
            header: text.decide,
            cell: (request: DeletionRequest) => (
              <Button kind="quiet" className="px-3! text-error!" onClick={() => setOpen(request)}>
                {text.deleteNow}
              </Button>
            ),
          },
        ]
      : []),
  ];
  return (
    <>
      <p className="max-w-2xl text-ink-muted">{text.deletionsIntro}</p>
      <DataTable
        caption={text.tabs.deletions}
        columns={columns}
        rows={list.data}
        rowKey={({ uid }) => uid}
        empty={text.emptyDeletions}
        error={list.error}
        onRetry={() => void list.refetch()}
      />
      {open && (
        <Dialog title={text.deleteNow} onClose={() => setOpen(null)}>
          <ChangeForm
            isDanger
            saveLabel={text.deleteNow}
            savedNotice={text.deleted}
            onSave={(note) => call("finishAccountDeletion", { uid: open.uid, note })}
            onClose={() => setOpen(null)}
          >
            <p>{text.deleteIntro(open.userName)}</p>
          </ChangeForm>
        </Dialog>
      )}
    </>
  );
}
