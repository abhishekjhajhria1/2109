// The look's guard (dec-site-plates): a plain search of the site's own
// files for the things the Plates look refuses, because Tailwind drops a
// class it does not know without a word and a page then quietly loses a
// colour. Run by `npm run build`, last; `node scripts/look-check.mjs` alone
// prints every hit.
//
// The scroll film, on hold at /film, keeps its own look and is not searched:
// src/film/, film.html, src/entries/film.js and src/content/film.ts.
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const SKIP = new Set(["src/film", "film.html", "src/entries/film.js", "src/content/film.ts", "src/content/roadmaps.gen.ts"]);

function walk(dir, out = []) {
  for (const name of readdirSync(join(root, dir))) {
    const rel = dir ? `${dir}/${name}` : name;
    if (SKIP.has(rel)) continue;
    const st = statSync(join(root, rel));
    if (st.isDirectory()) walk(rel, out);
    else if (/\.(tsx?|css|js|mjs|html)$/.test(name)) out.push(rel);
  }
  return out;
}

const files = [
  ...walk("src"),
  ...readdirSync(root).filter((f) => f.endsWith(".html") && !SKIP.has(f)),
  ...readdirSync(join(root, "investors")).filter((f) => f.endsWith(".html")).map((f) => `investors/${f}`),
];

// [why, pattern, which files]
const RULES = [
  ["the film's colour names (gold, primary, paper, ink) are gone: use foreground or a fill", /\b(?:bg|text|border|ring|fill|stroke|decoration|from|to|via|shadow|outline|divide|accent|caret)-(?:gold|primary|paper|ink)\b|var\(--(?:gold|primary|paper|ink)\b/, /\.(tsx?|css)$/],
  ["Bricolage is cut without an optical-size axis", /\bopsz\b/, /./],
  ["Bricolage is cut at weights 640-760 only: no font-normal on a headline", /\bfont-normal\b/, /\.tsx?$/],
  ["the serif and app font names are gone: font-display or font-sans", /\bfont-(?:serif|app)\b/, /./],
  ["no capitals for a label (sentence case)", /\buppercase\b/, /\.(tsx?|css)$/],
  ["no wide tracking on a label", /\btracking-(?:wide|wider|widest)\b|\btracking-\[0?\.\d+em\]/, /\.tsx?$/],
  ["Bricolage has no italic", /\bitalic\b/, /\.(tsx?|css)$/],
  ["no blur and no glass on content", /\bbackdrop-blur|backdrop-filter/, /./],
  ["depth is paper, not a shadow", /\bshadow-(?:md|lg|xl|2xl)\b/, /\.tsx?$/],
  ["white is not a token: bg-surface, or a fill", /\b(?:bg|text|border|fill|stroke)-white\b/, /\.tsx?$/],
  ["a raw colour: name a token (index.css)", /\brgba?\(|\bhsla?\((?!var\()/, /\.tsx?$/],
  ["a raw colour: name a token (index.css)", /#[0-9a-fA-F]{6}\b/, /\.tsx$/],
  ["the film's stills belong to the film", /StillPicture|film-2\/stills/, /./],
  ["nothing waits for a script to be shown: no Reveal", /<Reveal\b|import \{ Reveal \}/, /\.tsx?$/],
  ["no counting up: the number is just there", /\bCountUp\b/, /\.tsx?$/],
  ["the wheel's glide is gone (it asked for a frame sixty times a second)", /from "lenis"|lenis\/dist/, /./],
  ["only transform and opacity animate: a colour changes at once", /transition-colors|transition:[^;]*\b(color|background|border|text-decoration|fill|stroke|box-shadow|width|height|top|left)\b/, /./],
  ["the old theme colour", /#FFF7EC/i, /./],
  ["the film's words: Newsreader and ivory belong to the film", /\bNewsreader\b|\bivory\b/i, /./],
  ["no purple, violet, indigo, lavender or magenta (rule-no-purple)", /\b(?:purple|violet|indigo|lavender|magenta)\b/i, /./],
];
// A line that states the rule itself may name what it refuses.
const STATES_RULE = /rule-no-purple|no purple/i;

const hits = [];
for (const file of files) {
  if (file === "scripts/look-check.mjs") continue;
  const lines = readFileSync(join(root, file), "utf8").split("\n");
  lines.forEach((line, n) => {
    for (const [why, re, which] of RULES) {
      if (!which.test(file) || !re.test(line)) continue;
      if (why.includes("rule-no-purple") && STATES_RULE.test(line)) continue;
      hits.push(`${relative(root, join(root, file))}:${n + 1}  ${why}\n    ${line.trim().slice(0, 140)}`);
    }
  });
}

if (hits.length) {
  console.error(`look-check: ${hits.length} thing(s) the Plates look refuses\n\n${hits.join("\n")}`);
  process.exit(1);
}
console.log(`look-check: ${files.length} files, nothing the look refuses`);
