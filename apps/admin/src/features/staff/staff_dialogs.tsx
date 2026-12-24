"use client";

import { useState } from "react";
import type { CatalogueZone } from "@shared/catalogue/localities.mjs";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { CheckField, SelectField, TextField } from "@/components/field";
import type { Stored } from "@/features/catalogue/catalogue";
import { AppError } from "@/lib/backend";
import { ROLES, type Role } from "@/lib/permissions";
import { en } from "@/text/en";
import { useManageStaff, type StaffAction, type StaffMember } from "./api";

const text = en.staff;

export function AccessDialog({
  member,
  zones,
  onClose,
}: {
  /** Null for an invitation. */
  member: StaffMember | null;
  zones: Stored<CatalogueZone>[];
  onClose: () => void;
}) {
  const { invite, update } = useManageStaff();
  const [email, setEmail] = useState(member?.email ?? "");
  const [displayName, setDisplayName] = useState(member?.displayName ?? "");
  const [role, setRole] = useState<Role>(member?.role ?? "moderator");
  const [zoneIds, setZoneIds] = useState(member?.zoneIds ?? []);
  const [isTaken, setIsTaken] = useState(false);

  async function save(reason: string): Promise<string | void> {
    const access = { displayName: displayName.trim(), role, zoneIds: role === "moderator" ? zoneIds : [] };
    if (member) return update(member.uid, access, reason);
    setIsTaken(false);
    try {
      const { isMailSent } = await invite(email.trim(), access, reason);
      return isMailSent ? text.invited : text.invitedNoMail;
    } catch (error) {
      setIsTaken(error instanceof AppError && error.fields.includes("email"));
      throw error;
    }
  }

  return (
    <Dialog title={member ? text.editTitle : text.inviteTitle} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        canSave={displayName.trim().length >= 2 && email.includes("@")}
        saveLabel={member ? en.save : text.invite}
        savedNotice={member ? text.saved : text.invited}
        onSave={save}
      >
        <div className="grid gap-5 sm:grid-cols-2">
          <TextField
            label={text.name}
            required
            maxLength={60}
            value={displayName}
            onChange={(event) => setDisplayName(event.target.value)}
          />
          <TextField
            label={text.email}
            type="email"
            hint={text.emailHint}
            error={isTaken ? text.emailTaken : null}
            required
            disabled={!!member}
            value={email}
            onChange={(event) => setEmail(event.target.value)}
          />
        </div>
        <SelectField
          label={text.role}
          hint={text.roleHints[role]}
          value={role}
          onChange={(event) => setRole(event.target.value as Role)}
        >
          {ROLES.map((item) => (
            <option key={item} value={item}>
              {en.roles[item]}
            </option>
          ))}
        </SelectField>
        {role === "moderator" && (
          <fieldset>
            <legend className="font-medium">{text.zones}</legend>
            <p className="mb-3 text-sm text-ink-muted">{text.zonesHint}</p>
            <div className="grid gap-2 sm:grid-cols-2">
              {zones
                .filter((zone) => zone.isOnline)
                .map((zone) => (
                  <CheckField
                    key={zone.id}
                    label={zone.name.en}
                    checked={zoneIds.includes(zone.id)}
                    onChange={(event) =>
                      setZoneIds(
                        event.target.checked ? [...zoneIds, zone.id] : zoneIds.filter((id) => id !== zone.id),
                      )
                    }
                  />
                ))}
            </div>
          </fieldset>
        )}
      </ChangeForm>
    </Dialog>
  );
}

export function ActionDialog({
  action,
  member,
  onClose,
}: {
  action: StaffAction | "resend";
  member: StaffMember;
  onClose: () => void;
}) {
  const { act, invite } = useManageStaff();
  const words = text.actions[action];
  return (
    <Dialog title={`${words.label}: ${member.displayName}`} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        saveLabel={words.label}
        savedNotice={words.saved}
        isDanger={action !== "enable" && action !== "resend"}
        onSave={async (reason) => {
          if (action !== "resend") return act(member.uid, action, reason);
          const { displayName, role, zoneIds } = member;
          const { isMailSent } = await invite(member.email, { displayName, role, zoneIds }, reason);
          return isMailSent ? words.saved : text.invitedNoMail;
        }}
      >
        <p>{words.text(member.displayName)}</p>
      </ChangeForm>
    </Dialog>
  );
}
