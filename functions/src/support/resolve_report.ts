import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { StaffCallOptions } from "../core/secure_call.js";
import { coversZone } from "../core/staff.js";
import { userId } from "./blocks.js";
import { REPORT_RULES } from "./report_rules.js";

const resolveInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("take"), reportId: userId }),
  z.strictObject({
    action: z.literal("close"),
    reportId: userId,
    outcome: z.enum(REPORT_RULES.outcomes),
    /** What was checked and done. For staff only. */
    note: z.string().trim().min(3).max(500),
  }),
]);

/**
 * Staff take a report and close it with a result. A suspension or a removed
 * review is a step of its own, with its own rules and entry in the audit log.
 */
export const resolveReportOptions: StaffCallOptions<typeof resolveInput> = {
  name: "resolveReport",
  access: "staff",
  permission: "reports.resolve",
  input: resolveInput,
  handler: async (context) => {
    const { input, db, tx, now, staff } = context;
    const ref = db.doc(`reports/${input.reportId}`);
    const report = (await tx.get(ref)).data();
    if (!report) {
      throw new AppError("not-found");
    }
    if (staff.zoneIds.length > 0 && !coversZone(staff, String(report["zoneId"]))) {
      throw new AppError("permission-denied", { fields: ["zoneId"] });
    }
    if (report["isClosed"] === true) {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    if (staff.uid === report["reporterId"] || staff.uid === report["reportedUserId"]) {
      throw new AppError("permission-denied");
    }
    const me = { uid: staff.uid, name: staff.displayName };
    const status =
      input.action === "take" ? "in_review" : input.outcome === "no_violation" ? "dismissed" : "resolved";
    tx.update(ref, {
      status,
      assignedTo: input.action === "take" ? me : (report["assignedTo"] ?? me),
      ...(input.action === "close" && { isClosed: true, outcome: input.outcome, closedAt: now }),
      updatedAt: now,
    });
    context.audit({
      action: `report.${input.action}`,
      targetType: "reports",
      targetId: input.reportId,
      reason: input.action === "take" ? "Started to look at it" : `${input.outcome}: ${input.note}`,
      before: { status: report["status"] },
      after: { status, reportedUserId: report["reportedUserId"], reasonCode: report["reasonCode"] },
    });
    if (input.action === "close") {
      // The same words for every result; the other person has privacy too.
      context.notify({
        uid: String(report["reporterId"]),
        type: "report_closed",
        target: { kind: "support", id: input.reportId },
        state: "closed",
      });
    }
    return { status };
  },
};

export const resolveReport = secureCallable(resolveReportOptions);
