import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // pdfkit reads its bundled font metrics from disk at runtime → keep it external
  serverExternalPackages: ["pdfkit", "nodemailer"],
  // dev only: let phones on the same Wi-Fi open the dev server by the PC's LAN address
  // (e.g. https://192.168.1.123:3100); otherwise the page loads but its scripts are blocked
  allowedDevOrigins: ["192.168.*.*", "10.*.*.*"],
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
