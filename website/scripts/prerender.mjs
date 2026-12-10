// Fills each built page with its HTML, so every page is complete before any
// JavaScript runs: for search engines, link previews, reader apps and slow
// phones. The client then takes over the same markup (`hydrateRoot`) - except
// on the home page, whose script is plain and takes over nothing (home.ts).
import { readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const { PAGES, render } = await import(new URL("../dist-ssr/entry-server.js", import.meta.url));

// The faces the first screen is set in, fetched with the page rather than
// after the stylesheet asks: without this the headline is drawn in a fallback
// face first and jumps when the real one lands.
// Since 10 Dec 2026, the app's own type: Bricolage Grotesque for the one
// sentence a section, cut to the app's setting (src/fonts/bricolage-display.woff2),
// and IBM Plex Sans 400 for everything else (@fontsource/ibm-plex-sans).
const FIRST = [/^bricolage-display-.*\.woff2$/, /^ibm-plex-sans-latin-400-normal-.*\.woff2$/];
const assets = readdirSync(`${root}dist/assets`);
const preload = FIRST.map((re) => {
  const font = assets.find((f) => re.test(f));
  if (!font) throw new Error(`no font matching ${re}`);
  return `<link rel="preload" href="/assets/${font}" as="font" type="font/woff2" crossorigin>`;
}).join("\n");

for (const file of Object.keys(PAGES)) {
  const path = `${root}dist/${file}`;
  const html = readFileSync(path, "utf8");
  if (!html.includes("<!--app-->")) throw new Error(`${file}: no <!--app--> to fill`);
  // React 18.3.1's renderToPipeableStream pads its 2048-byte chunks with NUL
  // when a multi-byte character falls on the boundary, and writes the padding
  // out. It is only padding, so drop it: a NUL makes grep call the page binary,
  // and inside an attribute it would read as U+FFFD.
  const app = (await render(file)).replaceAll("\u0000", "");
  writeFileSync(path, html.replace("</title>", `</title>\n${preload}`).replace("<!--app-->", app));
  console.log(`prerendered ${file}`);
}
rmSync(`${root}dist-ssr`, { recursive: true, force: true });
