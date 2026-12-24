import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { prepareQueue } from "./review_queue.js";
import { toMillis, workerRef } from "./worker_record.js";

const AGAIN_AFTER_DAYS = 30;

const appealInput = z.strictObject({ note: z.string().trim().min(10).max(500) });

export const requestReinstatementOptions: UserCallOptions<typeof appealInput> = {
  name: "requestReinstatement",
  access: "user",
  input: appealInput,
  rateLimit: "requestReinstatement",
  handler: async (context) => {
    const { db, tx, uid, now, input } = context;
    const worker = (await tx.get(workerRef(context))).data();
    const statusRef = db.doc(`workers/${uid}/private/status`);
    const status = (await tx.get(statusRef)).data() ?? {};
    if (worker?.["accountStatus"] !== "suspended" && worker?.["accountStatus"] !== "banned") {
      throw new AppError("not-allowed-now", { fields: ["accountStatus"] });
    }
    if (status["appealStatus"] === "open") {
      throw new AppError("not-allowed-now", { fields: ["appealStatus"] });
    }
    if (status["appealStatus"] === "refused") {
      const readyAt = toMillis(status["appealDecidedAt"]) + AGAIN_AFTER_DAYS * 24 * 60 * 60 * 1000;
      if (now.getTime() < readyAt) {
        throw new AppError("not-allowed-now", {
          retryAfterSeconds: Math.ceil((readyAt - now.getTime()) / 1000),
        });
      }
    }
    const saveQueue = await prepareQueue(context, uid, worker["homeAreaId"]);
    const appeal = { appealStatus: "open", appealNote: input.note };
    tx.update(statusRef, { ...appeal, updatedAt: now });
    saveQueue(worker, { ...status, ...appeal }, now);
    return { appealStatus: "open" };
  },
};

export const requestReinstatement = secureCallable(requestReinstatementOptions);
