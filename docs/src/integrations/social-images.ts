// Gives social cards permanent addresses. Astro puts a content hash in image
// filenames, so a changed card gets a new URL and links shared earlier lose
// their preview. After the build, each card is copied to /social/ and the pages
// point there. Pages that use the default card share /social/blankie.jpg.

import { type AstroIntegration } from "astro";
import { existsSync } from "node:fs";
import { copyFile, mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { socialImagePathFor, socialImageUrl } from "../utils/social-image";

export default function socialImages(): AstroIntegration {
  let site = "";

  return {
    name: "social-images",
    hooks: {
      "astro:config:done": ({ config }) => {
        site = (config.site ?? "").replace(/\/$/, "");
      },
      "astro:build:done": async ({ dir, pages, logger }) => {
        const inDist = (path: string) => fileURLToPath(new URL(path, dir));
        // Homepage first, so the default card is named after it.
        const paths = pages.map((p) => p.pathname).sort();
        const cards = new Map<string, string>();

        for (const pathname of paths) {
          const htmlFile = inDist(`${pathname}index.html`);
          if (!existsSync(htmlFile)) continue;
          const html = await readFile(htmlFile, "utf8");
          const hashed = socialImageUrl(html);
          if (!hashed) continue;

          let card = cards.get(hashed);
          if (!card) {
            card = socialImagePathFor(pathname);
            await mkdir(dirname(inDist(card)), { recursive: true });
            await copyFile(
              inDist(new URL(hashed).pathname.slice(1)),
              inDist(card),
            );
            cards.set(hashed, card);
          }
          await writeFile(htmlFile, html.replaceAll(hashed, `${site}/${card}`));
        }
        logger.info(`Wrote ${cards.size} social cards`);
      },
    },
  };
}
