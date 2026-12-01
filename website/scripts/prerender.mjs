// Fills each built page with its HTML, so every page is complete before any
// JavaScript runs: for search engines, link previews, reader apps and slow
// phones. The client then takes over the same markup (`hydrateRoot`).
import { readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const { PAGES, render } = await import(new URL("../dist-ssr/entry-server.js", import.meta.url));

// The faces the first screen is set in, fetched with the page rather than
// after the stylesheet asks: without this the headline is drawn in a fallback
// face first and jumps when the real one lands. The investor note keeps
// Newsreader and Geist; every other page is in the home page's world since
// 1 Dec 2026, set in Instrument Sans.
const assets = readdirSync(`${root}dist/assets`);
function preloads(list) {
  return list.map((re) => {
    const font = assets.find((f) => re.test(f));
    if (!font) throw new Error(`no font matching ${re}`);
    return `<link rel="preload" href="/assets/${font}" as="font" type="font/woff2" crossorigin>`;
  }).join("\n");
}
const NOTE = preloads([/^newsreader-display-.*\.woff2$/, /^geist-latin-wght-normal-.*\.woff2$/]);
const SKY = preloads([/^instrument-sans-latin-wdth-normal-.*\.woff2$/]);

for (const file of Object.keys(PAGES)) {
  const path = `${root}dist/${file}`;
  const html = readFileSync(path, "utf8");
  if (!html.includes("<!--app-->")) throw new Error(`${file}: no <!--app--> to fill`);
  writeFileSync(path, html.replace("</title>", `</title>\n${file.startsWith("investors/") ? NOTE : SKY}`).replace("<!--app-->", await render(file)));
  console.log(`prerendered ${file}`);
}
rmSync(`${root}dist-ssr`, { recursive: true, force: true });
