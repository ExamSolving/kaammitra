import { getApps, initializeApp } from "firebase-admin/app";
import { expect, it } from "vitest";
import { firestore } from "../../src/core/callable.js";

it("opens the database although firebase-functions has its own app", () => {
  // The library does this before every database trigger.
  initializeApp({ projectId: "demo-kaammitra" }, "__FIREBASE_FUNCTIONS_SDK__");
  expect(() => firestore()).not.toThrow();
  expect(() => firestore()).not.toThrow();
  expect(getApps()).toHaveLength(2);
});
