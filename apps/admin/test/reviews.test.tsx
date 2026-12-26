import { readFileSync } from "node:fs";
import { join } from "node:path";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, it, vi } from "vitest";
import rules from "@shared/contracts/review_rules.json";
import { NoticeProvider } from "@/components/notice";
import { possibleReviewDecisions, type Review, type ReviewDecision } from "@/features/reviews/review";
import { ReviewDialog } from "@/features/reviews/review_dialog";
import { en } from "@/text/en";

const callBackend = vi.hoisted(() => vi.fn());
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));

const review: Review = {
  id: "e_sample",
  workerId: "w_ramesh",
  workerName: "Ramesh Kumar",
  customerName: "Anita",
  zoneId: null,
  rating: 2,
  tags: [],
  comment: "Came late",
  reply: "Sorry for that",
  status: "published",
  heldFor: null,
  removeReason: null,
  isEdited: false,
  createdAt: null,
};
const show = (decision: ReviewDecision) => {
  const onClose = vi.fn();
  render(
    <QueryClientProvider client={new QueryClient()}>
      <NoticeProvider>
        <ReviewDialog decision={decision} review={review} onClose={onClose} />
      </NoticeProvider>
    </QueryClientProvider>,
  );
  return onClose;
};
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", { name });

beforeEach(() => vi.resetAllMocks());

it("offers what fits the state", () => {
  expect(possibleReviewDecisions(review)).toEqual(["remove", "remove_reply"]);
  expect(possibleReviewDecisions({ status: "held", reply: null })).toEqual(["publish", "remove"]);
  expect(possibleReviewDecisions({ status: "removed", reply: null })).toEqual(["publish"]);
});

it("removes only with a reason and a note", async () => {
  const user = userEvent.setup();
  const onClose = show("remove");
  expect(screen.getByText("Came late")).toBeDefined();
  await user.type(screen.getByLabelText(en.reviews.note), "Insults in the comment");
  expect(button("Remove").disabled).toBe(true);
  await user.selectOptions(screen.getByLabelText(en.reviews.reason), "abusive");
  await user.click(button("Remove"));
  await waitFor(() => expect(onClose).toHaveBeenCalled());
  const sample = readFileSync(
    join(import.meta.dirname, "../../../packages/contracts/samples/remove_review_request.json"),
    "utf8",
  );
  expect(callBackend).toHaveBeenCalledWith("moderateReview", JSON.parse(sample).payload);
});

it("shows the answer that will be removed", () => {
  show("remove_reply");
  expect(screen.getByText("Sorry for that")).toBeDefined();
});

it("has words for every reason and label", () => {
  for (const code of rules.removeReasons) expect(en.reviews.reasons[code]).toBeTruthy();
  for (const tag of [...rules.goodTags, ...rules.badTags]) expect(en.reviews.tags[tag]).toBeTruthy();
});
