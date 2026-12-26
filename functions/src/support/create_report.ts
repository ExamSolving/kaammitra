import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { CallContext, UserCallOptions } from "../core/secure_call.js";
import { zoneOf } from "../workers/review_queue.js";
import { prepareBlock, publicName, userId } from "./blocks.js";
import { isHighPriority, REPORT_RULES, type ReportTarget } from "./report_rules.js";

type Data = Record<string, unknown>;

const target = <Type extends ReportTarget>(type: Type) =>
  z.strictObject({
    targetType: z.literal(type),
    /** A worker, a job (the ID of its enquiry) or a review. */
    targetId: userId,
    reasonCode: z.enum(REPORT_RULES.reasons[type]),
    /** For staff only, so phone numbers are allowed. */
    details: z.string().trim().max(REPORT_RULES.maxDetails),
    /** From saveEnquiryPhoto. */
    photoIds: z.array(z.string().regex(/^[A-Za-z0-9-]{16,64}$/)).max(REPORT_RULES.maxPhotos),
    alsoBlock: z.boolean(),
  });

const reportInput = z
  .discriminatedUnion("targetType", [target("user"), target("job"), target("review")])
  .refine(
    ({ reasonCode, details }) =>
      reasonCode !== "other" || details.length >= REPORT_RULES.minDetailsForOther,
    { path: ["details"] },
  );

type Reported = { uid: string; role: "customer" | "worker"; zoneId: unknown; quote: string | null };

/** Whom the report is about. What the caller cannot see does not exist. */
async function findReported(
  { db, tx, uid }: CallContext<unknown>,
  type: ReportTarget,
  id: string,
): Promise<Reported> {
  const collection = { user: "workers", job: "enquiries", review: "reviews" }[type];
  const saved: Data | undefined = (await tx.get(db.doc(`${collection}/${id}`))).data();
  if (type === "user" && saved?.["verificationStatus"] === "approved") {
    return { uid: id, role: "worker", zoneId: await zoneOf({ db, tx }, saved["homeAreaId"]), quote: null };
  }
  if (type === "job" && (saved?.["customerId"] === uid || saved?.["workerId"] === uid)) {
    const role = saved["customerId"] === uid ? "worker" : "customer";
    return { uid: String(saved[`${role}Id`]), role, zoneId: saved["zoneId"], quote: null };
  }
  if (type === "review" && saved?.["status"] === "published") {
    const quote = typeof saved["comment"] === "string" ? saved["comment"] : null;
    return { uid: String(saved["customerId"]), role: "customer", zoneId: saved["zoneId"], quote };
  }
  throw new AppError("not-found");
}

export const createReportOptions: UserCallOptions<typeof reportInput> = {
  name: "createReport",
  access: "user",
  input: reportInput,
  handler: async (context) => {
    const { input, db, tx, uid, now, user } = context;
    const { targetType, targetId, reasonCode } = input;
    const reported = await findReported(context, targetType, targetId);
    if (reported.uid === uid) {
      throw new AppError("not-allowed-now", { fields: ["targetId"] });
    }
    const [other, otherWorker, ownWorker] = await Promise.all(
      [`users/${reported.uid}`, `workers/${reported.uid}`, `workers/${uid}`].map(
        async (path) => (await tx.get(db.doc(path))).data(),
      ),
    );
    const block = input.alsoBlock ? await prepareBlock(context, reported.uid, "report") : null;

    // One open report for each thing is enough.
    const { docs } = await tx.get(
      db
        .collection("reports")
        .where("reporterId", "==", uid)
        .where("targetId", "==", targetId)
        .where("isClosed", "==", false)
        .limit(1),
    );
    if (docs[0]) {
      block?.();
      return { reportId: docs[0].id, isExisting: true };
    }
    await context.takeLimit("createReport");

    const ref = db.collection("reports").doc();
    tx.create(ref, {
      reporterId: uid,
      reporterName: publicName(user ?? undefined, ownWorker),
      reporterPhone: user?.["phone"] ?? null,
      reportedUserId: reported.uid,
      reportedName: publicName(other, reported.role === "worker" ? otherWorker : undefined),
      reportedPhone: other?.["phone"] ?? null,
      reportedRole: reported.role,
      targetType,
      targetId,
      reasonCode,
      details: input.details,
      // The review can change or disappear in the meantime.
      quote: reported.quote,
      // Only the reporter's own folder, whatever the app sends.
      photoPaths: input.photoIds.map((photoId) => `enquiries/${uid}/${photoId}.jpg`),
      priority: isHighPriority(reasonCode) ? "high" : "normal",
      zoneId: reported.zoneId ?? null,
      status: "open",
      isClosed: false,
      assignedTo: null,
      outcome: null,
      closedAt: null,
      createdAt: now,
      updatedAt: now,
      schemaVersion: 1,
    });
    block?.();
    return { reportId: ref.path.slice("reports/".length), isExisting: false };
  },
};

export const createReport = secureCallable(createReportOptions);
