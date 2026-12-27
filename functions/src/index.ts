import { setGlobalOptions } from "firebase-functions/v2";
import { isEmulator } from "./core/callable.js";
import { PAYMENTS_ARE_LIVE } from "./payments/mode.js";

// maxInstances also limits the bill if something goes wrong.
setGlobalOptions({
  region: "asia-south1",
  maxInstances: 10,
  memory: "256MiB",
  timeoutSeconds: 30,
});

// M03: login and consent
export { bootstrapUser, recordConsent } from "./users/profile.js";

// M04: services and localities. The admin portal calls them from M05.
export { upsertService, upsertServiceArea } from "./catalogue/catalogue.js";

// M05: staff access and settings
export { manageStaff, startStaffSession } from "./staff/manage_staff.js";
export { updateAppConfig } from "./config/update_app_config.js";

// M07: worker registration and profile
export { saveWorkerProfile } from "./workers/save_worker_profile.js";
export { submitWorkerProfile } from "./workers/submit_worker_profile.js";
export { setWorkerAvailability } from "./workers/set_worker_availability.js";
export { deleteWorkerPhoto, saveWorkerPhoto } from "./workers/worker_photos.js";

// M08: checking, suspension and prepared profiles
export { reviewWorkerApplication } from "./workers/review_worker_application.js";
export { setWorkerAccountStatus } from "./workers/set_worker_account_status.js";
export { requestReinstatement } from "./workers/request_reinstatement.js";
export { claimAssistedDraft, createAssistedDraft } from "./workers/assisted_drafts.js";

// M09: search and contact
export { getWorkerContact } from "./workers/get_worker_contact.js";
export {
  refreshRankScores,
  syncAfterAreaChange,
  syncWorkerListing,
} from "./workers/listing_triggers.js";

// M10: push messages
export { sendPush } from "./core/push_trigger.js";

// M11: enquiries
export { createEnquiry } from "./jobs/create_enquiry.js";
export { cancelEnquiry, respondToEnquiry } from "./jobs/answer_enquiry.js";
export { saveEnquiryPhoto } from "./jobs/enquiry_photos.js";
export { deleteOldEnquiryPhotos, expireEnquiries } from "./jobs/enquiry_jobs.js";

// M12: bookings
export { cancelBooking, updateBookingStatus } from "./jobs/change_booking.js";
export { autoCompleteBookings, checkOpenBookings } from "./jobs/booking_jobs.js";

// M13: reviews
export { submitReview } from "./reviews/submit_review.js";
export { replyToReview } from "./reviews/reply_to_review.js";
export { moderateReview } from "./reviews/moderate_review.js";

// M14: reports, blocks, support and account deletion
export { createReport } from "./support/create_report.js";
export { resolveReport } from "./support/resolve_report.js";
export { blockUser } from "./support/blocks.js";
export { answerSupportTicket, saveSupportTicket } from "./support/support_tickets.js";
export {
  finishAccountDeletion,
  processAccountDeletions,
  requestAccountDeletion,
} from "./accounts/account_deletion.js";

// M15: daily work of the team
export { liftBlocks, setUserAccountStatus } from "./operations/account_status.js";
export { resolveBookingDispute } from "./operations/resolve_dispute.js";
export { noteFollowUp } from "./operations/follow_up.js";
export { deliverNews, sendBroadcast } from "./operations/broadcasts.js";
export { aggregateDailyStats, exportReport, refreshStats } from "./operations/daily_stats.js";

// M16: nightly check
export { checkRatings } from "./reviews/check_ratings.js";

// M17: plans and what they allow
export { upsertPlan } from "./plans/upsert_plan.js";
export { switchPlans } from "./plans/switch_plans.js";
export { grantPlan } from "./plans/grant_plan.js";
export { runSubscriptionLifecycle } from "./plans/plan_jobs.js";

// M18 and M19: payments. Only on this computer until payments/mode.ts is changed.
if (isEmulator || PAYMENTS_ARE_LIVE) {
  Object.assign(exports, require("./payments/index.js"));
}

if (isEmulator) {
  Object.assign(exports, require("./dev/core_check.js"));
}
