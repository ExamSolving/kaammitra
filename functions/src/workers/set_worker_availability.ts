import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { readOwnWorker, workerRef } from "./worker_record.js";

const DAY = 24 * 60 * 60 * 1000;

const availabilityInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.enum(["available", "busy"]) }),
  z.strictObject({
    action: z.literal("off"),
    /** The first working day again, in India. Null means "until I change it". */
    availableFrom: z.iso.date().nullable(),
  }),
  /** Paused workers are hidden from search but keep their profile. */
  z.strictObject({ action: z.enum(["pause", "resume"]) }),
]);

export const setWorkerAvailabilityOptions: UserCallOptions<typeof availabilityInput> = {
  name: "setWorkerAvailability",
  access: "user",
  input: availabilityInput,
  rateLimit: "setWorkerAvailability",
  handler: async (context) => {
    const { input, tx, now } = context;
    await readOwnWorker(context);
    if (input.action === "pause" || input.action === "resume") {
      const accountStatus = input.action === "pause" ? "paused" : "active";
      tx.update(workerRef(context), { accountStatus, updatedAt: now });
      return { accountStatus };
    }
    const from =
      input.action === "off" && input.availableFrom
        ? new Date(`${input.availableFrom}T00:00:00+05:30`)
        : null;
    // Yesterday or in three years is a typing mistake, not a plan.
    const isPlausible =
      from !== null && from.getTime() > now.getTime() && from.getTime() < now.getTime() + 180 * DAY;
    tx.update(workerRef(context), {
      availability: input.action,
      availableFrom: isPlausible ? from : null,
      updatedAt: now,
    });
    return { availability: input.action };
  },
};

export const setWorkerAvailability = secureCallable(setWorkerAvailabilityOptions);
