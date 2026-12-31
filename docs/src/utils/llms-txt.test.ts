import { readdirSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

// Checks public/llms.txt against the llms.txt format (https://llmstxt.org).
const llms = readFileSync(
  new URL("../../public/llms.txt", import.meta.url),
  "utf8",
);
const lines = llms.split("\n");

describe("llms.txt", () => {
  it("opens with a single H1 followed by a blockquote summary", () => {
    expect(lines[0]).toBe("# Blankie");
    expect(lines.filter((l) => l.startsWith("# "))).toHaveLength(1);
    expect(lines[2]?.startsWith("> ")).toBe(true);
  });

  it("tells agents when Blankie is and isn't a fit", () => {
    expect(llms).toContain("## When to use Blankie");
    expect(llms).toContain("isn't the right answer for");
  });

  it("uses absolute https links in every link list", () => {
    const links = [...llms.matchAll(/\]\(([^)]+)\)/g)].map((m) => m[1]);
    expect(links.length).toBeGreaterThan(10);
    for (const link of links) expect(link).toMatch(/^https:\/\//);
  });

  it("links the About and Contact pages", () => {
    expect(llms).toContain("https://blankie.rest/about/");
    expect(llms).toContain("https://blankie.rest/contact/");
  });

  it("links every guide", () => {
    const guides = readdirSync(
      new URL("../content/guides/", import.meta.url),
    ).map((file) => file.replace(/\.mdx?$/, ""));
    expect(guides.length).toBeGreaterThan(20);
    for (const slug of guides)
      expect(llms).toContain(`https://blankie.rest/guides/${slug}/`);
  });

  it("labels each guide with its title or the start of it", () => {
    for (const [, label, slug] of llms.matchAll(
      /^- \[([^\]]+)\]\(https:\/\/blankie\.rest\/guides\/([^/)]+)\/\)/gm,
    )) {
      const guide = readFileSync(
        new URL(`../content/guides/${slug}.md`, import.meta.url),
        "utf8",
      );
      const title = guide.match(/^title: "(.+)"$/m)?.[1];
      expect(title?.startsWith(label), `${slug}: "${label}"`).toBe(true);
    }
  });

  it("links every public page", () => {
    // Left out on purpose: the error page and the Blankie Friday promo.
    const unlisted = ["404", "blankie-friday"];
    const pages = readdirSync(new URL("../pages/", import.meta.url), {
      recursive: true,
      encoding: "utf8",
    })
      .filter((file) => file.endsWith(".astro") && !file.includes("["))
      .map((file) => file.replace(/\.astro$/, "").replace(/(^|\/)index$/, ""))
      .filter((page) => !unlisted.includes(page));
    expect(pages.length).toBeGreaterThan(10);
    for (const page of pages)
      expect(llms).toContain(
        `](https://blankie.rest/${page ? `${page}/` : ""})`,
      );
  });

  it("has no em dashes or semicolons", () => {
    expect(llms).not.toMatch(/[—–;]/);
  });
});
