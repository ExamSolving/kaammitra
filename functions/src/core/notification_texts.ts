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
} as const satisfies Record<string, { en: Text; hi: Text }>;

export type NotificationType = keyof typeof NOTIFICATION_TEXTS;
