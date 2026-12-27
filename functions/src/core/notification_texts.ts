interface Text {
  title: string;
  body: string;
}

/**
 * Every message to a person, in both languages. They can appear on a locked
 * phone, so they never hold names, numbers or reasons; the app shows those.
 */
export const NOTIFICATION_TEXTS = {
  worker_approved: {
    en: { title: "Your profile is approved", body: "Customers can find you now. Keep your availability up to date." },
    hi: { title: "आपकी प्रोफ़ाइल मंज़ूर हो गई", body: "अब ग्राहक आपको ढूँढ सकते हैं। अपनी उपलब्धता सही रखें।" },
  },
  worker_changes_requested: {
    en: { title: "Please correct something", body: "Your profile needs a small change. Open it to see what." },
    hi: { title: "कुछ सुधार चाहिए", body: "आपकी प्रोफ़ाइल में एक छोटा बदलाव चाहिए। देखने के लिए खोलें।" },
  },
  worker_rejected: {
    en: { title: "Your profile was not approved", body: "Open your profile to see why and what you can do." },
    hi: { title: "आपकी प्रोफ़ाइल मंज़ूर नहीं हुई", body: "कारण और आगे क्या करना है, यह प्रोफ़ाइल में देखें।" },
  },
  worker_changes_approved: {
    en: { title: "Your change is live", body: "Customers now see your new details." },
    hi: { title: "आपका बदलाव लागू हो गया", body: "ग्राहकों को अब आपकी नई जानकारी दिख रही है।" },
  },
  worker_changes_refused: {
    en: { title: "Your change was not accepted", body: "Customers still see the earlier version. Open your profile to see why." },
    hi: { title: "आपका बदलाव मंज़ूर नहीं हुआ", body: "ग्राहकों को पुरानी जानकारी दिख रही है। कारण प्रोफ़ाइल में देखें।" },
  },
  worker_suspended: {
    en: { title: "Your profile is on hold", body: "Customers cannot see you for now. Open your profile to see why." },
    hi: { title: "आपकी प्रोफ़ाइल रोकी गई है", body: "ग्राहक अभी आपको नहीं देख सकते। कारण प्रोफ़ाइल में देखें।" },
  },
  worker_banned: {
    en: { title: "Your profile was closed", body: "Open your profile to see why and how to ask for a new check." },
    hi: { title: "आपकी प्रोफ़ाइल बंद कर दी गई है", body: "कारण और दोबारा जाँच की माँग प्रोफ़ाइल में देखें।" },
  },
  worker_reinstated: {
    en: { title: "Your profile is back", body: "Your account works again. Check your availability." },
    hi: { title: "आपकी प्रोफ़ाइल फिर चालू है", body: "आपका खाता फिर काम कर रहा है। अपनी उपलब्धता देख लें।" },
  },
  worker_appeal_refused: {
    en: { title: "We checked your request", body: "The decision stays. Open your profile for details." },
    hi: { title: "हमने आपकी माँग जाँच ली", body: "फ़ैसला वही रहेगा। जानकारी प्रोफ़ाइल में देखें।" },
  },
  plan_started: {
    en: { title: "Your plan is active", body: "Open it to see what it includes and how long it lasts." },
    hi: { title: "आपका प्लान चालू है", body: "इसमें क्या मिलता है और कब तक चलेगा, यह देखने के लिए खोलें।" },
  },
  plan_next: {
    en: { title: "Your next plan is booked", body: "It starts by itself when your current plan ends." },
    hi: { title: "आपका अगला प्लान तय हो गया", body: "अभी का प्लान ख़त्म होते ही यह अपने आप शुरू होगा।" },
  },
  plan_ending: {
    en: { title: "Your plan ends soon", body: "Open it to see the last day." },
    hi: { title: "आपका प्लान जल्द ख़त्म होगा", body: "आख़िरी दिन देखने के लिए खोलें।" },
  },
  plan_ending_tomorrow: {
    en: { title: "Your plan ends within a day", body: "After that you still get and accept work." },
    hi: { title: "आपका प्लान एक दिन में ख़त्म होगा", body: "उसके बाद भी आपको काम मिलता रहेगा।" },
  },
  plan_grace: {
    en: { title: "Your plan has ended", body: "For three more days nothing changes. Open it for details." },
    hi: { title: "आपका प्लान पूरा हो गया", body: "तीन दिन और कुछ नहीं बदलेगा। जानकारी के लिए खोलें।" },
  },
  refund_started: {
    en: { title: "Your money is on its way back", body: "It returns the way you paid. The bank can need some days." },
    hi: { title: "आपका पैसा वापस आ रहा है", body: "जैसे दिया था वैसे ही लौटेगा। बैंक को कुछ दिन लग सकते हैं।" },
  },
  plan_ended: {
    en: { title: "Your plan has ended", body: "You can still get and accept work. Open it to see what has changed." },
    hi: { title: "आपका प्लान पूरा हो गया", body: "आपको काम मिलता रहेगा। क्या बदला है, यह देखने के लिए खोलें।" },
  },
  enquiry_received: {
    en: { title: "New job request", body: "Open it and answer soon, so the customer does not wait." },
    hi: { title: "काम का नया अनुरोध", body: "खोलकर जल्दी जवाब दें, ताकि ग्राहक को इंतज़ार न करना पड़े।" },
  },
  enquiry_urgent: {
    en: { title: "Urgent job request", body: "A customer needs help quickly. Open it and answer now." },
    hi: { title: "ज़रूरी काम का अनुरोध", body: "ग्राहक को जल्दी मदद चाहिए। खोलकर अभी जवाब दें।" },
  },
  enquiry_accepted: {
    en: { title: "Your request was accepted", body: "Open it to call the worker and agree on the details." },
    hi: { title: "आपका अनुरोध मान लिया गया", body: "कारीगर से बात करके बाक़ी बातें तय करने के लिए खोलें।" },
  },
  enquiry_declined: {
    en: { title: "The worker cannot come", body: "Open it to find another worker." },
    hi: { title: "कारीगर नहीं आ सकते", body: "दूसरा कारीगर ढूँढने के लिए खोलें।" },
  },
  enquiry_expired: {
    en: { title: "No answer in time", body: "The worker did not reply. Open it to find another one." },
    hi: { title: "समय पर जवाब नहीं मिला", body: "कारीगर ने जवाब नहीं दिया। दूसरा कारीगर ढूँढने के लिए खोलें।" },
  },
  enquiry_missed: {
    en: { title: "You missed a job request", body: "Quick answers bring you more work." },
    hi: { title: "काम का एक अनुरोध छूट गया", body: "जल्दी जवाब देने से ज़्यादा काम मिलता है।" },
  },
  enquiry_cancelled: {
    en: { title: "A job request was cancelled", body: "The customer does not need an answer any more." },
    hi: { title: "काम का अनुरोध रद्द हुआ", body: "ग्राहक को अब जवाब की ज़रूरत नहीं है।" },
  },
  booking_started: {
    en: { title: "The work has begun", body: "The worker says that the work has started." },
    hi: { title: "काम शुरू हो गया", body: "कारीगर ने बताया है कि काम शुरू हो गया है।" },
  },
  booking_done: {
    en: { title: "Is the work done?", body: "Please confirm it, or tell us if something is wrong." },
    hi: { title: "क्या काम पूरा हो गया?", body: "पुष्टि करें, या कोई दिक़्क़त हो तो बताएँ।" },
  },
  booking_completed: {
    en: { title: "The work is completed", body: "Thank you for using KaamMitra." },
    hi: { title: "काम पूरा हुआ", body: "KaamMitra इस्तेमाल करने के लिए धन्यवाद।" },
  },
  booking_disputed: {
    en: { title: "The customer reports a problem", body: "Open the job and call the customer to settle it." },
    hi: { title: "ग्राहक ने दिक़्क़त बताई है", body: "काम खोलें और ग्राहक से बात करके सुलझाएँ।" },
  },
  booking_time_proposed: {
    en: { title: "Another time is suggested", body: "Open the job to accept it or keep the old time." },
    hi: { title: "दूसरे समय का सुझाव आया है", body: "मानने या पुराना समय रखने के लिए काम खोलें।" },
  },
  booking_time_accepted: {
    en: { title: "The new time is agreed", body: "Open the job to see it." },
    hi: { title: "नया समय तय हो गया", body: "देखने के लिए काम खोलें।" },
  },
  booking_time_refused: {
    en: { title: "The old time stays", body: "The new time does not suit the other person." },
    hi: { title: "पुराना समय ही रहेगा", body: "नया समय दूसरे व्यक्ति के लिए ठीक नहीं है।" },
  },
  booking_cancelled: {
    en: { title: "A job was cancelled", body: "Open it to see why." },
    hi: { title: "एक काम रद्द हुआ", body: "कारण देखने के लिए खोलें।" },
  },
  booking_no_show: {
    en: { title: "A job was closed", body: "The other person says that you were not there." },
    hi: { title: "एक काम बंद किया गया", body: "दूसरे व्यक्ति ने बताया कि आप वहाँ नहीं थे।" },
  },
  booking_decided: {
    en: { title: "Our team has decided", body: "Open the job to see how the complaint ended." },
    hi: { title: "हमारी टीम ने फ़ैसला किया है", body: "शिकायत का नतीजा देखने के लिए काम खोलें।" },
  },
  booking_reminder: {
    en: { title: "How did the work go?", body: "Open the job and mark it as started or done." },
    hi: { title: "काम कैसा रहा?", body: "काम खोलकर बताएँ कि वह शुरू हुआ या पूरा हो गया।" },
  },
  review_received: {
    en: { title: "You have a new review", body: "Open it to read it and to answer once." },
    hi: { title: "आपको नई रेटिंग मिली है", body: "पढ़ने और एक बार जवाब देने के लिए खोलें।" },
  },
  review_answered: {
    en: { title: "The worker answered your review", body: "Open the job to read the answer." },
    hi: { title: "कारीगर ने आपकी राय का जवाब दिया", body: "जवाब पढ़ने के लिए काम खोलें।" },
  },
  review_removed: {
    en: { title: "Your review was removed", body: "Open the job to see why." },
    hi: { title: "आपकी राय हटा दी गई", body: "कारण देखने के लिए काम खोलें।" },
  },
  reply_removed: {
    en: { title: "Your answer was removed", body: "It did not follow our rules for reviews." },
    hi: { title: "आपका जवाब हटा दिया गया", body: "वह राय के हमारे नियमों के अनुसार नहीं था।" },
  },
  report_closed: {
    en: { title: "We looked at your report", body: "Thank you. You help to keep KaamMitra safe for everybody." },
    hi: { title: "हमने आपकी शिकायत देख ली है", body: "धन्यवाद। आपकी मदद से KaamMitra सबके लिए सुरक्षित रहता है।" },
  },
  support_answered: {
    en: { title: "Our team has answered", body: "Open your question to read the answer." },
    hi: { title: "हमारी टीम ने जवाब दिया है", body: "जवाब पढ़ने के लिए अपना सवाल खोलें।" },
  },
  deletion_requested: {
    en: { title: "Your account will be deleted", body: "Open this if it was not you, or if you want to keep your account." },
    hi: { title: "आपका खाता हटाया जाएगा", body: "अगर यह आपने नहीं किया या खाता रखना चाहते हैं, तो इसे खोलें।" },
  },
  deletion_waiting: {
    en: { title: "Your account is not deleted yet", body: "Please finish or cancel your open jobs first." },
    hi: { title: "आपका खाता अभी हटा नहीं है", body: "पहले अपने बाक़ी काम पूरे करें या रद्द करें।" },
  },
} as const satisfies Record<string, { en: Text; hi: Text }>;

export type NotificationType = keyof typeof NOTIFICATION_TEXTS;
