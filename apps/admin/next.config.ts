import { join } from "node:path";
import type { NextConfig } from "next";

const config: NextConfig = {
  // Plain files for Firebase Hosting. There is no web server to run.
  output: "export",
  reactStrictMode: true,
  // The portal shares files in packages/ and the app's starter lists.
  turbopack: { root: join(import.meta.dirname, "../..") },
};

export default config;
