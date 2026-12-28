import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { DEFAULT_LIMITS } from "../core/settings.js";

const version = z.string().regex(/^\d{1,3}\.\d{1,3}\.\d{1,3}$/);
const changes = z.string().trim().max(1000);

/**
 * Legal versions and the catalogue version are missing on purpose. The first
 * must match texts inside the app, the second is counted by the backend.
 */
const configInput = z.strictObject({
  public: z
    .strictObject({
      /** Older apps stop working until they are updated. */
      minVersion: version,
      /** Older apps are offered an update. */
      latestVersion: version,
      /** One point on each line. Both languages or none. */
      whatsNew: z
        .strictObject({ en: changes, hi: changes })
        .refine(({ en, hi }) => (en === "") === (hi === "")),
      maintenance: z.boolean(),
      supportPhone: z.string().regex(/^\+91\d{10}$/).nullable(),
    })
    .partial()
    .optional(),
  private: z
    .strictObject({
      appCheckMode: z.enum(["monitor", "enforce"]),
      limits: z.partialRecord(
        z.enum(Object.keys(DEFAULT_LIMITS) as [keyof typeof DEFAULT_LIMITS]),
        z.int().min(0).max(1000),
      ),
    })
    .partial()
    .optional(),
  reason: z.string().trim().min(3).max(200),
}).refine((input) => Object.keys({ ...input.public, ...input.private }).length > 0);

type Data = Record<string, unknown>;

export const updateAppConfigOptions: StaffCallOptions<typeof configInput> = {
  name: "updateAppConfig",
  access: "staff",
  permission: "config.edit",
  input: configInput,
  handler: async ({ input, db, tx, now, audit }) => {
    const publicRef = db.doc("app_config/public");
    const privateRef = db.doc("app_config/private");
    const saved = {
      public: (await tx.get(publicRef)).data() ?? {},
      private: (await tx.get(privateRef)).data() ?? {},
    };

    const versions: Data = { ...saved.public, ...input.public };
    if (isHigher(versions["minVersion"], versions["latestVersion"])) {
      // Nobody could install the version that everybody needs.
      throw new AppError("invalid-input", { fields: ["minVersion"] });
    }

    for (const [name, ref] of [["public", publicRef], ["private", privateRef]] as const) {
      const wanted: Data = { ...input[name] };
      if (Object.keys(wanted).length === 0) {
        continue;
      }
      if (wanted["limits"]) {
        // Keep the limits that this request does not mention.
        wanted["limits"] = { ...(saved[name]["limits"] as Data), ...(wanted["limits"] as Data) };
      }
      tx.set(ref, { ...wanted, updatedAt: now, schemaVersion: 1 }, { merge: true });
      audit({
        action: "config.update",
        targetType: "app_config",
        targetId: name,
        reason: input.reason,
        before: Object.fromEntries(
          Object.keys(wanted).map((key) => [key, saved[name][key] ?? null]),
        ),
        after: wanted,
      });
    }
    return { saved: true };
  },
};

/** Compares as numbers, so 0.10.0 is higher than 0.9.0. */
function isHigher(one: unknown, other: unknown): boolean {
  if (typeof one !== "string" || typeof other !== "string") {
    return false;
  }
  const right = other.split(".").map(Number);
  const difference = one.split(".").map((part, index) => Number(part) - (right[index] ?? 0));
  return (difference.find((value) => value !== 0) ?? 0) > 0;
}

export const updateAppConfig = secureCallable(updateAppConfigOptions);
