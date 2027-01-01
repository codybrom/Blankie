import { describe, expect, it } from "vitest";
import { socialImagePathFor, socialImageUrl } from "./social-image";

describe("socialImagePathFor", () => {
  it("names a card after its page", () => {
    expect(socialImagePathFor("guides/sleep-timer/")).toBe(
      "social/guides/sleep-timer.jpg",
    );
  });

  it("names the homepage card blankie.jpg", () => {
    expect(socialImagePathFor("")).toBe("social/blankie.jpg");
  });
});

describe("socialImageUrl", () => {
  it("finds the og:image URL", () => {
    const url = "https://blankie.rest/_astro/promo.abc.jpeg";
    expect(socialImageUrl(`<meta property="og:image" content="${url}">`)).toBe(
      url,
    );
  });

  it("returns undefined for a page without one", () => {
    expect(socialImageUrl("<head></head>")).toBeUndefined();
  });
});
