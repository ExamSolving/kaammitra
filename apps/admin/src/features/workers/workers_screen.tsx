"use client";

import Link from "next/link";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { SelectField, TextField } from "@/components/field";
import { Page } from "@/components/page";
import { useStaff } from "@/features/staff_auth/session";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useDrafts, useFoundWorkers, useQueue, useWorkers, type Draft, type WorkerFilter } from "./api";
import { VERIFICATION_BADGE } from "./decision_dialog";
import { DeleteDraftDialog, DraftDialog } from "./draft_dialog";
import { useNames } from "./names";
import { WorkerDetail } from "./worker_detail";
import { formatPhone, isLate, looksAfter, type QueueEntry, type QueueKind, type WorkerRow } from "./worker";

const text = en.workers;
type Tab = keyof typeof text.tabs;
const TABS = Object.keys(text.tabs) as Tab[];
const KIND_BADGE = { new: "info", changes: "neutral", appeal: "warning" } as const satisfies Record<QueueKind, string>;

const NameLink = ({ uid, name }: { uid: string; name: string }) => (
  <Link href={`/workers?id=${encodeURIComponent(uid)}`} className="font-semibold text-primary underline">
    {name}
  </Link>
);

/** The tab or the open worker is part of the address, for "Back" and links. */
export function WorkersScreen() {
  const params = useSearchParams();
  const router = useRouter();
  const path = usePathname();
  const [isPreparing, setIsPreparing] = useState(false);
  const uid = params.get("id");
  const tab = TABS.find((item) => item === params.get("tab")) ?? "queue";

  return (
    <Page
      title={text.title}
      intro={text.intro}
      permission="workers.review"
      actions={<Button onClick={() => setIsPreparing(true)}>{text.prepare}</Button>}
    >
      <div role="group" aria-label={text.title} className="flex flex-wrap gap-2">
        {TABS.map((item) => (
          <Button
            key={item}
            kind={!uid && item === tab ? "primary" : "secondary"}
            aria-pressed={!uid && item === tab}
            onClick={() => router.push(`${path}?tab=${item}`)}
          >
            {text.tabs[item]}
          </Button>
        ))}
      </div>
      {uid ? (
        // A new key forgets an open window when the worker changes.
        <WorkerDetail key={uid} uid={uid} />
      ) : tab === "queue" ? (
        <Queue />
      ) : tab === "all" ? (
        <AllWorkers />
      ) : (
        <Drafts />
      )}
      {isPreparing && <DraftDialog draft={null} onClose={() => setIsPreparing(false)} />}
    </Page>
  );
}

function Queue() {
  const me = useStaff();
  const names = useNames();
  const queue = useQueue();
  const columns: Column<QueueEntry>[] = [
    { header: text.name, cell: ({ uid, displayName }) => <NameLink uid={uid} name={displayName} /> },
    { header: text.what, cell: ({ kind }) => <Badge kind={KIND_BADGE[kind]}>{text.kinds[kind]}</Badge> },
    { header: text.services, cell: ({ serviceIds }) => names.serviceNames(serviceIds) },
    { header: text.place, cell: ({ homeAreaId }) => names.placeName(homeAreaId) },
    {
      header: text.since,
      cell: ({ since }) => (
        <>
          <span className="whitespace-nowrap">{formatDateTime(since)}</span>
          {isLate(since) && <span className="block text-sm text-warning-text">{text.late}</span>}
        </>
      ),
    },
  ];
  return (
    <DataTable
      caption={text.tabs.queue}
      columns={columns}
      rows={queue.data?.filter(({ zoneId }) => looksAfter(me, zoneId))}
      rowKey={({ uid }) => uid}
      empty={text.empty}
      error={queue.error}
      onRetry={() => void queue.refetch()}
    />
  );
}

function AllWorkers() {
  const names = useNames();
  const [filter, setFilter] = useState<WorkerFilter>("all");
  const [typed, setTyped] = useState("");
  const [search, setSearch] = useState("");
  const isSearching = search.length >= 2;
  const list = useWorkers(filter, !isSearching);
  const found = useFoundWorkers(search);
  const shown = isSearching ? found : list;

  const columns: Column<WorkerRow>[] = [
    { header: text.name, cell: ({ uid, displayName }) => <NameLink uid={uid} name={displayName} /> },
    { header: text.services, cell: ({ serviceIds }) => names.serviceNames(serviceIds) },
    { header: text.place, cell: ({ homeAreaId }) => names.placeName(homeAreaId) },
    {
      header: en.catalogue.status,
      cell: ({ verification, account }) => (
        <div className="flex flex-wrap gap-1">
          <Badge kind={VERIFICATION_BADGE[verification]}>{text.verification[verification]}</Badge>
          {account !== "active" && (
            <Badge kind={account === "paused" ? "neutral" : "error"}>{text.account[account]}</Badge>
          )}
        </div>
      ),
    },
    { header: text.joined, cell: ({ createdAt }) => <span className="whitespace-nowrap">{formatDateTime(createdAt)}</span> },
  ];
  return (
    <>
      <form
        className="grid items-start gap-4 sm:grid-cols-[2fr_auto_1fr]"
        onSubmit={(event) => {
          event.preventDefault();
          setSearch(typed.trim());
        }}
      >
        <TextField
          label={text.search}
          hint={text.searchHint}
          type="search"
          value={typed}
          onChange={(event) => {
            setTyped(event.target.value);
            // An empty box brings the whole list back.
            if (event.target.value === "") setSearch("");
          }}
        />
        <Button type="submit" className="sm:mt-7 sm:min-h-11">
          {text.find}
        </Button>
        <SelectField
          label={text.show}
          value={filter}
          disabled={isSearching}
          onChange={(event) => setFilter(event.target.value as WorkerFilter)}
        >
          {Object.entries(text.filters).map(([value, label]) => (
            <option key={value} value={value}>
              {label}
            </option>
          ))}
        </SelectField>
      </form>
      <DataTable
        caption={text.tabs.all}
        columns={columns}
        rows={shown.data}
        rowKey={({ uid }) => uid}
        empty={text.emptyAll}
        error={shown.error}
        onRetry={() => void shown.refetch()}
      />
      {!isSearching && list.hasNextPage && (
        <Button kind="secondary" className="self-center" isBusy={list.isFetchingNextPage} onClick={() => void list.fetchNextPage()}>
          {en.loadMore}
        </Button>
      )}
    </>
  );
}

function Drafts() {
  const me = useStaff();
  const names = useNames();
  const drafts = useDrafts(true);
  const [open, setOpen] = useState<{ kind: "edit" | "delete"; draft: Draft } | null>(null);
  const close = () => setOpen(null);
  const columns: Column<Draft>[] = [
    { header: text.name, cell: ({ displayName }) => <span className="font-semibold">{displayName}</span> },
    { header: text.phone, cell: ({ phone }) => <span className="whitespace-nowrap">{formatPhone(phone)}</span> },
    { header: text.services, cell: ({ serviceIds }) => names.serviceNames(serviceIds) },
    { header: text.place, cell: ({ homeAreaId }) => names.placeName(homeAreaId) },
    { header: text.expires, cell: ({ expireAt }) => <span className="whitespace-nowrap">{formatDateTime(expireAt)}</span> },
    {
      header: en.edit,
      cell: (draft) => (
        <div className="-my-1.5 flex">
          <Button kind="quiet" className="px-3!" onClick={() => setOpen({ kind: "edit", draft })}>
            {en.edit}
          </Button>
          <Button kind="quiet" className="px-3! text-error!" onClick={() => setOpen({ kind: "delete", draft })}>
            {text.remove}
          </Button>
        </div>
      ),
    },
  ];
  return (
    <>
      <DataTable
        caption={text.tabs.drafts}
        columns={columns}
        rows={
          names.isReady ? drafts.data?.filter(({ homeAreaId }) => looksAfter(me, names.zoneOf(homeAreaId))) : undefined
        }
        rowKey={({ phone }) => phone}
        empty={text.emptyDrafts}
        error={drafts.error}
        onRetry={() => void drafts.refetch()}
      />
      {open?.kind === "edit" && <DraftDialog draft={open.draft} onClose={close} />}
      {open?.kind === "delete" && <DeleteDraftDialog draft={open.draft} onClose={close} />}
    </>
  );
}
