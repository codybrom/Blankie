// Splits the repo-root CHANGELOG.md (Keep a Changelog format) into releases for
// /changelog/. Sections still marked Unreleased stay off the site.

export type ChangelogSection = { title: string; markdown: string };

export type ChangelogRelease = {
  version: string;
  /** Anchor id, like "v2.1.0". */
  id: string;
  /** ISO date from the heading, like "2026-10-28". */
  date: string;
  /** Link from the reference list at the bottom of the file, if any. */
  compareUrl?: string;
  /** Paragraphs between the version heading and its first section. */
  intro: string;
  sections: ChangelogSection[];
};

export function parseChangelog(raw: string): ChangelogRelease[] {
  const refs = new Map(
    [...raw.matchAll(/^\[([^\]]+)\]:\s*(\S+)\s*$/gm)].map((m) => [m[1], m[2]]),
  );
  const body = raw.replace(/^\[[^\]]+\]:\s*\S+\s*$/gm, "");

  return body
    .split(/^##\s+/m)
    .slice(1)
    .flatMap((block): ChangelogRelease[] => {
      const nl = block.indexOf("\n");
      const heading = nl === -1 ? block : block.slice(0, nl);
      const m = heading.match(/^\[([^\]]+)\]\s*-\s*(\d{4}-\d{2}-\d{2})\s*$/);
      if (!m) return [];
      const [, version, date] = m;
      const parts = block.slice(nl + 1).split(/^###\s+/m);
      return [
        {
          version,
          id: `v${version}`,
          date,
          compareUrl: refs.get(version),
          intro: parts[0].trim(),
          sections: parts.slice(1).map((s) => {
            const snl = s.indexOf("\n");
            return {
              title: s.slice(0, snl).trim(),
              markdown: s.slice(snl + 1).trim(),
            };
          }),
        },
      ];
    });
}

const AP_MONTHS = [
  "Jan.",
  "Feb.",
  "March",
  "April",
  "May",
  "June",
  "July",
  "Aug.",
  "Sept.",
  "Oct.",
  "Nov.",
  "Dec.",
];

/** AP-style date: "Oct. 28, 2026", "June 23, 2026". */
export function apDate(iso: string): string {
  const [y, mo, d] = iso.split("-").map(Number);
  return `${AP_MONTHS[mo - 1]} ${d}, ${y}`;
}

type GitHubRelease = {
  tag_name: string;
  html_url: string;
  draft: boolean;
  assets: { name: string; browser_download_url: string }[];
};

export type ReleaseLinks = { page: string; zip?: string };

/** Version ("2.1.0") to its GitHub release page and .zip, for published version tags. */
export function releaseLinksByVersion(
  releases: GitHubRelease[],
): Map<string, ReleaseLinks> {
  const out = new Map<string, ReleaseLinks>();
  for (const r of releases) {
    if (r.draft || !/^v\d/.test(r.tag_name)) continue;
    const zip = r.assets.find((a) => a.name.endsWith(".zip"));
    out.set(r.tag_name.slice(1), {
      page: r.html_url,
      zip: zip?.browser_download_url,
    });
  }
  return out;
}

/** Fetched once at build time. Without GitHub the page builds with no release links. */
export async function fetchReleaseLinks(): Promise<Map<string, ReleaseLinks>> {
  try {
    const res = await fetch(
      "https://api.github.com/repos/codybrom/blankie/releases?per_page=100",
      {
        headers: {
          Accept: "application/vnd.github+json",
          "User-Agent": "BlankieRESTwebsite",
        },
      },
    );
    if (!res.ok) {
      console.error(`Error fetching GitHub releases: ${res.statusText}`);
      return new Map();
    }
    return releaseLinksByVersion(await res.json());
  } catch (error) {
    console.error("Error fetching GitHub releases:", error);
    return new Map();
  }
}
