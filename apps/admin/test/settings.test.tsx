import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, it, vi } from "vitest";
import defaultLimits from "@shared/contracts/default_limits.json";
import { NoticeProvider } from "@/components/notice";
import { toSettings } from "@/features/config/settings";
import { SettingsScreen } from "@/features/config/settings_screen";
import { en } from "@/text/en";

const save = vi.hoisted(() => vi.fn());
vi.mock("@/features/staff_auth/session", () => ({
  useStaff: () => ({ uid: "me", displayName: "Me", role: "super_admin", zoneIds: [] }),
}));
vi.mock("@/features/config/api", () => ({
  useSaveSettings: () => save,
  useSettings: () => ({ data: toSettings(undefined, undefined, defaultLimits), dataUpdatedAt: 1 }),
}));

const text = en.settings;
const field = (label: string) => screen.getByLabelText(label);
const fill = async (label: string, value: string) => {
  await userEvent.clear(field(label));
  await userEvent.type(field(label), value);
};

beforeEach(() => {
  save.mockReset().mockResolvedValue(undefined);
  render(
    <QueryClientProvider client={new QueryClient()}>
      <NoticeProvider>
        <SettingsScreen />
      </NoticeProvider>
    </QueryClientProvider>,
  );
});

it("announces a new version that everybody must install", async () => {
  const review = screen.getByRole("button", { name: text.review });
  const force = screen.getByRole("checkbox", { name: new RegExp(`^${text.force}`) });
  await fill(text.latestVersion, "0.2.0");
  expect(force).toHaveProperty("checked", false);
  await userEvent.click(force);
  expect(field(text.minVersion)).toHaveProperty("value", "0.2.0");

  await fill(text.whatsNew.en, "Dark theme{enter}Faster search");
  expect(review).toHaveProperty("disabled", true);
  await fill(text.whatsNew.hi, "डार्क थीम{enter}तेज़ खोज");
  await userEvent.click(review);

  const dialog = within(screen.getByRole("dialog"));
  await userEvent.type(dialog.getByLabelText(en.reasonLabel), "New release");
  await userEvent.click(dialog.getByRole("button", { name: en.save }));
  await waitFor(() =>
    expect(save).toHaveBeenCalledWith(
      {
        public: {
          latestVersion: "0.2.0",
          minVersion: "0.2.0",
          whatsNew: { en: "Dark theme\nFaster search", hi: "डार्क थीम\nतेज़ खोज" },
        },
      },
      "New release",
    ),
  );
});

it("refuses to block everybody", async () => {
  await fill(text.minVersion, "0.3.0");
  screen.getByText(text.minTooHigh);
  expect(screen.getByRole("button", { name: text.review })).toHaveProperty("disabled", true);
});
