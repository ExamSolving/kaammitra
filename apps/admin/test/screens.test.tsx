import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { ChangeForm } from "@/components/change_form";
import { DataTable } from "@/components/data_table";
import { NoticeProvider } from "@/components/notice";
import { Page } from "@/components/page";
import { Shell } from "@/components/shell";
import { ImportDialog } from "@/features/catalogue/import_dialog";
import { AppError } from "@/lib/backend";
import type { Role } from "@/lib/permissions";

const session = vi.hoisted(() => ({ role: "moderator" as string }));
const callBackend = vi.hoisted(() => vi.fn());

vi.mock("next/navigation", () => ({ usePathname: () => "/" }));
vi.mock("@/features/staff_auth/session", () => ({
  useStaff: () => ({ uid: "me", email: "me@example.com", displayName: "Me", role: session.role, zoneIds: [] }),
  useSession: () => ({ signOut: vi.fn() }),
}));
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));

const show = (content: ReactNode) =>
  render(
    <QueryClientProvider client={new QueryClient()}>
      <NoticeProvider>{content}</NoticeProvider>
    </QueryClientProvider>,
  );

beforeEach(() => vi.resetAllMocks());

describe("menu and pages", () => {
  it.each<[Role, string[]]>([
    ["moderator", ["Home", "Enquiries", "Jobs", "Customers", "Workers", "Reviews", "Reports", "Support", "Statistics", "Audit log"]],
    ["admin", ["Home", "Enquiries", "Jobs", "Customers", "Workers", "Reviews", "Reports", "Support", "News", "Plans", "Payments", "Statistics", "Services", "Localities", "Audit log"]],
    ["super_admin", ["Home", "Enquiries", "Jobs", "Customers", "Workers", "Reviews", "Reports", "Support", "News", "Plans", "Payments", "Statistics", "Services", "Localities", "Staff", "Audit log", "Settings"]],
  ])("%s", (role, expected) => {
    session.role = role;
    show(<Shell>content</Shell>);
    const links = screen.getAllByRole("link").map((link) => link.textContent);
    expect(links.filter(Boolean)).toEqual(expected);
  });

  it("refuses a page that is opened by its address", () => {
    session.role = "admin";
    show(
      <Page title="Staff" permission="staff.manage" actions={<button type="button">Invite</button>}>
        secret
      </Page>,
    );
    expect(screen.queryByText("secret")).toBeNull();
    expect(screen.queryByRole("button")).toBeNull();
    expect(screen.getByText(/cannot open this page/)).toBeTruthy();
  });
});

describe("ChangeForm", () => {
  it("needs a reason, keeps the form after an error and closes after saving", async () => {
    const user = userEvent.setup();
    const onSave = vi.fn().mockRejectedValueOnce(new AppError("offline")).mockResolvedValue(undefined);
    const onClose = vi.fn();
    show(<ChangeForm onSave={onSave} onClose={onClose} savedNotice="Done" />);

    const save = screen.getByRole<HTMLButtonElement>("button", { name: "Save" });
    expect(save.disabled).toBe(true);
    await user.type(screen.getByLabelText("Reason"), "  Wrong spelling ");
    await user.click(save);
    expect((await screen.findByRole("alert")).textContent).toContain("No connection");
    expect(onClose).not.toHaveBeenCalled();

    await user.click(save);
    await waitFor(() => expect(onClose).toHaveBeenCalledOnce());
    expect(onSave).toHaveBeenLastCalledWith("Wrong spelling");
    expect(screen.getByText("Done")).toBeTruthy();
  });
});

describe("DataTable", () => {
  const table = { caption: "People", columns: [{ header: "Name", cell: (row: string) => row }], rowKey: (row: string) => row, empty: "Nobody" };

  it("shows loading, empty, rows and errors", () => {
    const { rerender } = render(<DataTable {...table} rows={undefined} />);
    expect(screen.queryByText("Nobody")).toBeNull();
    rerender(<DataTable {...table} rows={[]} />);
    expect(screen.getByText("Nobody")).toBeTruthy();
    rerender(<DataTable {...table} rows={["Anita"]} />);
    expect(screen.getByRole("cell", { name: "Anita" })).toBeTruthy();
    rerender(<DataTable {...table} rows={undefined} error={new AppError("permission-denied")} onRetry={vi.fn()} />);
    expect(screen.getByRole("alert").textContent).toContain("Your role does not allow this");
    expect(screen.getByRole("button", { name: "Try again" })).toBeTruthy();
  });
});

describe("ImportDialog", () => {
  const header = "id,name_en,name_hi,zone,villages,pincode,latitude,longitude,active";
  const file = (...rows: string[]) => new File([[header, ...rows].join("\n")], "localities.csv", { type: "text/csv" });

  it("explains wrong rows and saves nothing", async () => {
    const user = userEvent.setup();
    show(<ImportDialog online={[]} onClose={vi.fn()} />);
    await user.upload(screen.getByLabelText("CSV file"), file(",Hata,Hata,Hata,,27420,26.7,83.7,yes"));
    expect((await screen.findByRole("alert")).textContent).toContain("Row 2 (Hata)");
    await user.type(screen.getByLabelText("Reason"), "Import");
    expect(screen.getByRole<HTMLButtonElement>("button", { name: /Save/ }).disabled).toBe(true);
  });

  it("saves the town first and continues after a lost connection", async () => {
    const user = userEvent.setup();
    callBackend.mockResolvedValueOnce({}).mockRejectedValueOnce(new AppError("offline")).mockResolvedValue({});
    const onClose = vi.fn();
    show(<ImportDialog online={[]} onClose={onClose} />);
    await user.upload(
      screen.getByLabelText("CSV file"),
      file(",Hata,हाटा,Hata,,274203,26.7,83.7,yes", ",Bazaar,बाज़ार,Hata,,274203,26.8,83.7,yes"),
    );
    await user.type(screen.getByLabelText("Reason"), "Import");
    await user.click(await screen.findByRole("button", { name: "Save 3 places" }));
    await user.click(await screen.findByRole("button", { name: "Save 2 places" }));
    await waitFor(() => expect(onClose).toHaveBeenCalled());
    expect(callBackend.mock.calls.map(([, area]) => area.id)).toEqual([
      "up_kushinagar_hata",
      "up_kushinagar_hata_hata",
      "up_kushinagar_hata_hata",
      "up_kushinagar_hata_bazaar",
    ]);
  });
});
