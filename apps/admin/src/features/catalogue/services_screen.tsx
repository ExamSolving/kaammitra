"use client";

import { useState } from "react";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { Page } from "@/components/page";
import { en } from "@/text/en";
import { useServices } from "./api";
import { ActiveBadge, SourceBadge } from "./badges";
import type { Service, Stored } from "./catalogue";
import { ServiceDialog } from "./service_dialog";

const text = en.services;

export function ServicesScreen() {
  const services = useServices();
  const [open, setOpen] = useState<Stored<Service> | "new" | null>(null);

  const columns: Column<Stored<Service>>[] = [
    { header: text.order, cell: (service) => service.sortOrder, className: "w-20" },
    {
      header: text.name,
      cell: ({ name }) => (
        <>
          <span className="font-semibold">{name.en}</span>
          <span lang="hi" className="block text-ink-muted">
            {name.hi}
          </span>
        </>
      ),
    },
    {
      header: text.words,
      cell: ({ keywords }) => <span className="line-clamp-2 text-ink-muted">{keywords.join(", ")}</span>,
      className: "min-w-60",
    },
    { header: en.catalogue.status, cell: ({ isActive }) => <ActiveBadge isActive={isActive} /> },
    { header: en.catalogue.source, cell: ({ isOnline }) => <SourceBadge isOnline={isOnline} /> },
    {
      header: en.edit,
      cell: (service) => (
        <Button kind="quiet" className="-my-1.5" aria-label={`${en.edit}: ${service.name.en}`} onClick={() => setOpen(service)}>
          {en.edit}
        </Button>
      ),
    },
  ];

  return (
    <Page
      title={text.title}
      intro={text.intro}
      permission="catalogue.edit"
      actions={
        <Button disabled={!services.data} onClick={() => setOpen("new")}>
          {text.add}
        </Button>
      }
    >
      <DataTable
        caption={text.title}
        columns={columns}
        rows={services.data}
        rowKey={(service) => service.id}
        empty={text.empty}
        error={services.error}
        onRetry={() => void services.refetch()}
      />
      {open && (
        <ServiceDialog
          service={open === "new" ? null : open}
          others={services.data ?? []}
          onClose={() => setOpen(null)}
        />
      )}
    </Page>
  );
}
