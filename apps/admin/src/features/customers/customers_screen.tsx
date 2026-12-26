"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { CheckField, TextField } from "@/components/field";
import { Page } from "@/components/page";
import { PhoneLink } from "@/components/phone_link";
import { useNames } from "@/features/workers/names";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useCustomers, useFoundCustomers, type Customer } from "./api";
import { CustomerDetail } from "./customer_detail";

const text = en.customers;

export function CustomersScreen() {
  const id = useSearchParams().get("id");
  return (
    <Page title={text.title} intro={text.intro} permission="customers.view">
      {id ? <CustomerDetail key={id} uid={id} /> : <CustomerList />}
    </Page>
  );
}

function CustomerList() {
  const names = useNames();
  const [typed, setTyped] = useState("");
  const [search, setSearch] = useState("");
  const [isBlocked, setIsBlocked] = useState(false);
  const isSearching = search.length >= 2;
  const list = useCustomers(isBlocked, !isSearching);
  const found = useFoundCustomers(search);
  const shown = isSearching ? found : list;
  const columns: Column<Customer>[] = [
    {
      header: text.name,
      cell: ({ uid, name }) => (
        <Link href={`/customers?id=${encodeURIComponent(uid)}`} className="font-semibold text-primary underline">
          {name || en.formerUser}
        </Link>
      ),
    },
    { header: text.phone, cell: ({ phone }) => <PhoneLink phone={phone} /> },
    { header: text.place, cell: ({ homeAreaId }) => names.placeName(homeAreaId) },
    {
      header: text.state,
      cell: ({ status, hasWorkerProfile }) => (
        <div className="flex flex-wrap gap-1">
          {status !== "active" && <Badge kind="error">{text.status[status] ?? status}</Badge>}
          {hasWorkerProfile && <Badge kind="info">{text.alsoWorker}</Badge>}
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
        <div className="sm:mt-9">
          <CheckField
            label={text.onlyBlocked}
            checked={isBlocked}
            disabled={isSearching}
            onChange={(event) => setIsBlocked(event.target.checked)}
          />
        </div>
      </form>
      <DataTable
        caption={text.title}
        columns={columns}
        rows={shown.data}
        rowKey={({ uid }) => uid}
        empty={text.empty}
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
