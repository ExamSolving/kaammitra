import { cleanup } from "@testing-library/react";
import { afterEach } from "vitest";

// jsdom does not open dialogs.
HTMLDialogElement.prototype.showModal = function showModal() {
  this.open = true;
};
HTMLDialogElement.prototype.close = function close() {
  this.open = false;
};
afterEach(cleanup);
