// Draws the Saekhi mark, for all three surfaces that need it.
//
//   node tools/make-logo.cjs
//
// Generated rather than committed as opaque binaries, for the reason
// `extension/test/preview.cjs` generates the design gallery and the icon
// generator before this one said out loud: **a PNG nobody can regenerate is a
// PNG nobody dares change.** The whole mark is a few dozen numbers and they are
// all in this file.
//
// One generator owns every surface, because three launcher icons that are
// meant to be the same mark and are produced by different code is exactly how
// they drift.
//
// ## The mark (ADR-0144)
//
// **A calligraphic S**: one stroke, thin at its ends and full through its
// bowls, the way a broad nib lays an S down. The owner chose it on 28 Oct 2026
// from four minimal marks, after asking for something "minimal elegant that
// matches the future looks of our app" - ink on warm paper, a single stroke,
// nothing in it a costume. It replaced the kabuto of ADR-0105, which belonged
// to the name Nogging.
//
// Ink and paper are not new colours: they are `ink` and `ground`, lifted from
// `app/lib/design/tokens.dart` (the calm look, ADR-0118), so the icon is this
// app seen from very far away rather than a fourth opinion about what it looks
// like. Ink on paper also keeps the one rule the palette has: in this product
// colour means a learning temperature, and an icon has no temperature.
//
// ## Two renderings, deliberately
//
//   - **iOS** gets paper edge to edge with the mark in the middle, and **no
//     alpha channel at all** (PNG colour type 2). An app icon with an alpha
//     channel is rejected at submission, and the rejection arrives weeks after
//     the icon looked fine on the simulator.
//   - **Android and the extension** get a paper tile on transparency, because
//     both are composited onto a surface this file does not choose - a
//     launcher wallpaper, a browser toolbar in either theme - and ink alone
//     would vanish on a dark one.
//
// No dependencies: `zlib` is in Node's standard library and a PNG is a container
// around a deflate stream. Nothing here is clever, it is the spec written out.

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const ROOT = path.join(__dirname, "..");

// From `app/lib/design/tokens.dart`, light theme (ADR-0118's warm paper).
const INK = [0x1f, 0x23, 0x28]; // ink
const PAPER = [0xfa, 0xf8, 0xf4]; // ground

// ---- PNG ----

/** CRC-32, as the PNG spec defines it. */
const CRC_TABLE = (() => {
  const table = new Int32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c;
  }
  return table;
})();

function crc32(buffer) {
  let c = -1;
  for (const byte of buffer) c = CRC_TABLE[(c ^ byte) & 0xff] ^ (c >>> 8);
  return (c ^ -1) >>> 0;
}

/** One PNG chunk: length, type, payload, checksum. */
function chunk(type, payload) {
  const length = Buffer.alloc(4);
  length.writeUInt32BE(payload.length);

  const body = Buffer.concat([Buffer.from(type, "ascii"), payload]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));

  return Buffer.concat([length, body, crc]);
}

/**
 * Packs a pixel function into a square PNG.
 *
 * `at(x, y)` answers `[r, g, b, a]` with a in 0..1. When `alpha` is false the
 * alpha is composited onto `PAPER` and dropped from the file entirely, which is
 * what iOS requires.
 */
function png(size, alpha, at) {
  return encode(size, size, alpha, at);
}

/** The same, any width by any height: the website's share image is 1200x630. */
function encode(width, height, alpha, at) {
  const channels = alpha ? 4 : 3;
  // One byte of filter (0 = none) per scanline, then the pixels left to right.
  const raw = Buffer.alloc(height * (1 + width * channels));

  for (let y = 0; y < height; y++) {
    const row = y * (1 + width * channels);
    raw[row] = 0;

    for (let x = 0; x < width; x++) {
      const [r, g, b, a] = at(x, y);
      const to = row + 1 + x * channels;

      if (alpha) {
        raw[to] = r;
        raw[to + 1] = g;
        raw[to + 2] = b;
        raw[to + 3] = Math.round(255 * a);
      } else {
        // Composite onto paper rather than writing an alpha byte.
        raw[to] = Math.round(PAPER[0] + (r - PAPER[0]) * a);
        raw[to + 1] = Math.round(PAPER[1] + (g - PAPER[1]) * a);
        raw[to + 2] = Math.round(PAPER[2] + (b - PAPER[2]) * a);
      }
    }
  }

  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header[8] = 8; // bit depth
  header[9] = alpha ? 6 : 2; // colour type: RGBA, or RGB with no alpha at all
  // 10, 11, 12 are compression, filter and interlace - all zero, all the only
  // values the spec allows.

  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk("IHDR", header),
    chunk("IDAT", zlib.deflateSync(raw, { level: 9 })),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

// ---- geometry: signed distances in a box running -0.5..0.5, y pointing down ----
//
// Every shape is a signed distance - negative inside - which is the reason the
// mark is antialiased rather than stepped: at 16px a hard edge reads as a lump,
// and the browser toolbar is mostly where this is seen.

const clamp = (v, low, high) => Math.min(high, Math.max(low, v));

/** A rounded rectangle centred on (cx, cy), half-extents hx by hy. */
function box(px, py, cx, cy, hx, hy, radius = 0) {
  const dx = Math.abs(px - cx) - (hx - radius);
  const dy = Math.abs(py - cy) - (hy - radius);
  const outside = Math.hypot(Math.max(dx, 0), Math.max(dy, 0));
  return outside + Math.min(Math.max(dx, dy), 0) - radius;
}


/**
 * One bowl of the S: a ring segment from angle `from` (the spine) to `to` (the
 * terminal), radians, y down, so increasing runs clockwise. Its half-width is
 * `full` at the spine and thins to `thin` at the terminal, and both ends are
 * round, as a nib leaves them.
 */
function bowl(px, py, cx, cy, r, from, to, thin, full) {
  const TAU = Math.PI * 2;
  const width = (f) => thin + (full - thin) * Math.pow(Math.cos((Math.PI / 2) * f), 1.3);
  const a = Math.atan2(py - cy, px - cx);
  const span = (((to - from) % TAU) + TAU) % TAU;
  const at = (((a - from) % TAU) + TAU) % TAU;
  if (at <= span) return Math.abs(Math.hypot(px - cx, py - cy) - r) - width(at / span);
  const ends = [[from, 0], [to, 1]].map(
    ([e, f]) => Math.hypot(px - (cx + r * Math.cos(e)), py - (cy + r * Math.sin(e))) - width(f)
  );
  return Math.min(...ends);
}

const deg = (d) => (d * Math.PI) / 180;

// ---- the mark ----

/**
 * The S, as layers painted in order: `[distance, ink?]`.
 *
 * Two bowls of radius `R` meeting at the spine in the middle. The top bowl runs
 * from the spine round the left and over the top to its terminal at upper
 * right; the bottom bowl from the spine round the right and under to its
 * terminal at lower left. Each is left open `OPEN` degrees so the letter
 * breathes.
 *
 * **Optical sizing:** below 24 px the thin ends are drawn much heavier, or at
 * 16 px they fall under a pixel and the S breaks into two commas.
 */
const R = 0.17;
const OPEN = 45;
const THIN = 0.018;
const FULL = 0.068;

/** Each bowl as `[cx, cy, from, to]`: the spine first, the terminal second. */
const BOWLS = [
  [0, -R, deg(90), deg(360 - OPEN)],
  [0, R, deg(270), deg(180 - OPEN + 360)],
];

function mark(px, py, tiny = false) {
  const thin = tiny ? 0.045 : THIN;
  const full = tiny ? 0.08 : FULL;
  const s = Math.min(
    ...BOWLS.map(([cx, cy, from, to]) => bowl(px, py, cx, cy, R, from, to, thin, full))
  );
  return [[s, true]];
}

// ---- the same S as a vector, for the website ----
//
// The website draws the mark crisp at any size and writes it on, a nib moving
// along the letter. Both come from the numbers above, so the S on a page and
// the S on a launcher cannot drift. A `viewBox` of -50..50 is the unit box
// times a hundred.

const fmt = (v) => (Math.round(v * 10000) / 100).toString();

/** One bowl's outline: out along the outer edge, round the terminal, back along the inner, round the spine. */
function bowlOutline(cx, cy, from, to) {
  const TAU = Math.PI * 2;
  const span = (((to - from) % TAU) + TAU) % TAU;
  const width = (f) => THIN + (FULL - THIN) * Math.pow(Math.cos((Math.PI / 2) * f), 1.3);
  const STEPS = 72;
  const at = (f, side) => {
    const a = from + span * f;
    const r = R + side * width(f);
    return [cx + r * Math.cos(a), cy + r * Math.sin(a)];
  };
  const outer = [];
  const inner = [];
  for (let i = 0; i <= STEPS; i++) {
    outer.push(at(i / STEPS, 1));
    inner.push(at(i / STEPS, -1));
  }
  const point = ([x, y]) => `${fmt(x)} ${fmt(y)}`;
  // Travelling clockwise, a cap bulging forward turns clockwise too: sweep 1.
  const cap = (w, to) => `A${fmt(w)} ${fmt(w)} 0 0 1 ${point(to)}`;
  return (
    `M${point(outer[0])}` +
    outer.slice(1).map((p) => `L${point(p)}`).join("") +
    cap(width(1), inner[STEPS]) +
    inner.slice(0, STEPS).reverse().map((p) => `L${point(p)}`).join("") +
    cap(width(0), outer[0]) +
    "Z"
  );
}

/** The filled letter. */
function inkPath() {
  return BOWLS.map(([cx, cy, from, to]) => bowlOutline(cx, cy, from, to)).join("");
}

/**
 * The line a nib travels to write it: from the top terminal, anticlockwise
 * round the top bowl to the spine, then clockwise round the bottom bowl to its
 * terminal. A page strokes this through a mask to write the letter on.
 */
function nibPath() {
  const point = (cx, cy, a) => `${fmt(cx + R * Math.cos(a))} ${fmt(cy + R * Math.sin(a))}`;
  const [top, bottom] = BOWLS;
  const r = fmt(R);
  return (
    `M${point(top[0], top[1], top[3])}` +
    `A${r} ${r} 0 1 0 ${point(top[0], top[1], top[2])}` +
    `A${r} ${r} 0 1 1 ${point(bottom[0], bottom[1], bottom[3])}`
  );
}

/**
 * The mark.
 *
 * `inset` is how far the tile sits inside the canvas: nearly nothing for a
 * toolbar or a launcher, more for iOS, where there is no tile and the mark
 * should sit on its sheet of paper rather than be cropped by the icon's own
 * rounding.
 */
function draw(size, { alpha, inset }) {
  // Half a pixel, in unit-box terms - the width the edges are feathered over.
  const feather = 0.75 / size;
  const half = 0.5 - inset;
  const tiny = size < 24;
  // The mark's box inside the tile.
  const scale = (half / 0.5) * (tiny ? 0.98 : 0.92);

  return png(size, alpha, (x, y) => {
    const px = (x + 0.5) / size - 0.5;
    const py = (y + 0.5) / size - 0.5;

    // How much of this pixel is tile. A rounded square, as a launcher draws one.
    const tile = box(px, py, 0, 0, half, half, half * 0.22);
    const covered = alpha ? clamp(0.5 - tile / feather, 0, 1) : 1;

    // How much of it is ink, painting the layers in order.
    let ink = 0;
    for (const [distance, isInk] of mark(px / scale, py / scale, tiny)) {
      const a = clamp(0.5 - (distance * scale) / feather, 0, 1);
      ink = isInk ? ink + (1 - ink) * a : ink * (1 - a);
    }

    const colour = PAPER.map((paper, i) => Math.round(paper + (INK[i] - paper) * ink));
    return [...colour, covered];
  });
}

/**
 * One layer of Android's adaptive icon: the mark alone on transparency, in
 * `colour`, inside the 66dp circle that every launcher's mask keeps of a 108dp
 * layer. Paper is the background layer (`@color/ic_launcher_background`), so
 * here it is simply nothing.
 *
 * Without this the launcher took the legacy icon, tile and all, and shrank it
 * into a white circle of its own - the mark half the size of the icons beside
 * it, measured on the emulator on 5 Oct 2026.
 */
function drawLayer(size, colour) {
  const feather = 0.75 / size;
  // The mark's box as a share of the layer. Its farthest point, the top of the
  // upper bowl, is about 0.4 of a box from the box's middle: 0.75 would put it
  // on the 66dp circle (0.306 of the layer), and a letter touching the mask
  // looks cramped beside rounder icons, so it sits a little inside.
  const share = 0.64;

  return png(size, true, (x, y) => {
    const px = (x + 0.5) / size - 0.5;
    const py = (y + 0.5) / size - 0.5;
    let ink = 0;
    for (const [distance, isInk] of mark(px / share, py / share)) {
      const a = clamp(0.5 - (distance * share) / feather, 0, 1);
      ink = isInk ? ink + (1 - ink) * a : ink * (1 - a);
    }
    return [...colour, ink];
  });
}

// ---- the surfaces ----

function write(rel, buffer) {
  const file = path.join(ROOT, rel);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, buffer);
  console.log(`  ${rel}  (${buffer.length.toLocaleString()} bytes)`);
}

function writeAll() {
  console.log("extension - a paper tile on transparency, for either toolbar theme");
  for (const size of [16, 32, 48, 128]) {
    write(`extension/icons/${size}.png`, draw(size, { alpha: true, inset: 0.02 }));
  }

  console.log("android - ic_launcher per density");
  const DENSITIES = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
  for (const [density, size] of Object.entries(DENSITIES)) {
    write(
      `app/android/app/src/main/res/mipmap-${density}/ic_launcher.png`,
      draw(size, { alpha: true, inset: 0.02 })
    );
  }

  // `res/mipmap-anydpi-v26/ic_launcher.xml` stacks these, and every phone this
  // app installs on (minSdk 33) reads it in place of the PNGs above. The
  // monochrome layer is what Android 13's themed icons tint.
  console.log("android - the adaptive icon's mark, and its one-colour twin for themed icons");
  const LAYER = { mdpi: 108, hdpi: 162, xhdpi: 216, xxhdpi: 324, xxxhdpi: 432 };
  for (const [density, size] of Object.entries(LAYER)) {
    write(
      `app/android/app/src/main/res/mipmap-${density}/ic_launcher_foreground.png`,
      drawLayer(size, INK)
    );
    write(
      `app/android/app/src/main/res/mipmap-${density}/ic_launcher_monochrome.png`,
      drawLayer(size, [0xff, 0xff, 0xff])
    );
  }

  console.log("ios - paper to the edges, no alpha channel (App Store requires it)");
  const IOS = [
    ["20x20@1x", 20], ["20x20@2x", 40], ["20x20@3x", 60],
    ["29x29@1x", 29], ["29x29@2x", 58], ["29x29@3x", 87],
    ["40x40@1x", 40], ["40x40@2x", 80], ["40x40@3x", 120],
    ["60x60@2x", 120], ["60x60@3x", 180],
    ["76x76@1x", 76], ["76x76@2x", 152],
    ["83.5x83.5@2x", 167],
    ["1024x1024@1x", 1024],
  ];
  for (const [name, size] of IOS) {
    write(
      `app/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-${name}.png`,
      draw(size, { alpha: false, inset: 0.06 })
    );
  }

  console.log("site - a favicon, and the tile iOS uses when a page is saved");
  // The launch page had no icon at all until 22 Sep 2026: a live public page
  // showing a browser's blank-document glyph in the tab. `apple-touch-icon` is
  // written without alpha for the same reason the app icons are - iOS
  // composites a saved page's tile onto white, and a transparent corner reads
  // as a chip out of the tile.
  write("site/favicon.png", draw(32, { alpha: true, inset: 0.02 }));
  write("site/apple-touch-icon.png", draw(180, { alpha: false, inset: 0.06 }));

  writeWebsite();

  console.log("\ndone. Saekhi, a calligraphic S.");
}

/**
 * The introduction website (`website/`): its icons, a share image, the mark as
 * an SVG file, and the S drawn inline in every page. A page marks the paths it
 * wants with `data-mark="ink"` (the letter) or `data-mark="nib"` (the line it is
 * written along), and this rewrites their `d`, so no page carries a copy of the
 * letter that could go stale.
 */
function writeWebsite() {
  console.log("website - icons, a share image, the mark as a vector, and the S in every page");
  write("website/favicon.png", draw(32, { alpha: true, inset: 0.02 }));
  write("website/apple-touch-icon.png", draw(180, { alpha: false, inset: 0.06 }));

  const ink = inkPath();
  const hex = (c) => "#" + c.map((v) => v.toString(16).padStart(2, "0")).join("");
  write(
    "website/assets/mark.svg",
    Buffer.from(
      `<svg xmlns="http://www.w3.org/2000/svg" viewBox="-50 -50 100 100">` +
        `<path fill="${hex(INK)}" d="${ink}"/></svg>\n`
    )
  );

  // The share image: the S alone on warm paper, as a link preview shows it.
  const W = 1200;
  const H = 630;
  const unit = H * 0.62;
  const feather = 0.75 / unit;
  write(
    "website/assets/og.png",
    encode(W, H, false, (x, y) => {
      const px = (x + 0.5 - W / 2) / unit;
      const py = (y + 0.5 - H / 2) / unit;
      let ink = 0;
      for (const [distance] of mark(px, py)) ink = clamp(0.5 - distance / feather, 0, 1);
      return [...INK, ink];
    })
  );

  // Every page, and the investors page in its own folder (investors.saekhi.com).
  const pages = ["", "investors"].flatMap((sub) =>
    fs
      .readdirSync(path.join(ROOT, "website", sub))
      .filter((f) => f.endsWith(".html"))
      .map((f) => path.join(sub, f))
  );
  const nib = nibPath();
  for (const name of pages) {
    const file = path.join(ROOT, "website", name);
    const before = fs.readFileSync(file, "utf8");
    const after = before
      .replace(/(<path data-mark="ink"[^>]*?\sd=")[^"]*(")/g, `$1${ink}$2`)
      .replace(/(<path data-mark="nib"[^>]*?\sd=")[^"]*(")/g, `$1${nib}$2`);
    if (after !== before) {
      fs.writeFileSync(file, after);
      console.log(`  website/${name}  (the S redrawn)`);
    }
  }
}

// Run, it writes every surface; required, it only lends the drawing - which is
// how a candidate mark is looked at before it replaces this one.
if (require.main === module) writeAll();
module.exports = { draw, png, mark, inkPath, nibPath };
