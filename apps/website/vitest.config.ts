import { join } from "node:path";
import { defineConfig } from "vitest/config";

const at = (path: string) => join(import.meta.dirname, path);

export default defineConfig({
  resolve: {
    alias: { "@": at("src"), "@shared": at("../../packages"), "@legal": at("../mobile/assets/legal") },
  },
  test: { dir: "test", environment: "jsdom", setupFiles: ["test/setup.ts"] },
});
