/** Permanent path of a page's social card, from its URL path. */
export function socialImagePathFor(pathname: string): string {
  const page = pathname.replace(/^\/+|\/+$/g, "");
  return `social/${page || "blankie"}.jpg`;
}

/** The og:image URL in a built page, if it has one. */
export function socialImageUrl(html: string): string | undefined {
  return html.match(/<meta property="og:image" content="([^"]+)"/)?.[1];
}
