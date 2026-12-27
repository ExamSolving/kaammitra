import { cleanup } from "@testing-library/react";
import { afterEach } from "vitest";

afterEach(cleanup);

// jsdom cannot scroll. New browsers answer with a promise.
window.scrollTo = (() => Promise.resolve()) as never;
