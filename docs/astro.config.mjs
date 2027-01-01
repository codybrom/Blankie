// @ts-check
import { readFileSync } from "node:fs";
import { defineConfig } from "astro/config";
import tailwindcss from "@tailwindcss/vite";
import sitemap from "@astrojs/sitemap";
import react from "@astrojs/react";
import markdownPages from "./src/integrations/markdown-pages.ts";
import socialImages from "./src/integrations/social-images.ts";

/**
 * A guide's `updated` date, or undefined for other pages.
 * @param {string} url
 */
function guideUpdated(url) {
  const slug = url.match(/\/guides\/([^/]+)\/$/)?.[1];
  if (!slug) return undefined;
  const guide = readFileSync(
    new URL(`./src/content/guides/${slug}.md`, import.meta.url),
    "utf8",
  );
  return guide.match(/^updated:\s*["']?(\d{4}-\d{2}-\d{2})/m)?.[1];
}

// https://astro.build/config
export default defineConfig({
  integrations: [
    sitemap({
      // Per-language translation-status pages are contributor tools, kept out
      // of search with noindex.
      filter: (page) => !/\/i18n\/[^/]+\/$/.test(page),
      // Only guides have a real modified date. Search engines stop trusting
      // lastmod when it changes on every build, so other pages leave it out.
      serialize(item) {
        item.lastmod = guideUpdated(item.url);
        return item;
      },
    }),
    react(),
    markdownPages(),
    socialImages(),
  ],
  site: "https://blankie.rest",
  output: "static",
  trailingSlash: "always",
  redirects: {
    "/features": "/",
    "/contributing":
      "https://github.com/codybrom/Blankie/tree/main?tab=contributing-ov-file#contributing-to-blankie",
    "/testflight": "https://testflight.apple.com/join/XgpBpWv8",
  },
  vite: {
    plugins: [tailwindcss()],
  },
});
