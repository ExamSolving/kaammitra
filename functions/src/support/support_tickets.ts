import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import { AppError } from "../core/errors.js";
import type { CallContext, StaffCallOptions, UserCallOptions } from "../core/secure_call.js";
import { userId } from "./blocks.js";
import { SUPPORT_RULES } from "./support_rules.js";

type Data = Record<string, unknown>;

const DAY = 24 * 60 * 60 * 1000;
const FIRST_NUMBER = 1001;
/** Enough for every real question, and a limit for the size of a page. */
const MAX_MESSAGES = 100;

const ticketId = userId;
const text = z.string().trim().min(2).max(SUPPORT_RULES.maxText);

const answerBy = (now: Date) => new Date(now.getTime() + SUPPORT_RULES.daysToAnswer * DAY);

function addMessage(
  { db, tx, now }: CallContext<unknown>,
  id: string,
  ticket: Data,
  message: { senderRole: "user" | "staff"; text: string; isInternal: boolean },
): number {
  const count = Number(ticket["messageCount"]) + 1;
  if (count > MAX_MESSAGES) {
    throw new AppError("not-allowed-now", { fields: ["messageCount"] });
  }
  // The number is the ID, so two answers at the same time cannot be mixed up.
  tx.create(db.doc(`support_tickets/${id}/messages/${String(count).padStart(3, "0")}`), {
    ...message,
    // For the database rule: only the owner reads it, and never a note.
    userId: ticket["userId"],
    at: now,
    schemaVersion: 1,
  });
  return count;
}

const ticketInput = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("create"),
    category: z.enum(SUPPORT_RULES.categories),
    text: text.min(SUPPORT_RULES.minText),
  }),
  z.strictObject({ action: z.literal("reply"), ticketId, text }),
  z.strictObject({ action: z.literal("close"), ticketId }),
]);

/** Questions to the team, from customers and workers. */
export const saveSupportTicketOptions: UserCallOptions<typeof ticketInput> = {
  name: "saveSupportTicket",
  access: "user",
  input: ticketInput,
  handler: async (context) => {
    const { input, db, tx, uid, now, user } = context;
    if (input.action === "create") {
      const { docs } = await tx.get(
        db.collection("support_tickets").where("userId", "==", uid).where("isClosed", "==", false).limit(10),
      );
      if (docs.length >= SUPPORT_RULES.maxOpen) {
        throw new AppError("not-allowed-now", { fields: ["openTickets"] });
      }
      const counterRef = db.doc("counters/support_tickets");
      const counter = (await tx.get(counterRef)).data();
      await context.takeLimit("createSupportTicket");

      const number = Number(counter?.["next"] ?? FIRST_NUMBER);
      const ref = db.collection("support_tickets").doc();
      const id = ref.path.slice("support_tickets/".length);
      const ticket = {
        /** Short, for a phone call. */
        number: `KM-${number}`,
        userId: uid,
        userName: user?.["displayName"] ?? "",
        phone: user?.["phone"] ?? null,
        category: input.category,
        /** For the lists. */
        firstText: input.text.slice(0, 120),
        status: "open",
        isClosed: false,
        assignedTo: null,
        dueAt: answerBy(now),
        messageCount: 0,
        createdAt: now,
        updatedAt: now,
        schemaVersion: 1,
      };
      tx.set(counterRef, { next: number + 1 });
      const messageCount = addMessage(context, id, ticket, { senderRole: "user", text: input.text, isInternal: false });
      tx.create(ref, { ...ticket, messageCount });
      return { ticketId: id, number: ticket.number };
    }

    const ref = db.doc(`support_tickets/${input.ticketId}`);
    const ticket = (await tx.get(ref)).data();
    if (ticket?.["userId"] !== uid) {
      throw new AppError("not-found");
    }
    if (ticket["isClosed"] === true) {
      if (input.action === "close") {
        return { status: "resolved" };
      }
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    if (input.action === "close") {
      tx.update(ref, { status: "resolved", isClosed: true, updatedAt: now });
      return { status: "resolved" };
    }
    await context.takeLimit("replySupportTicket");
    const messageCount = addMessage(context, input.ticketId, ticket, {
      senderRole: "user",
      text: input.text,
      isInternal: false,
    });
    tx.update(ref, {
      messageCount,
      status: "open",
      // More words of a waiting person do not give the team more time.
      ...(ticket["status"] !== "open" && { dueAt: answerBy(now) }),
      updatedAt: now,
    });
    return { status: "open" };
  },
};

const staffInput = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("reply"), ticketId, text }),
  /** Only staff see it. */
  z.strictObject({ action: z.literal("note"), ticketId, text }),
  z.strictObject({ action: z.literal("close"), ticketId, text }),
]);

export const answerSupportTicketOptions: StaffCallOptions<typeof staffInput> = {
  name: "answerSupportTicket",
  access: "staff",
  permission: "reports.resolve",
  input: staffInput,
  handler: async (context) => {
    const { input, db, tx, now, staff, requestId } = context;
    const ref = db.doc(`support_tickets/${input.ticketId}`);
    const ticket = (await tx.get(ref)).data();
    if (!ticket) {
      throw new AppError("not-found");
    }
    if (ticket["isClosed"] === true) {
      throw new AppError("not-allowed-now", { fields: ["status"] });
    }
    const isInternal = input.action === "note";
    const status = isInternal ? String(ticket["status"]) : input.action === "close" ? "resolved" : "waiting_user";
    const messageCount = addMessage(context, input.ticketId, ticket, {
      senderRole: "staff",
      text: input.text,
      isInternal,
    });
    tx.update(ref, {
      messageCount,
      status,
      isClosed: input.action === "close",
      assignedTo: { uid: staff.uid, name: staff.displayName },
      updatedAt: now,
    });
    context.audit({
      action: `support.${input.action}`,
      targetType: "support_tickets",
      targetId: input.ticketId,
      // The words are in the ticket and disappear together with the account.
      reason: String(ticket["number"]),
      before: { status: ticket["status"] },
      after: { status },
    });
    if (!isInternal) {
      context.notify({
        uid: String(ticket["userId"]),
        type: "support_answered",
        target: { kind: "support_ticket", id: input.ticketId },
        state: requestId,
      });
    }
    return { status };
  },
};

export const saveSupportTicket = secureCallable(saveSupportTicketOptions);
export const answerSupportTicket = secureCallable(answerSupportTicketOptions);
