import { setGlobalOptions } from "firebase-functions/v2";
import { isEmulator } from "./core/callable.js";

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

if (isEmulator) {
  Object.assign(exports, require("./dev/core_check.js"));
}
