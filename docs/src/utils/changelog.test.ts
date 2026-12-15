import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { apDate, parseChangelog, releaseLinksByVersion } from "./changelog";

const sample = `# Changelog

Intro for GitHub readers.

## [Unreleased]

## [2.2.0] - Unreleased

Not out yet.

### Added

- **Hidden** - Shouldn't show.

## [2.1.0] - 2026-10-28

Blankie 2.1 adds widgets.

### Added

- **Widgets** - Four of them.

### Fixed

- A fix.

## [1.0.0-alpha] - 2025-01-03

### Added

- Initial alpha release

[2.1.0]: https://github.com/codybrom/blankie/compare/v2.0.2...v2.1.0
[1.0.0-alpha]: https://github.com/codybrom/blankie/releases/tag/v1.0.0-alpha
`;

describe("parseChangelog", () => {
  const releases = parseChangelog(sample);

  it("keeps dated releases only, newest first", () => {
    expect(releases.map((r) => r.version)).toEqual(["2.1.0", "1.0.0-alpha"]);
  });

  it("splits a release into its intro and sections", () => {
    const [r] = releases;
    expect(r.id).toBe("v2.1.0");
    expect(r.date).toBe("2026-10-28");
    expect(r.intro).toBe("Blankie 2.1 adds widgets.");
    expect(r.sections.map((s) => s.title)).toEqual(["Added", "Fixed"]);
    expect(r.sections[1].markdown).toBe("- A fix.");
  });

  it("attaches links from the reference list and leaves them out of the body", () => {
    expect(releases[0].compareUrl).toContain("v2.0.2...v2.1.0");
    expect(releases[1].sections[0].markdown).toBe("- Initial alpha release");
  });

  it("parses the real CHANGELOG.md", () => {
    const raw = readFileSync(
      new URL("../../../CHANGELOG.md", import.meta.url),
      "utf8",
    );
    const real = parseChangelog(raw);
    expect(real.length).toBeGreaterThan(15);
    for (const r of real) {
      expect(r.date).toMatch(/^\d{4}-\d{2}-\d{2}$/);
      expect(r.intro + r.sections.map((s) => s.markdown).join("")).not.toBe("");
    }
  });
});

describe("apDate", () => {
  it("abbreviates long months and spells out short ones", () => {
    expect(apDate("2026-10-28")).toBe("Oct. 28, 2026");
    expect(apDate("2026-06-23")).toBe("June 23, 2026");
    expect(apDate("2025-09-02")).toBe("Sept. 2, 2025");
  });
});

describe("releaseLinksByVersion", () => {
  it("maps each version tag to its page and zip, skipping drafts and other releases", () => {
    const release = (tag_name: string, draft: boolean, assets: string[]) => ({
      tag_name,
      draft,
      html_url: `https://github.com/r/${tag_name}`,
      assets: assets.map((name) => ({
        name,
        browser_download_url: `https://example.com/${name}`,
      })),
    });
    const map = releaseLinksByVersion([
      release("v2.1.0", false, ["Blankie.zip"]),
      release("v2.2.0", true, ["Blankie.zip"]),
      release("press-screenshots", false, ["s.zip"]),
      release("v1.0.9", false, []),
    ]);
    expect([...map.keys()]).toEqual(["2.1.0", "1.0.9"]);
    expect(map.get("2.1.0")).toEqual({
      page: "https://github.com/r/v2.1.0",
      zip: "https://example.com/Blankie.zip",
    });
    expect(map.get("1.0.9")?.zip).toBeUndefined();
  });
});
