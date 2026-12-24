import { describe, expect, it, vi } from "vitest";
import { createFirstAdmin, staffUid as scriptUid } from "../../../scripts/create_first_admin.mjs";
import { staffUid } from "../../src/staff/manage_staff.js";

const EMAIL = "owner@example.com";

/** Answers like Google and remembers every request. */
function google({ subtype = "IDENTITY_PLATFORM", admins = [{}] as object[] } = {}) {
  return vi.fn(async (url: string, init: { method: string; body?: string }) =>
    Response.json(
      url.endsWith(":runQuery") ? admins : url.endsWith("/config") && init.method === "GET" ? { subtype } : {},
    ),
  );
}
const run = (send: ReturnType<typeof google>) =>
  createFirstAdmin({ email: EMAIL, name: "Owner", token: "t", send });

describe("scripts/create_first_admin.mjs", () => {
  it("uses the same ID as the backend", () => {
    expect(scriptUid(EMAIL)).toBe(staffUid(EMAIL));
  });

  it("invites one Super Admin, who must still set up a second factor", async () => {
    const send = google();
    await run(send);
    const commit = send.mock.calls.find(([url]) => url.endsWith(":commit"));
    const { writes } = JSON.parse(commit?.[1].body ?? "");
    expect(writes[0].update.name).toMatch(new RegExp(`admin_users/${staffUid(EMAIL)}$`));
    expect(writes[0].update.fields.status).toEqual({ stringValue: "invited" });
    expect(writes[1].update.name).toContain("audit_logs/");
  });

  it("changes nothing when a Super Admin exists or the project is not upgraded", async () => {
    for (const send of [google({ admins: [{ document: {} }] }), google({ subtype: "FIREBASE_AUTH" })]) {
      await expect(run(send)).rejects.toThrow();
      expect(send.mock.calls.every(([url]) => !/(:commit|accounts)$/.test(url))).toBe(true);
    }
  });
});
