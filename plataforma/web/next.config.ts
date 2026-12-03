import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Imagen Docker mínima: `next build` genera .next/standalone con server.js (ver web/Dockerfile).
  output: "standalone",
  cacheComponents: true,
  partialPrefetching: true,
  reactCompiler: true,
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
