// The palette lives in three places, and this holds them to one (ADR-0058).
//
// `app/lib/design/tokens.dart` is the source. `extension/src/popup.css` repeats
// it as custom properties, and `extension/src/content.js` repeats a subset by
// hand, because a content script cannot read a stylesheet it does not ship into
// the page. On 11 Sep 2026 the app moved to graphite and the extension kept the
// blue-biased neutrals for a day, with nothing to say so. Now something does.
//
// Needs no build and no browser: `node extension/test/palette.cjs`.

"use strict";

const fs = require("fs");
const path = require("path");

const root = path.resolve(__dirname, "..", "..");
const read = (rel) => fs.readFileSync(path.join(root, rel), "utf8");

const dart = read("app/lib/design/tokens.dart");
const css = read("extension/src/popup.css");
const js = read("extension/src/content.js");

/** The `Palette(...)` literal for one theme, as text. */
function palette(name) {
  const start = dart.indexOf(`static const Palette ${name} = Palette(`);
  if (start < 0) throw new Error(`tokens.dart has no Palette.${name}`);
  return dart.slice(start, dart.indexOf(");", start));
}

/** One colour out of a Palette literal, as `#rrggbb`. */
function dartHex(block, key) {
  const m = block.match(new RegExp(`\\b${key}: Color\\(0x[0-9A-Fa-f]{2}([0-9A-Fa-f]{6})\\)`));
  return m ? `#${m[1].toLowerCase()}` : null;
}

const lightCss = css.slice(css.indexOf(":root {"), css.indexOf("@media (prefers-color-scheme: dark)"));
const darkCss = css.slice(css.indexOf("@media (prefers-color-scheme: dark)"));

function cssHex(block, name) {
  const m = block.match(new RegExp(`--${name}:\\s*(#[0-9a-fA-F]{6})\\b`));
  return m ? m[1].toLowerCase() : null;
}

/** Every value of `key: "#rrggbb"` in content.js, in order: dark, then light. */
function jsHexes(key) {
  return [...js.matchAll(new RegExp(`\\b${key}: "(#[0-9a-fA-F]{6})"`, "g"))].map((m) => m[1].toLowerCase());
}

// Dart field -> popup.css custom property.
const toCss = [
  ["ground", "ground"],
  ["surface", "surface"],
  ["surfaceSunk", "surface-sunk"],
  ["surfaceHover", "surface-hover"],
  ["rule", "rule"],
  ["ruleSoft", "rule-soft"],
  ["ink", "ink"],
  ["inkSoft", "ink-soft"],
  ["inkFaint", "ink-faint"],
  ["unlit", "t-unlit"],
  ["seen", "t-seen"],
  ["encoded", "t-encoded"],
  ["mastered", "t-mastered"],
  ["cooling", "t-cooling"],
  ["mastered", "t-mastered"],
];

// Dart field -> content.js key.
const toJs = [
  ["ground", "ground"],
  ["ink", "ink"],
  ["inkSoft", "soft"],
  ["inkFaint", "faint"],
  ["seen", "seen"],
  ["cooling", "cooling"],
  ["mastered", "mastered"],
];

const failures = [];
let checks = 0;

for (const [theme, block] of [["light", lightCss], ["dark", darkCss]]) {
  const source = palette(theme);
  for (const [field, prop] of toCss) {
    checks++;
    const want = dartHex(source, field);
    const got = cssHex(block, prop);
    if (!want) failures.push(`tokens.dart ${theme}.${field} is missing`);
    else if (want !== got) failures.push(`popup.css ${theme} --${prop} is ${got}, the app says ${want}`);
  }
}

for (const [field, key] of toJs) {
  const [dark, light] = jsHexes(key);
  for (const [theme, got] of [["dark", dark], ["light", light]]) {
    checks++;
    const want = dartHex(palette(theme), field);
    if (want !== got) failures.push(`content.js ${theme} ${key} is ${got}, the app says ${want}`);
  }
}

if (failures.length) {
  console.log(failures.map((f) => `FAIL ${f}`).join("\n"));
  console.log(`\n${failures.length} of ${checks} colours disagree`);
  process.exit(1);
}
console.log(`${checks} colours agree across tokens.dart, popup.css and content.js`);
console.log("\nALL PASS");
