/**
 * Runs before each Astro build: extracts localization data from the app's
 * string catalogs and builds the press kit zip.
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { dirname } from "node:path";
import { globSync } from "glob";
import { zipSync } from "fflate";

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

const projectRoot = path.resolve(__dirname, "..");
const outputDir = path.join(__dirname, "public", "i18n");
// Every app target that ships translatable strings. The wildcard also picks up
// each target's InfoPlist.xcstrings.
const globsPatterns = [
  path.join(projectRoot, "Blankie", "*.xcstrings"),
  path.join(projectRoot, "BlankiePresetPreview", "*.xcstrings"),
];

// Returns { value, state } for a flat or plural localization node. Plurals use
// their "other" form, the one translators edit on the site.
function extractUnit(localization) {
  if (!localization) return null;
  if (localization.stringUnit?.value != null) {
    return {
      value: localization.stringUnit.value,
      state: localization.stringUnit.state || "translated",
    };
  }
  const plural = localization.variations?.plural;
  if (plural) {
    const category = plural.other ? "other" : Object.keys(plural)[0];
    const unit = plural[category]?.stringUnit;
    if (unit?.value != null) {
      return { value: unit.value, state: unit.state || "translated" };
    }
  }
  return null;
}

console.log(`\n✨ Prebuild: Ensuring i18n directory exists...`);
fs.mkdirSync(outputDir, { recursive: true });

console.log(`✨ Prebuild: Extracting localization data...`);
try {
  console.log(`Looking for files matching: ${globsPatterns.join(", ")}`);
  const files = globSync(globsPatterns);

  if (files.length === 0) {
    console.error(
      `❌ Prebuild: No files found matching: ${globsPatterns.join(", ")}`,
    );
    process.exit(1);
  }

  console.log(`Found ${files.length} file(s)`);

  const result = {
    metadata: {
      extractedAt: new Date().toISOString(),
      tool: "blanki18n-prebuild",
      files: files,
    },
    strings: {},
  };

  files.forEach((file) => {
    console.log(`Processing ${file}`);
    try {
      const content = fs.readFileSync(file, "utf8");
      const json = JSON.parse(content);

      if (json.strings) {
        Object.keys(json.strings).forEach((key) => {
          const item = json.strings[key];

          if (item.shouldTranslate === false) {
            return;
          }

          if (!result.strings[key]) {
            result.strings[key] = {};
          }

          // First catalog wins. `sourceFile` is excluded from locale enumeration below.
          if (!result.strings[key].sourceFile) {
            result.strings[key].sourceFile = path.relative(projectRoot, file);
          }

          if (item.comment) {
            result.strings[key].comment = item.comment;
          }

          const enUnit = extractUnit(item.localizations?.en);
          if (enUnit) {
            result.strings[key].en = enUnit;
          }

          if (item.localizations) {
            Object.keys(item.localizations).forEach((locale) => {
              if (locale === "en") return;
              const unit = extractUnit(item.localizations[locale]);
              if (unit) {
                result.strings[key][locale] = unit;
              }
            });
          }
        });
      }
    } catch (error) {
      console.error(`Error processing ${file}: ${error.message}`);
    }
  });

  // Create source.json with only English strings and comments
  const sourceJson = {
    metadata: {
      extractedAt: result.metadata.extractedAt,
      language: "en",
      sourceFiles: result.metadata.files,
    },
    strings: {},
  };

  Object.keys(result.strings).forEach((key) => {
    if (result.strings[key].en) {
      sourceJson.strings[key] = {
        value: result.strings[key].en.value,
        comment: result.strings[key].comment || "",
        sourceFile: result.strings[key].sourceFile || "",
      };
    }
  });

  fs.writeFileSync(
    path.join(outputDir, "source.json"),
    JSON.stringify(sourceJson, null, 2),
  );
  console.log(`Created source.json with English strings and comments`);

  const languages = new Set(["en"]);
  Object.keys(result.strings).forEach((key) => {
    Object.keys(result.strings[key]).forEach((lang) => {
      if (lang !== "comment" && lang !== "context" && lang !== "sourceFile") {
        languages.add(lang);
      }
    });
  });

  console.log(
    `Found ${languages.size} languages: ${Array.from(languages).join(", ")}`,
  );

  // Create per-language files
  languages.forEach((lang) => {
    if (lang === "en") return; // Skip English as it's the source language

    const langData = {
      metadata: {
        language: lang,
        extractedAt: result.metadata.extractedAt,
        sourceFiles: result.metadata.files,
      },
      statistics: {},
      strings: {},
    };

    let totalStrings = 0;
    let translatedStrings = 0;
    let needsReviewStrings = 0;

    let needsTranslationStrings = 0;

    Object.keys(result.strings).forEach((key) => {
      if (result.strings[key].en) {
        totalStrings++;

        if (result.strings[key][lang]) {
          langData.strings[key] = {
            source: result.strings[key].en.value,
            target: result.strings[key][lang].value,
            state: result.strings[key][lang].state || "translated",
            comment: result.strings[key].comment || "",
            sourceFile: result.strings[key].sourceFile || "",
          };

          if (result.strings[key][lang].state === "needs_review") {
            needsReviewStrings++;
          } else if (result.strings[key][lang].state === "translated") {
            translatedStrings++;
          } else if (
            result.strings[key][lang].state === "needs_translation" ||
            result.strings[key][lang].value === ""
          ) {
            needsTranslationStrings++;
          }
        } else {
          langData.strings[key] = {
            source: result.strings[key].en.value,
            target: "",
            state: "needs_translation",
            comment: result.strings[key].comment || "",
            sourceFile: result.strings[key].sourceFile || "",
          };
          needsTranslationStrings++;
        }
      }
    });

    langData.statistics = {
      totalStrings,
      translatedStrings,
      needsReviewStrings,
      needsTranslationStrings,
      translationPercentage: totalStrings
        ? Math.round((translatedStrings / totalStrings) * 100)
        : 0,
      needsReviewPercentage: totalStrings
        ? Math.round((needsReviewStrings / totalStrings) * 100)
        : 0,
      needsTranslationPercentage: totalStrings
        ? Math.round((needsTranslationStrings / totalStrings) * 100)
        : 0,
    };

    const langFileName = `${lang}.json`;
    fs.writeFileSync(
      path.join(outputDir, langFileName),
      JSON.stringify(langData, null, 2),
    );
    console.log(
      `Created language file: ${langFileName} (${langData.statistics.translationPercentage}% translated, ${langData.statistics.needsReviewPercentage}% needs review)`,
    );
  });

  console.log(`\n✨ Prebuild: Generating CSV files...`);

  const sourceCSV = convertSourceToCSV(sourceJson);
  fs.writeFileSync(path.join(outputDir, "source.csv"), sourceCSV);
  console.log(`Created source.csv template`);

  languages.forEach((lang) => {
    if (lang === "en") return; // Skip English as it's the source language

    const langJsonPath = path.join(outputDir, `${lang}.json`);
    const langData = JSON.parse(fs.readFileSync(langJsonPath, "utf8"));

    const csvContent = convertTranslationToCSV(langData.strings);

    const csvFileName = `${lang}.csv`;
    fs.writeFileSync(path.join(outputDir, csvFileName), csvContent);
    console.log(`Created language CSV file: ${csvFileName}`);
  });

  // Create a language index file with translation statistics
  const langIndex = {
    metadata: {
      extractedAt: result.metadata.extractedAt,
      languages: Array.from(languages).sort(),
    },
    statistics: {},
  };

  Array.from(languages).forEach((lang) => {
    if (lang === "en") return; // Skip English as it's the source language

    let totalStrings = 0;
    let translatedStrings = 0;
    let needsReviewStrings = 0;
    let needsTranslationStrings = 0;

    Object.keys(result.strings).forEach((key) => {
      if (result.strings[key].en) {
        totalStrings++;

        if (result.strings[key][lang]) {
          if (result.strings[key][lang].state === "needs_review") {
            needsReviewStrings++;
          } else if (result.strings[key][lang].state === "translated") {
            translatedStrings++;
          } else if (
            result.strings[key][lang].state === "needs_translation" ||
            result.strings[key][lang].value === ""
          ) {
            needsTranslationStrings++;
          }
        } else {
          needsTranslationStrings++;
        }
      }
    });

    langIndex.statistics[lang] = {
      totalStrings,
      translatedStrings,
      needsReviewStrings,
      needsTranslationStrings,
      translationPercentage: totalStrings
        ? Math.round((translatedStrings / totalStrings) * 100)
        : 0,
      needsReviewPercentage: totalStrings
        ? Math.round((needsReviewStrings / totalStrings) * 100)
        : 0,
      needsTranslationPercentage: totalStrings
        ? Math.round((needsTranslationStrings / totalStrings) * 100)
        : 0,
    };
  });

  fs.writeFileSync(
    path.join(outputDir, "languages.json"),
    JSON.stringify(langIndex, null, 2),
  );

  console.log("\n✨ Prebuild: Translation Progress Summary:");
  console.log("============================");
  Object.keys(langIndex.statistics)
    .sort()
    .forEach((lang) => {
      const stats = langIndex.statistics[lang];
      console.log(
        `${lang}: ${stats.translationPercentage}% translated, ${stats.needsReviewPercentage}% needs review, ${stats.needsTranslationPercentage}% needs translation ` +
          `(${stats.translatedStrings}/${stats.totalStrings} translated, ${stats.needsReviewStrings}/${stats.totalStrings} needs review, ${stats.needsTranslationStrings}/${stats.totalStrings} needs translation)`,
      );
    });
  console.log("============================");

  const generatedFiles = fs.readdirSync(outputDir);
  console.log(
    `✨ Prebuild: Generated ${generatedFiles.length} localization files\n`,
  );
} catch (error) {
  console.error(
    `❌ Prebuild: Localization extraction failed: ${error.message}`,
  );
  process.exit(1);
}

export function convertTranslationToCSV(strings) {
  // CSV headers
  let csv = "key,source,target,state,comment\n";

  // Add each string as a row
  Object.entries(strings).forEach(([key, item]) => {
    const escapedKey = escapeCSVField(key);
    const escapedSource = escapeCSVField(item.source || "");
    const escapedTarget = escapeCSVField(item.target || "");
    const escapedState = escapeCSVField(item.state || "needs_translation");
    const escapedComment = escapeCSVField(item.comment || "");

    // Add row
    csv += `${escapedKey},${escapedSource},${escapedTarget},${escapedState},${escapedComment}\n`;
  });

  return csv;
}

export function convertSourceToCSV(sourceData) {
  // CSV headers
  let csv = "key,source,target,state,comment\n";

  // Add each string as a row
  Object.entries(sourceData.strings).forEach(([key, item]) => {
    const escapedKey = escapeCSVField(key);
    const escapedSource = escapeCSVField(item.value || "");
    const escapedTarget = escapeCSVField("");
    const escapedState = escapeCSVField("needs_translation");
    const escapedComment = escapeCSVField(item.comment || "");

    // Add row
    csv += `${escapedKey},${escapedSource},${escapedTarget},${escapedState},${escapedComment}\n`;
  });

  return csv;
}

function escapeCSVField(field) {
  if (!field) return '""';

  const needsQuotes = /[,\r\n"]/g.test(field);

  if (needsQuotes) {
    const escaped = field.replace(/"/g, '""');
    return `"${escaped}"`;
  }

  return `"${field}"`; // Always wrap in quotes for consistency
}

// Press kit "Download all" zip. public/ is gitignored, so it's rebuilt every build.
try {
  const assetsDir = path.join(__dirname, "src", "assets");
  const publicDir = path.join(__dirname, "public");
  const pressFiles = [
    "icon.png",
    "press/blankie-2-1-widgets-duo.jpg",
    "press/blankie-developer-headshot.jpg",
    "promo.jpg",
    "hero-devices.png",
    "mac-mockup.png",
    "ipad-mockup.png",
    "iphone-mockup-1.png",
    "iphone-mockup-2.png",
    "carplay-dash.png",
    "guides/blankie-iphone-duo/closed.png",
    "guides/blankie-iphone-duo/open-flat.png",
    "guides/blankie-iphone-duo/book.png",
    "guides/blankie-iphone-duo/tent.png",
    "guides/blankie-iphone-duo/seated.png",
    "guides/blankie-homeview/homeview-hero.png",
    "guides/blankie-homeview/homeview-presets.png",
    "guides/blankie-homeview/homeview-menu.png",
    "guides/blankie-homeview/homeview-now-playing.png",
    "guides/blankie-homeview/homeview-quick-mix.png",
    "press/blankie-2-2-kaleidoscope.mp4",
    "press/kaleidoscopes/kaleidoscopes-devices.mp4",
    "press/kaleidoscopes/iphone-radiance.png",
    "press/kaleidoscopes/iphone-radiance-controls-hidden.png",
    "press/kaleidoscopes/ipad-radiance.png",
    "press/kaleidoscopes/duo-radiance-open.png",
    "press/kaleidoscopes/mac-radiance.png",
    "press/kaleidoscopes/mac-radiance-full-screen.png",
  ];
  // The App Store screenshots, by device in page order.
  for (const device of ["iphone", "ipad", "duo", "mac"]) {
    const shots = fs
      .readdirSync(assetsDir)
      .filter((f) => f.startsWith(`${device}-store-`) && f.endsWith(".jpg"))
      .sort(
        (a, b) => parseInt(a.match(/\d+/), 10) - parseInt(b.match(/\d+/), 10),
      );
    pressFiles.push(...shots);
  }
  const present = pressFiles.filter((f) =>
    fs.existsSync(path.join(assetsDir, f)),
  );
  if (present.length) {
    fs.mkdirSync(publicDir, { recursive: true });
    const zipPath = path.join(publicDir, "blankie-press-kit.zip");
    // Each file gets a unique flat name (guides/blankie-iphone-duo/book.png
    // becomes blankie-iphone-duo-book.png) so same-named guide shots can't
    // collide. Built in Node so it doesn't depend on a system zip command,
    // which the Cloudflare build image doesn't have.
    const entries = Object.fromEntries(
      present.map((f) => [
        f.replace(/^guides\//, "").replaceAll("/", "-"),
        new Uint8Array(fs.readFileSync(path.join(assetsDir, f))),
      ]),
    );
    fs.writeFileSync(zipPath, zipSync(entries));
    console.log(
      `\n✨ Prebuild: Wrote press kit zip (${present.length} files) -> public/blankie-press-kit.zip`,
    );
  }
} catch (err) {
  console.warn(`⚠️  Prebuild: Skipped press kit zip (${err.message})`);
}
