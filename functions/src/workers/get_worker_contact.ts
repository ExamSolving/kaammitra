import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import { rateWindow } from "../core/rate_limit.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { blockBetween } from "../support/blocks.js";
import { toMillis } from "./worker_record.js";

const DAY = 24 * 60 * 60 * 1000;
const KEEP_DAYS = 365;

const contactInput = z.strictObject({
  workerId: z.string().regex(/^[A-Za-z0-9_-]{3,128}$/),
  channel: z.enum(["call", "whatsapp"]),
});

/**
 * The only way for a customer to get a worker's number. Each contact is
 * recorded, and the number of different workers a day is limited.
 */
export const getWorkerContactOptions: UserCallOptions<typeof contactInput> = {
  name: "getWorkerContact",
  access: "user",
  input: contactInput,
  handler: async (context) => {
    const { input, db, tx, uid, now, user } = context;
    if (input.workerId === uid) {
      throw new AppError("not-allowed-now", { fields: ["workerId"] });
    }
    const worker = (await tx.get(db.doc(`workers/${input.workerId}`))).data();
    const block = await blockBetween(context, uid, input.workerId);
    if (block === "own") {
      throw new AppError("not-allowed-now", { fields: ["blocked"] });
    }
    if (block || worker?.["isListed"] !== true) {
      throw new AppError("not-found");
    }
    const contact = (await tx.get(db.doc(`workers/${input.workerId}/private/contact`))).data();
    const recordRef = db.doc(
      `worker_contacts/${uid}_${input.workerId}_${rateWindow("day", now).key}`,
    );
    const record = (await tx.get(recordRef)).data();
    // Calling the same worker again the same day is always possible.
    if (!record) {
      const isNewAccount = now.getTime() - toMillis(user?.["createdAt"]) < DAY;
      await context.takeLimit("getWorkerContact", { isHalf: isNewAccount });
    }

    const channels = new Set([...((record?.["channels"] ?? []) as string[]), input.channel]);
    tx.set(recordRef, {
      customerId: uid,
      workerId: input.workerId,
      homeAreaId: worker["homeAreaId"],
      channels: [...channels],
      count: Number(record?.["count"] ?? 0) + 1,
      createdAt: record?.["createdAt"] ?? now,
      updatedAt: now,
      expireAt: new Date(now.getTime() + KEEP_DAYS * DAY),
      schemaVersion: 1,
    });
    return {
      phone: contact?.["phone"] ?? null,
      whatsappPhone: contact?.["whatsappPhone"] ?? null,
    };
  },
};

export const getWorkerContact = secureCallable(getWorkerContactOptions);
