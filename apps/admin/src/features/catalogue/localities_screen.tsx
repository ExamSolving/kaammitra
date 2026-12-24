"use client";

import { useState } from "react";
import type { CatalogueLocality, CatalogueZone } from "@shared/catalogue/localities.mjs";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { SelectField, TextField } from "@/components/field";
import { Page } from "@/components/page";
import { en } from "@/text/en";
import { useAreas } from "./api";
import { ActiveBadge, SourceBadge } from "./badges";
import type { Stored } from "./catalogue";
import { ImportDialog } from "./import_dialog";
import { LocalityDialog, ZoneDialog } from "./area_dialogs";

const text = en.localities;
type Locality = Stored<CatalogueLocality>;
type Zone = Stored<CatalogueZone>;

type Open =
  | { kind: "locality"; item: Locality | null }
  | { kind: "zone"; item: Zone | null }
  | { kind: "import" }
  | null;

const Name = ({ name }: { name: { en: string; hi: string } }) => (
  <>
    <span className="font-semibold">{name.en}</span>
    <span lang="hi" className="block text-ink-muted">
      {name.hi}
    </span>
  </>
);

const EditButton = ({ name, onClick }: { name: string; onClick: () => void }) => (
  <Button kind="quiet" className="-my-1.5" aria-label={`${en.edit}: ${name}`} onClick={onClick}>
    {en.edit}
  </Button>
);

export function LocalitiesScreen() {
  const areas = useAreas();
  const [tab, setTab] = useState<keyof typeof text.tabs>("localities");
  const [open, setOpen] = useState<Open>(null);
  const [search, setSearch] = useState("");
  const [zoneId, setZoneId] = useState("");

  const zones = areas.data?.zones ?? [];
  const localities = areas.data?.localities ?? [];
  const zoneName = (id: string) => zones.find((zone) => zone.id === id)?.name.en ?? id;
  const wanted = search.trim().toLowerCase();
  const found = localities.filter(
    (area) =>
      (zoneId === "" || area.zoneId === zoneId) &&
      [area.name.en, area.name.hi, ...area.aliases, ...area.pincodes].some((word) =>
        word.toLowerCase().includes(wanted),
      ),
  );

  const localityColumns: Column<Locality>[] = [
    { header: text.name, cell: ({ name }) => <Name name={name} />, className: "min-w-44" },
    { header: text.zone, cell: (area) => zoneName(area.zoneId) },
    {
      header: text.villages,
      cell: ({ aliases }) => <span className="line-clamp-2 text-ink-muted">{aliases.join(", ") || "–"}</span>,
      className: "min-w-56",
    },
    { header: text.pincodes, cell: ({ pincodes }) => pincodes.join(", ") },
    { header: en.catalogue.status, cell: ({ isActive }) => <ActiveBadge isActive={isActive} /> },
    { header: en.catalogue.source, cell: ({ isOnline }) => <SourceBadge isOnline={isOnline} /> },
    {
      header: en.edit,
      cell: (item) => <EditButton name={item.name.en} onClick={() => setOpen({ kind: "locality", item })} />,
    },
  ];
  const zoneColumns: Column<Zone>[] = [
    { header: text.zone, cell: ({ name }) => <Name name={name} /> },
    { header: text.count, cell: ({ id }) => localities.filter((area) => area.zoneId === id).length },
    { header: en.catalogue.status, cell: ({ isActive }) => <ActiveBadge isActive={isActive} /> },
    { header: en.catalogue.source, cell: ({ isOnline }) => <SourceBadge isOnline={isOnline} /> },
    {
      header: en.edit,
      cell: (item) => <EditButton name={item.name.en} onClick={() => setOpen({ kind: "zone", item })} />,
    },
  ];
  const table = {
    rowKey: ({ id }: { id: string }) => id,
    error: areas.error,
    onRetry: () => void areas.refetch(),
  };
  const close = () => setOpen(null);

  return (
    <Page
      title={text.title}
      intro={text.intro}
      permission="catalogue.edit"
      actions={
        <>
          <Button kind="secondary" disabled={!areas.data} onClick={() => setOpen({ kind: "import" })}>
            {en.import.button}
          </Button>
          <Button
            disabled={!areas.data}
            onClick={() => setOpen({ kind: tab === "zones" ? "zone" : "locality", item: null })}
          >
            {tab === "zones" ? text.addZone : text.add}
          </Button>
        </>
      }
    >
      <div className="flex gap-1 border-b border-border">
        {(["localities", "zones"] as const).map((name) => (
          <button
            key={name}
            type="button"
            aria-pressed={tab === name}
            onClick={() => setTab(name)}
            className={`-mb-px border-b-2 px-4 py-2 font-semibold ${tab === name ? "border-primary text-primary" : "border-transparent text-ink-muted hover:text-ink"}`}
          >
            {text.tabs[name]}
          </button>
        ))}
      </div>
      {tab === "zones" ? (
        <DataTable {...table} caption={text.tabs.zones} columns={zoneColumns} rows={areas.data?.zones} empty={text.emptyZones} />
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-[2fr_1fr]">
            <TextField label={text.search} type="search" value={search} onChange={(event) => setSearch(event.target.value)} />
            <SelectField label={text.zone} value={zoneId} onChange={(event) => setZoneId(event.target.value)}>
              <option value="">{text.allZones}</option>
              {zones.map((zone) => (
                <option key={zone.id} value={zone.id}>
                  {zone.name.en}
                </option>
              ))}
            </SelectField>
          </div>
          <DataTable {...table} caption={text.title} columns={localityColumns} rows={areas.data && found} empty={text.empty} />
        </>
      )}
      {open?.kind === "locality" && (
        <LocalityDialog locality={open.item} zones={zones} others={localities} onClose={close} />
      )}
      {open?.kind === "zone" && <ZoneDialog zone={open.item} others={zones} onClose={close} />}
      {open?.kind === "import" && <ImportDialog online={[...zones, ...localities].filter((area) => area.isOnline)} onClose={close} />}
    </Page>
  );
}
