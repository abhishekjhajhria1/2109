// Draws the Nogging mark, for all three surfaces that need it.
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
// ## The mark (ADR-0105)
//
// A kabuto - a samurai's helmet - front on, in ink on paper. The owner asked on
// 5 Oct 2026 for black and white, a samurai, and **11x hidden in it**: the two
// plates of the crest (maedate) are the `11`, and the chin cords crossing
// under the helmet are the `x`. Until then the mark was 11x as a hanko, a seal
// with the letters reversed out of cinnabar.
//
// Ink and paper are not new colours: they are `ink` and `ground`, lifted from
// `app/lib/design/tokens.dart`, so the icon is this app seen from very far
// away rather than a fourth opinion about what it looks like. Black and white
// also keeps the one rule the palette has: in this product colour means a
// learning temperature, and an icon has no temperature.
//
// ## Two renderings, deliberately
//
//   - **iOS** gets paper edge to edge with the helmet in the middle, and **no
//     alpha channel at all** (PNG colour type 2). An app icon with an alpha
//     channel is rejected at submission, and the rejection arrives weeks after
//     the icon looked fine on the simulator.
//   - **Android and the extension** get a paper tile on transparency, because
//     both are composited onto a surface this file does not choose - a
//     launcher wallpaper, a browser toolbar in either theme - and a black
//     helmet alone would vanish on a dark one.
//
// No dependencies: `zlib` is in Node's standard library and a PNG is a container
// around a deflate stream. Nothing here is clever, it is the spec written out.

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const ROOT = path.join(__dirname, "..");

// From `app/lib/design/tokens.dart`, light theme.
const INK = [0x11, 0x12, 0x14]; // ink
const PAPER = [0xf0, 0xf1, 0xf2]; // ground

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
 * Packs a pixel function into a PNG.
 *
 * `at(x, y)` answers `[r, g, b, a]` with a in 0..1. When `alpha` is false the
 * alpha is composited onto `PAPER` and dropped from the file entirely, which is
 * what iOS requires.
 */
function png(size, alpha, at) {
  const channels = alpha ? 4 : 3;
  // One byte of filter (0 = none) per scanline, then the pixels left to right.
  const raw = Buffer.alloc(size * (1 + size * channels));

  for (let y = 0; y < size; y++) {
    const row = y * (1 + size * channels);
    raw[row] = 0;

    for (let x = 0; x < size; x++) {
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
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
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
const union = (...ds) => Math.min(...ds);
/** `a`, less `b`. */
const cut = (a, b) => Math.max(a, -b);

/** A rounded rectangle centred on (cx, cy), half-extents hx by hy. */
function box(px, py, cx, cy, hx, hy, radius = 0) {
  const dx = Math.abs(px - cx) - (hx - radius);
  const dy = Math.abs(py - cy) - (hy - radius);
  const outside = Math.hypot(Math.max(dx, 0), Math.max(dy, 0));
  return outside + Math.min(Math.max(dx, dy), 0) - radius;
}

function circle(px, py, cx, cy, r) {
  return Math.hypot(px - cx, py - cy) - r;
}

/**
 * One stroke: a rectangle, not a capsule.
 *
 * The obvious way to draw a thick line is distance-to-segment, which gives you
 * **round caps** - and round caps are what make a mark look moulded rather than
 * cut. This measures in the stroke's own frame and takes the box distance, so
 * every stroke ends square.
 */
function stroke(px, py, x1, y1, x2, y2, weight) {
  const vx = x2 - x1;
  const vy = y2 - y1;
  const length = Math.hypot(vx, vy);
  const ax = vx / length;
  const ay = vy / length;

  // Into the stroke's frame: `along` runs 0..length, `across` is the offset.
  const wx = px - x1;
  const wy = py - y1;
  const along = wx * ax + wy * ay;
  const across = Math.abs(wx * -ay + wy * ax);

  const dx = Math.abs(along - length / 2) - length / 2;
  const dy = across - weight;
  return Math.min(Math.max(dx, dy), 0) + Math.hypot(Math.max(dx, 0), Math.max(dy, 0));
}

/** Any simple polygon, as a list of [x, y] corners (Inigo Quilez's sdPolygon). */
function polygon(px, py, corners) {
  let nearest = Infinity;
  let sign = 1;
  for (let i = 0, j = corners.length - 1; i < corners.length; j = i, i++) {
    const [xi, yi] = corners[i];
    const [xj, yj] = corners[j];
    const ex = xj - xi;
    const ey = yj - yi;
    const wx = px - xi;
    const wy = py - yi;
    const t = clamp((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1);
    const bx = wx - ex * t;
    const by = wy - ey * t;
    nearest = Math.min(nearest, bx * bx + by * by);
    const above = py >= yi;
    const below = py < yj;
    const left = ex * wy > ey * wx;
    if ((above && below && left) || (!above && !below && !left)) sign = -sign;
  }
  return sign * Math.sqrt(nearest);
}

// ---- the helmet ----

/**
 * The kabuto, front on, as layers painted in order: `[distance, ink?]`, ink
 * where `ink` is true and paper where it is false.
 *
 * Its parts, top down: the crest (two plates - the `11`), the bowl (hachi), the
 * peak (mabizashi), the flaps turned back at either side (fukigaeshi), and the
 * neck guard (shikoro) with two lames picked out. Under the peak the face is
 * open, and the chin cords cross in it - the `x` - tied where they meet.
 */
function kabuto(px, py) {
  const bowl = Math.max(circle(px, py, 0, 0, 0.25), py);
  const peak = box(px, py, 0, 0.03, 0.29, 0.03, 0.01);
  const flaps = union(
    polygon(px, py, [[-0.24, -0.01], [-0.42, -0.1], [-0.43, 0.03], [-0.27, 0.09]]),
    polygon(px, py, [[0.24, -0.01], [0.42, -0.1], [0.43, 0.03], [0.27, 0.09]])
  );
  const guard = polygon(px, py, [[-0.27, 0.05], [0.27, 0.05], [0.39, 0.3], [-0.39, 0.3]]);
  const shell = union(bowl, peak, flaps, guard);

  const face = box(px, py, 0, 0.19, 0.115, 0.13, 0.02);
  const lames = union(
    stroke(px, py, -0.36, 0.145, -0.125, 0.145, 0.009),
    stroke(px, py, 0.125, 0.145, 0.36, 0.145, 0.009),
    stroke(px, py, -0.38, 0.215, -0.125, 0.215, 0.009),
    stroke(px, py, 0.125, 0.215, 0.38, 0.215, 0.009)
  );

  // The crest, flaring a little as it rises; paper round its foot, so it stands
  // in front of the bowl rather than growing out of it.
  const crest = union(
    polygon(px, py, [[-0.095, -0.06], [-0.04, -0.06], [-0.05, -0.43], [-0.105, -0.43]]),
    polygon(px, py, [[0.04, -0.06], [0.095, -0.06], [0.105, -0.43], [0.05, -0.43]])
  );
  const clearing = box(px, py, 0, -0.25, 0.135, 0.2, 0.02);

  const cords = union(
    stroke(px, py, -0.085, 0.1, 0.085, 0.3, 0.014),
    stroke(px, py, 0.085, 0.1, -0.085, 0.3, 0.014),
    circle(px, py, 0, 0.2, 0.03)
  );

  return [
    [cut(cut(shell, face), lames), true],
    [clearing, false],
    [crest, true],
    [cords, true],
  ];
}

/**
 * **Optical sizing, and it is not optional.** Sixteen pixels cannot hold two
 * lames, a face and crossed cords: drawn the same way, the crest's plates land
 * a pixel apart and merge into one grey bar. So the toolbar size is the helmet
 * solid, with the crest heavier and further apart - the same idea redrawn for
 * the room it is in.
 */
function kabutoSmall(px, py) {
  const bowl = Math.max(circle(px, py, 0, 0.02, 0.26), py - 0.02);
  const peak = box(px, py, 0, 0.05, 0.3, 0.035, 0.01);
  const flaps = union(
    polygon(px, py, [[-0.25, 0.01], [-0.45, -0.08], [-0.46, 0.07], [-0.28, 0.12]]),
    polygon(px, py, [[0.25, 0.01], [0.45, -0.08], [0.46, 0.07], [0.28, 0.12]])
  );
  const guard = polygon(px, py, [[-0.28, 0.07], [0.28, 0.07], [0.42, 0.34], [-0.42, 0.34]]);
  const crest = union(
    box(px, py, -0.095, -0.24, 0.06, 0.2),
    box(px, py, 0.095, -0.24, 0.06, 0.2)
  );
  const clearing = box(px, py, 0, -0.26, 0.2, 0.2);
  return [
    [union(bowl, peak, flaps, guard), true],
    [clearing, false],
    [crest, true],
  ];
}

/**
 * The mark.
 *
 * `inset` is how far the tile sits inside the canvas: nearly nothing for a
 * toolbar or a launcher, more for iOS, where there is no tile and the helmet
 * should sit on its sheet of paper rather than be cropped by the icon's own
 * rounding.
 */
function draw(size, { alpha, inset }) {
  // Half a pixel, in unit-box terms - the width the edges are feathered over.
  const feather = 0.75 / size;
  const half = 0.5 - inset;
  const tiny = size < 24;
  const layersOf = tiny ? kabutoSmall : kabuto;
  // The helmet's box inside the tile.
  const scale = (half / 0.5) * (tiny ? 0.98 : 0.9);

  return png(size, alpha, (x, y) => {
    const px = (x + 0.5) / size - 0.5;
    const py = (y + 0.5) / size - 0.5;

    // How much of this pixel is tile. A rounded square, as a launcher draws one.
    const tile = box(px, py, 0, 0, half, half, half * 0.22);
    const covered = alpha ? clamp(0.5 - tile / feather, 0, 1) : 1;

    // How much of it is ink, painting the layers in order.
    let ink = 0;
    for (const [distance, isInk] of layersOf(px / scale, py / scale)) {
      const a = clamp(0.5 - (distance * scale) / feather, 0, 1);
      ink = isInk ? ink + (1 - ink) * a : ink * (1 - a);
    }

    const colour = PAPER.map((paper, i) => Math.round(paper + (INK[i] - paper) * ink));
    return [...colour, covered];
  });
}

/**
 * One layer of Android's adaptive icon: the helmet alone on transparency, in
 * `colour`, inside the 66dp circle that every launcher's mask keeps of a 108dp
 * layer. Paper is the background layer (`@color/ic_launcher_background`), so
 * here it is simply nothing.
 *
 * Without this the launcher took the legacy icon, tile and all, and shrank it
 * into a white circle of its own - the helmet half the size of the icons
 * beside it, measured on the emulator on 5 Oct 2026.
 */
function drawLayer(size, colour) {
  const feather = 0.75 / size;
  // The helmet's box as a share of the layer. Its farthest point, the foot of
  // the neck guard, is 0.534 of a box from the box's middle: 0.57 puts it on
  // the 66dp circle, not past it.
  const share = 0.57;
  // The middle of the helmet's own box, crest top to guard foot.
  const middle = -0.065;

  return png(size, true, (x, y) => {
    const px = (x + 0.5) / size - 0.5;
    const py = (y + 0.5) / size - 0.5;
    let ink = 0;
    for (const [distance, isInk] of kabuto(px / share, py / share + middle)) {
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
  console.log("android - the adaptive icon's helmet, and its one-colour twin for themed icons");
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

  console.log("\ndone. Nogging, a kabuto with 11x in it.");
}

// Run, it writes every surface; required, it only lends the drawing - which is
// how a candidate mark is looked at before it replaces this one.
if (require.main === module) writeAll();
module.exports = { draw, png };
