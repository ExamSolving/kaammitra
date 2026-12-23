import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import type { StaffCallOptions, UserCallOptions } from "../core/secure_call.js";

/** Examples that prove the core works. They exist only in the emulator. */
const checkInput = z.strictObject({ message: z.string().trim().min(1).max(100) });

export const coreCheckOptions: UserCallOptions<typeof checkInput> = {
  name: "coreCheck",
  access: "user",
  input: checkInput,
  rateLimit: "coreCheck",
  handler: async ({ input, now }) => ({
    message: input.message,
    serverTime: now.toISOString(),
  }),
};

const staffInput = z.strictObject({ reason: z.string().trim().min(3).max(200) });

export const coreStaffCheckOptions: StaffCallOptions<typeof staffInput> = {
  name: "coreStaffCheck",
  access: "staff",
  permission: "config.edit",
  input: staffInput,
  handler: async ({ input, audit, staff }) => {
    audit({
      action: "core.check",
      targetType: "system",
      targetId: "core",
      reason: input.reason,
    });
    return { role: staff.role };
  },
};

export const coreCheck = secureCallable(coreCheckOptions);
export const coreStaffCheck = secureCallable(coreStaffCheckOptions);
