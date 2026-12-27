import { join } from "node:path";
import type { NextConfig } from "next";

const config: NextConfig = {
  // Plain files for Firebase Hosting. There is no web server to run.
  output: "export",
  reactStrictMode: true,
  // The site shares files in packages/ and the legal texts of the app.
  turbopack: { root: join(import.meta.dirname, "../..") },
};

export default config;
