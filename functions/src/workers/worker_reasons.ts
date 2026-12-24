import { z } from "zod";

/** Must match packages/contracts/worker_reasons.json; a test checks this. */
export const WORKER_REASONS = {
  /** Why a profile or a change was not accepted. */
  review: [
    "photo_unclear",
    "name_wrong",
    "services_unclear",
    "not_reachable",
    "identity_missing",
    "outside_area",
    "other",
  ],
  /** Why an account was suspended or banned. */
  account: ["complaint", "no_show", "unsafe", "fake_details", "other"],
} as const;

/** Read by the worker, who sees the reason in the app language above it. */
export const messageToWorker = z.string().trim().max(500);

/** "other" says nothing, so it needs words. */
export const isExplained = (input: { reasonCode: string; message: string }): boolean =>
  input.reasonCode !== "other" || input.message.length >= 3;
