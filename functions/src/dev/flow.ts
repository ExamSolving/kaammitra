import { randomUUID } from "node:crypto";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, type Firestore } from "firebase-admin/firestore";
import type { z } from "zod";
import { firebaseAccountServices, type AccountServices } from "../accounts/account_services.js";
import { rateWindow } from "../core/rate_limit.js";
import { runSecureCall, type SecureCallOptions } from "../core/secure_call.js";
import { DEFAULT_LIMITS, readSettings, type LimitedAction } from "../core/settings.js";
import { respondToEnquiryOptions } from "../jobs/answer_enquiry.js";
import { cancelBookingOptions, updateBookingStatusOptions } from "../jobs/change_booking.js";
import { closePendingEnquiries } from "../jobs/close_enquiries.js";
import { createEnquiryOptions } from "../jobs/create_enquiry.js";
import { expireOldEnquiries } from "../jobs/enquiry_jobs.js";
import { indiaDate } from "../jobs/job_time.js";
import { countRecentDays } from "../operations/daily_stats.js";
import { replyToReviewOptions } from "../reviews/reply_to_review.js";
import { submitReviewOptions } from "../reviews/submit_review.js";
import { createReportOptions } from "../support/create_report.js";
import { answerSupportTicketOptions, saveSupportTicketOptions } from "../support/support_tickets.js";
import { bootstrapUserOptions } from "../users/profile.js";
import { createAssistedDraftOptions } from "../workers/assisted_drafts.js";
import { getWorkerContactOptions } from "../workers/get_worker_contact.js";
import { firebasePhotoFiles, type PhotoFiles } from "../workers/photo_files.js";
import { requestReinstatementOptions } from "../workers/request_reinstatement.js";
import { reviewWorkerApplicationOptions } from "../workers/review_worker_application.js";
import { saveWorkerProfileOptions } from "../workers/save_worker_profile.js";
import { setWorkerAccountStatusOptions } from "../workers/set_worker_account_status.js";
import { submitWorkerProfileOptions } from "../workers/submit_worker_profile.js";
import { syncAllWorkers } from "../workers/worker_listing.js";
import { saveWorkerPhotoOptions } from "../workers/worker_photos.js";
import {
  COURT,
  CUSTOMERS,
  PEOPLE,
  phoneOf,
  portrait,
  PREPARED,
  TOWN,
  WORKERS,
  workPicture,
  type CustomerId,
  type WorkerId,
} from "./flow_people.js";

/**
 * People to sign in with and jobs in every state, for the local emulator.
 * Everything goes through the real functions, only with an earlier time. So
 * the records, messages and ratings are exactly what the app would create.
 */
const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
const STAFF = "s_super_admin";

export interface FlowServices {
  files: PhotoFiles;
  accounts: AccountServices;
  createLogin(uid: string, phone: string): Promise<void>;
}

const picture = async (svg: string): Promise<string> => {
  const { default: sharp } = await import("sharp");
  return (await sharp(Buffer.from(svg)).jpeg({ quality: 85 }).toBuffer()).toString("base64");
};

export async function addFlow(db: Firestore, services: FlowServices, realNow: Date): Promise<void> {
  if (!(await db.doc(`admin_users/${STAFF}`).get()).data()) {
    throw new Error("The sample staff are missing. Start once with: bash scripts/dev.sh --fresh");
  }
  const { files } = services;
  let now = realNow;
  /** A time in India, some days before today. */
  const at = (daysAgo: number, hour: number) =>
    void (now = new Date(new Date(`${indiaDate(realNow)}T00:00:00+05:30`).getTime() - daysAgo * DAY + hour * HOUR));
  const ago = (hours: number) => void (now = new Date(realNow.getTime() - hours * HOUR));
  /** The day of the work, counted from the real today. */
  const day = (ahead: number) => indiaDate(new Date(realNow.getTime() + ahead * DAY));

  const limits = Object.fromEntries(Object.keys(DEFAULT_LIMITS).map((action) => [action, 1000]));
  const send = <Schema extends z.ZodType>(uid: string, options: SecureCallOptions<Schema>, payload: unknown) =>
    runSecureCall(
      options,
      {
        data: { requestId: randomUUID(), payload },
        caller: { uid, phone: phoneOf(uid), authTime: now.getTime() / 1000 - 60, hasSecondFactor: uid === STAFF },
        isAppVerified: true,
      },
      { db, loadSettings: async () => readSettings({ limits }), now: () => now, isEmulator: true, warn: console.warn },
    );

  // Logins first: if a number is taken, nothing has been changed yet.
  for (const uid of PEOPLE) {
    await services.createLogin(uid, phoneOf(uid)!);
  }

  at(21, 10);
  const config = (await db.doc("app_config/public").get()).data()?.["legalVersions"] ?? { privacy: 1, terms: 1 };
  const signUp = (uid: string, displayName: string, activeMode: string) =>
    send(uid, bootstrapUserOptions, {
      displayName,
      language: "en",
      activeMode,
      acceptedVersions: config,
      isAdult: true,
    });
  for (const [uid, { name, house, landmark }] of Object.entries(CUSTOMERS)) {
    await signUp(uid, name, "customer");
    // The app writes these itself.
    const address = { landmark, pincode: "274304", geo: null, updatedAt: now, schemaVersion: 1 };
    await db.doc(`users/${uid}/addresses/1`).set({ ...address, label: "home", line1: house, areaId: TOWN });
    if (uid === "demo_anita") {
      await db
        .doc(`users/${uid}/addresses/2`)
        .set({ ...address, label: "shop", line1: "Gupta Store, Ravindra Nagar", areaId: COURT });
    }
    await db.doc(`users/${uid}`).update({ homeAreaId: TOWN, defaultAddressId: "1" });
  }

  const approve = (uid: string) =>
    send(STAFF, reviewWorkerApplicationOptions(files), {
      action: "approve",
      uid,
      checklist: {
        phoneReached: true,
        faceMatches: true,
        identitySeen: true,
        localityConfirmed: true,
        workConfirmed: true,
      },
      idType: "voter_id",
      method: "in_person",
      note: "Sample",
    });
  const waiting = ["demo_deepak", "demo_sunita"];
  for (const [uid, worker] of Object.entries(WORKERS)) {
    at(waiting.includes(uid) ? 1 : 20, 11);
    await signUp(uid, worker.name, "worker");
    await db.doc(`users/${uid}`).update({ homeAreaId: worker.area });
    const save = (section: string, fields: object) => send(uid, saveWorkerProfileOptions, { section, ...fields });
    await save("basics", { displayName: worker.name, languages: ["hi", "bho"], whatsappPhone: worker.phone });
    await save("services", { serviceIds: worker.services });
    await save("work", {
      experienceYears: worker.years,
      visitChargePaise: worker.visit === null ? null : worker.visit * 100,
      startingPricePaise: worker.start === null ? null : worker.start * 100,
      about: worker.about,
    });
    await save("area", { homeAreaId: worker.area, radiusKm: worker.radius });
    const usual = ["08:00", "20:00"];
    await save("hours", {
      workingHours: { mon: usual, tue: usual, wed: usual, thu: usual, fri: usual, sat: usual, sun: ["09:00", "17:00"] },
    });
    await send(uid, saveWorkerPhotoOptions(files), { purpose: "profile", image: await picture(portrait(worker)) });
    for (const number of [1, 2]) {
      now = new Date(now.getTime() + 60_000);
      await send(uid, saveWorkerPhotoOptions(files), {
        purpose: "portfolio",
        image: await picture(workPicture(worker, number)),
        serviceId: worker.services[0]!,
      });
    }
    await send(uid, submitWorkerProfileOptions, { agrees: true, language: "en" });
    if (waiting.includes(uid)) continue;
    now = new Date(now.getTime() + 5 * HOUR);
    if (uid === "demo_sanjay") {
      await send(STAFF, reviewWorkerApplicationOptions(files), {
        action: "request_changes",
        uid,
        reasonCode: "photo_unclear",
        message: "Please add a photo with more light.",
        note: "Sample",
      });
    } else {
      await approve(uid);
    }
  }
  await syncAllWorkers(db, now);

  const ask = async (
    from: CustomerId,
    workerId: WorkerId,
    description: string,
    date: string,
    changes: { timeSlot?: string; isUrgent?: boolean; serviceId?: string } = {},
  ): Promise<string> => {
    const { enquiryId } = await send(from, createEnquiryOptions, {
      workerId,
      serviceId: WORKERS[workerId].services[0],
      description,
      photoIds: [],
      preferredDate: date,
      timeSlot: "afternoon",
      isUrgent: false,
      addressId: "1",
      ...changes,
    });
    return String(enquiryId);
  };
  const answer = (workerId: WorkerId, enquiryId: string, reasonCode?: string) =>
    send(
      workerId,
      respondToEnquiryOptions,
      reasonCode ? { action: "decline", enquiryId, reasonCode } : { action: "accept", enquiryId },
    );
  const step = (uid: string, bookingId: string, action: string, fields: object = {}) =>
    send(uid, updateBookingStatusOptions, { action, bookingId, ...fields });

  /** A complete job in the past, from the enquiry to the review. */
  const finished = async (
    daysAgo: number,
    from: CustomerId,
    workerId: WorkerId,
    description: string,
    rupees: number | null,
    review?: { rating: number; tags: string[]; comment: string; reply?: string },
  ) => {
    at(daysAgo, 8);
    const id = await ask(from, workerId, description, day(-daysAgo));
    at(daysAgo, 9);
    await answer(workerId, id);
    at(daysAgo, 12.5);
    await step(workerId, id, "start");
    at(daysAgo, 15);
    await step(workerId, id, "done", { finalAmountPaise: rupees === null ? null : rupees * 100 });
    at(daysAgo, 16);
    await step(from, id, "confirm");
    if (review) {
      const { reply, ...words } = review;
      at(daysAgo, 17);
      await send(from, submitReviewOptions, { bookingId: id, ...words });
      if (reply) {
        at(daysAgo, 19);
        await send(workerId, replyToReviewOptions, { reviewId: id, text: reply });
      }
    }
    return id;
  };
  const good = { rating: 5, tags: ["on_time", "good_work"] };
  await finished(17, "demo_pooja", "demo_ramesh", "The bathroom tap does not close.", 250, {
    ...good,
    comment: "समय पर आए और अच्छा काम किया।",
    reply: "धन्यवाद। फिर बुलाइएगा।",
  });
  await finished(16, "demo_rakesh", "demo_suresh", "Two fans and one switch need repair.", 400, {
    ...good,
    comment: "Quick and clean work.",
  });
  await finished(15, "demo_rakesh", "demo_vinod", "The bike does not start in the morning.", 350, {
    rating: 4,
    tags: ["good_work", "fair_price"],
    comment: "Good work, fair price.",
    reply: "Thank you. Call me any time.",
  });
  await finished(14, "demo_anita", "demo_ramesh", "The kitchen sink is blocked.", 300, {
    ...good,
    comment: "Came on time and explained the problem.",
    reply: "Thank you. Call me any time.",
  });
  await finished(12, "demo_pooja", "demo_imran", "The fridge does not get cold.", 900, {
    rating: 4,
    tags: ["friendly"],
    comment: "फ्रिज अब ठीक चल रहा है।",
  });
  await finished(11, "demo_rakesh", "demo_ajay", "One wall of the front room needs paint.", 1500, {
    rating: 2,
    tags: ["late"],
    comment: "The work is fine, but he came two hours late.",
    reply: "Sorry for the delay. The road was closed.",
  });
  await finished(9, "demo_anita", "demo_vinod", "Service and oil change for the scooter.", 450, {
    ...good,
    comment: "घर पर आकर ठीक कर दिया।",
  });
  // Without an answer, so that Ramesh can write one.
  await finished(8, "demo_rakesh", "demo_ramesh", "The water tank is leaking.", 600, {
    rating: 4,
    tags: ["good_work", "friendly"],
    comment: "Good work, but he had to come twice.",
  });
  await finished(7, "demo_pooja", "demo_ajay", "Small plaster repair near the window.", 700, {
    ...good,
    comment: "Clean work and a fair price.",
  });

  // Enquiries of Anita that did not become work.
  at(6, 9);
  await ask("demo_anita", "demo_vinod", "The rear brake of the bike is weak.", day(-6), { timeSlot: "morning" });
  at(6, 13);
  await expireOldEnquiries(db, now);
  at(5, 9);
  const declined = await ask("demo_anita", "demo_imran", "The washing machine makes a loud noise.", day(-4));
  at(5, 11);
  await answer("demo_imran", declined, "busy");
  at(4, 9);
  const cancelled = await ask("demo_anita", "demo_ajay", "The gate needs new paint.", day(-2));
  at(4, 10);
  await answer("demo_ajay", cancelled);
  at(4, 15);
  await send("demo_anita", cancelBookingOptions, { bookingId: cancelled, reasonCode: "not_needed" });

  // Yesterday: finished, but Anita has not rated it yet.
  await finished(1, "demo_anita", "demo_suresh", "The light in the kitchen flickers.", 200);

  // A complaint that staff decide in the portal.
  at(3, 9);
  const disputed = await ask("demo_pooja", "demo_suresh", "New wiring for one room.", day(-2));
  at(3, 10);
  await answer("demo_suresh", disputed);
  at(2, 13);
  await step("demo_suresh", disputed, "start");
  at(2, 16);
  await step("demo_suresh", disputed, "done", { finalAmountPaise: 120000 });
  at(2, 18);
  await step("demo_pooja", disputed, "dispute", {
    reasonCode: "not_finished",
    note: "Two switches still do not work.",
  });

  // Open work of Anita, one job in each state.
  ago(30);
  const confirmed = await ask("demo_anita", "demo_suresh", "Please connect a new fan in the bedroom.", day(1), {
    timeSlot: "morning",
  });
  const moved = await ask("demo_anita", "demo_ajay", "The bedroom needs putty and two coats of paint.", day(3));
  const running = await ask("demo_anita", "demo_vinod", "The clutch of the bike slips.", day(1));
  const toConfirm = await ask("demo_anita", "demo_ramesh", "The kitchen tap is leaking.", day(1));
  ago(27);
  await answer("demo_suresh", confirmed);
  await answer("demo_ajay", moved);
  await answer("demo_vinod", running);
  await answer("demo_ramesh", toConfirm);
  ago(20);
  await step("demo_ajay", moved, "propose", { date: day(4), timeSlot: "morning" });
  ago(4);
  await step("demo_ramesh", toConfirm, "start");
  ago(2);
  await step("demo_ramesh", toConfirm, "done", { finalAmountPaise: 25000 });
  ago(1.5);
  await step("demo_vinod", running, "start");
  ago(1);
  await ask("demo_anita", "demo_imran", "The AC runs, but the room does not get cool.", day(1));

  // Work of Ramesh: two new enquiries, one agreed job, one wish for another time.
  ago(26);
  const agreed = await ask("demo_rakesh", "demo_ramesh", "The fridge door does not close.", day(1), {
    serviceId: "appliance_repair",
    timeSlot: "evening",
  });
  const otherTime = await ask("demo_pooja", "demo_ramesh", "The cooler pump does not work.", day(2), {
    serviceId: "appliance_repair",
  });
  ago(25);
  await answer("demo_ramesh", agreed);
  await answer("demo_ramesh", otherTime);
  ago(3);
  await step("demo_pooja", otherTime, "propose", { date: day(3), timeSlot: "evening" });
  ago(1);
  await ask("demo_pooja", "demo_ramesh", "Please fit a new shower in the bathroom.", day(2), { timeSlot: "morning" });
  ago(0.5);
  await ask("demo_rakesh", "demo_ramesh", "The main pipe is broken and water runs out.", day(1), {
    timeSlot: "morning",
    isUrgent: true,
  });

  // More for the portal: report, suspension with appeal, prepared profile, questions.
  at(5, 10);
  const missed = await ask("demo_rakesh", "demo_raju", "The toilet flush does not work.", day(-4));
  at(5, 12);
  await answer("demo_raju", missed);
  at(3, 20);
  await send("demo_rakesh", cancelBookingOptions, { bookingId: missed, reasonCode: "no_show_worker" });
  await send("demo_rakesh", createReportOptions, {
    targetType: "job",
    targetId: missed,
    reasonCode: "no_show",
    details: "He accepted the job but did not come and did not pick up the phone.",
    photoIds: [],
    alsoBlock: false,
  });
  at(2, 11);
  await send(STAFF, setWorkerAccountStatusOptions(files), {
    action: "suspend",
    uid: "demo_raju",
    reasonCode: "no_show",
    days: 7,
    message: "You did not come to an agreed job.",
    note: "One report",
  });
  at(1, 10);
  await send("demo_raju", requestReinstatementOptions, { note: "My bike broke down that day. I am sorry." });
  await send(STAFF, createAssistedDraftOptions, {
    action: "save",
    phone: PREPARED.phone,
    displayName: PREPARED.name,
    languages: ["hi"],
    whatsappPhone: null,
    serviceIds: ["electrician"],
    experienceYears: 10,
    visitChargePaise: null,
    startingPricePaise: 15000,
    about: "",
    homeAreaId: TOWN,
    radiusKm: 5,
    hasAgreed: true,
  });
  at(2, 12);
  const { ticketId } = await send("demo_anita", saveSupportTicketOptions, {
    action: "create",
    category: "app",
    text: "How can I change my phone number?",
  });
  at(1, 12);
  await send(STAFF, answerSupportTicketOptions, {
    action: "reply",
    ticketId,
    text: "Please call our team. We check who you are and then help you.",
  });
  ago(5);
  await send("demo_ramesh", saveSupportTicketOptions, {
    action: "create",
    category: "worker_profile",
    text: "I want to add one more kind of work to my profile.",
  });
  ago(6);
  for (const workerId of ["demo_ramesh", "demo_suresh"]) {
    await send("demo_pooja", getWorkerContactOptions, { workerId, channel: "call" });
  }
  for (const workerId of ["demo_ramesh", "demo_vinod"] as const) {
    await db.doc(`users/demo_anita/favourites/${workerId}`).set({
      workerName: WORKERS[workerId].name,
      serviceId: WORKERS[workerId].services[0],
      addedAt: now,
      schemaVersion: 1,
    });
  }

  await syncAllWorkers(db, realNow);
  await countRecentDays(db, realNow);
  // The sample must not use up what you may do today.
  for (const [action, { per }] of Object.entries(DEFAULT_LIMITS) as [LimitedAction, { per: "hour" | "day" }][]) {
    for (const uid of [...PEOPLE, STAFF]) {
      await db.doc(`rate_limits/${action}_${uid}_${rateWindow(per, realNow).key}`).delete();
    }
  }
}

/** Takes the people above away again, with everything that they did. */
export async function removeFlow(db: Firestore, services: FlowServices, now: Date): Promise<void> {
  const wipe = (path: string) => db.recursiveDelete(db.doc(path));
  const wipeAll = async (collection: string, field: string, uid: string) => {
    const { docs } = await db.collection(collection).where(field, "==", uid).get();
    for (const { id } of docs) {
      await wipe(`${collection}/${id}`);
    }
  };
  for (const uid of PEOPLE) {
    // Your own test accounts get their open places back.
    await closePendingEnquiries(db, uid, "customerId", now);
    await closePendingEnquiries(db, uid, "workerId", now);
  }
  for (const uid of PEOPLE) {
    for (const collection of ["enquiries", "bookings", "reviews", "worker_contacts"]) {
      await wipeAll(collection, "customerId", uid);
      await wipeAll(collection, "workerId", uid);
    }
    await wipeAll("reports", "reporterId", uid);
    await wipeAll("reports", "reportedUserId", uid);
    await wipeAll("support_tickets", "userId", uid);
    await wipeAll("subscriptions", "workerId", uid);
    await wipeAll("payments", "workerId", uid);
    await wipeAll("pay_links", "workerId", uid);
    await wipeAll("audit_logs", "targetId", uid);
    for (const collection of ["workers", "worker_reviews", "users", "deletion_requests"]) {
      await wipe(`${collection}/${uid}`);
    }
    for (const folder of ["workers", "held", "enquiries"]) {
      await services.accounts.deleteFolder(`${folder}/${uid}/`);
    }
    await services.accounts.deleteLogin(uid);
  }
  await wipe(`assisted_drafts/${PREPARED.phone}`);
}

const emulatorServices: FlowServices = {
  files: firebasePhotoFiles,
  accounts: firebaseAccountServices,
  async createLogin(uid, phoneNumber) {
    try {
      await getAuth().createUser({ uid, phoneNumber });
    } catch (error) {
      if ((error as { code?: string }).code === "auth/phone-number-already-exists") {
        throw new Error(
          `${phoneNumber} already belongs to an account of yours. Delete it at http://127.0.0.1:4000/auth and try again.`,
        );
      }
      throw error;
    }
  },
};

const short = (phone: string) => `${phone.slice(3, 8)} ${phone.slice(8)}`;

async function run(): Promise<void> {
  const needed = ["FIRESTORE_EMULATOR_HOST", "FIREBASE_AUTH_EMULATOR_HOST", "FIREBASE_STORAGE_EMULATOR_HOST"];
  if (needed.some((name) => !process.env[name])) {
    throw new Error("This works only on the Firebase emulator. Use: bash scripts/fill_flow.sh");
  }
  initializeApp({ projectId: process.env["GCLOUD_PROJECT"] ?? "demo-kaammitra" });
  const db = getFirestore();
  const now = new Date();
  await removeFlow(db, emulatorServices, now);
  if (process.argv[2] === "--remove") {
    console.log("The sample people and their jobs are gone.");
    return;
  }
  console.log("Creating people, photos and jobs. This takes about a minute ...");
  await addFlow(db, emulatorServices, now);
  console.log("\nDone. Sign in to the app with one of these numbers:\n");
  for (const { name, phone } of Object.values(CUSTOMERS)) {
    console.log(`  ${short(phone)}   customer   ${name}`);
  }
  for (const { name, phone } of Object.values(WORKERS)) {
    console.log(`  ${short(phone)}   worker     ${name}`);
  }
  console.log(`  ${short(PREPARED.phone)}   new        ${PREPARED.name}, profile prepared by staff`);
  console.log("\nThe login code appears in the window of scripts/dev.sh and at http://127.0.0.1:4000/auth");
}

if (require.main === module) {
  run().catch((error: unknown) => {
    console.error(String(error));
    process.exitCode = 1;
  });
}
