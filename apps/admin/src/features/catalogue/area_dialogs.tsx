"use client";

import { useState } from "react";
import { DISTRICT, slug, type CatalogueLocality, type CatalogueZone } from "@shared/catalogue/localities.mjs";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { CheckField, SelectField, TextArea, TextField } from "@/components/field";
import { en } from "@/text/en";
import { useSaveArea, withoutMarker } from "./api";
import { parsePosition, splitWords, type Stored } from "./catalogue";
import { isNameComplete, NameFields } from "./name_fields";

const text = en.localities;

export function LocalityDialog({
  locality,
  zones,
  others,
  onClose,
}: {
  /** Null for a new place. */
  locality: Stored<CatalogueLocality> | null;
  zones: Stored<CatalogueZone>[];
  others: CatalogueLocality[];
  onClose: () => void;
}) {
  const save = useSaveArea();
  const [name, setName] = useState(locality?.name ?? { en: "", hi: "" });
  const [zoneId, setZoneId] = useState(locality?.zoneId ?? zones[0]?.id ?? "");
  const [villages, setVillages] = useState(locality?.aliases.join(", ") ?? "");
  const [pincodes, setPincodes] = useState(locality?.pincodes.join(", ") ?? "");
  const [position, setPosition] = useState(
    locality ? `${locality.centroid.latitude}, ${locality.centroid.longitude}` : "",
  );
  const [isActive, setIsActive] = useState(locality?.isActive ?? true);

  const zone = zones.find((item) => item.id === zoneId);
  const id = locality?.id ?? `${zoneId}_${slug(name.en)}`;
  const isTaken = !locality && others.some((other) => other.id === id);
  const codes = splitWords(pincodes);
  const areCodesValid = codes.every((code) => /^[1-9][0-9]{5}$/.test(code));
  const centroid = parsePosition(position);
  const canSave =
    isNameComplete(name) && slug(name.en) !== "" && !isTaken && codes.length > 0 && areCodesValid && !!zone && !!centroid;

  return (
    <Dialog title={locality ? text.editTitle : text.add} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        canSave={canSave}
        savedNotice={en.catalogue.saved}
        onSave={async (reason) => {
          if (!zone || !centroid) return;
          await save(
            { id, type: "locality", name, zoneId, aliases: splitWords(villages), pincodes: codes, centroid, isActive },
            reason,
            zone.isOnline ? undefined : withoutMarker(zone),
          );
        }}
      >
        <NameFields value={name} onChange={setName} maxLength={60} error={isTaken ? text.idTaken : null} />
        <div className="grid gap-5 sm:grid-cols-2">
          <SelectField label={text.zone} value={zoneId} onChange={(event) => setZoneId(event.target.value)}>
            {zones.map((item) => (
              <option key={item.id} value={item.id}>
                {item.name.en}
              </option>
            ))}
          </SelectField>
          <TextField
            label={text.pincodes}
            hint={text.pincodesHint}
            error={pincodes && !areCodesValid ? text.pincodeError : null}
            required
            value={pincodes}
            onChange={(event) => setPincodes(event.target.value)}
          />
        </div>
        <TextArea
          label={text.villages}
          hint={text.villagesHint}
          value={villages}
          onChange={(event) => setVillages(event.target.value)}
        />
        <div>
          <TextField
            label={text.position}
            hint={text.positionHint}
            error={position && !centroid ? text.positionError : null}
            required
            value={position}
            onChange={(event) => setPosition(event.target.value)}
          />
          {centroid && (
            <a
              className="mt-1 inline-block text-sm font-medium text-primary underline"
              href={`https://www.google.com/maps/search/?api=1&query=${centroid.latitude},${centroid.longitude}`}
              target="_blank"
              rel="noreferrer"
            >
              {text.openMap}
            </a>
          )}
        </div>
        <CheckField
          label={en.catalogue.isActive}
          hint={en.catalogue.activeHint}
          checked={isActive}
          onChange={(event) => setIsActive(event.target.checked)}
        />
      </ChangeForm>
    </Dialog>
  );
}

export function ZoneDialog({
  zone,
  others,
  onClose,
}: {
  zone: Stored<CatalogueZone> | null;
  others: CatalogueZone[];
  onClose: () => void;
}) {
  const save = useSaveArea();
  const [name, setName] = useState(zone?.name ?? { en: "", hi: "" });
  const [isActive, setIsActive] = useState(zone?.isActive ?? true);
  const id = zone?.id ?? `${DISTRICT}_${slug(name.en)}`;
  const isTaken = !zone && others.some((other) => other.id === id);

  return (
    <Dialog title={zone ? text.editZoneTitle : text.addZone} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        canSave={isNameComplete(name) && slug(name.en) !== "" && !isTaken}
        savedNotice={en.catalogue.saved}
        onSave={(reason) =>
          save({ id, type: "zone", name, parentId: zone?.parentId ?? DISTRICT, isActive }, reason)
        }
      >
        <NameFields value={name} onChange={setName} maxLength={60} error={isTaken ? text.idTaken : null} />
        <CheckField
          label={en.active}
          hint={en.catalogue.activeHint}
          checked={isActive}
          onChange={(event) => setIsActive(event.target.checked)}
        />
      </ChangeForm>
    </Dialog>
  );
}
