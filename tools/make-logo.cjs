// Draws the 11x mark, for all three surfaces that need it.
//
//   node tools/make-logo.cjs
//
// Generated rather than committed as opaque binaries, for the reason
// `extension/test/preview.cjs` generates the design gallery and the icon
// generator before this one said out loud: **a PNG nobody can regenerate is a
// PNG nobody dares change.** The whole mark is a dozen numbers and they are all
// in this file.
//
// This replaces `extension/tools/make-icons.cjs`, which drew the old star mark
// for the extension alone. One generator now owns every surface, because three
// launcher icons that are meant to be the same mark and are produced by
// different code is exactly how they drift.
//
// ## The mark
//
// A hanko - a Japanese personal seal - with `11x` reversed out of it. Seals come
// two ways round; this is 白文 (*hakubun*), the pale-figure-on-red carving,
// which is the one people picture and the one that survives being 16 pixels
// wide. The colours are not new: the seal is `seen` and the paper is `ground`,
// both lifted from `app/lib/design/tokens.dart`, so the icon is this app seen
// from very far away rather than a fourth opinion about what it looks like.
//
// ## Two renderings, deliberately
//
//   - **iOS** gets paper edge to edge with the seal pressed into the middle, and
//     **no alpha channel at all** (PNG colour type 2). An app icon with an alpha
//     channel is rejected at submission, and the rejection arrives weeks after
//     the icon looked fine on the simulator.
//   - **Android and the extension** get the seal nearly full-bleed on
//     transparency, because both are composited onto a surface this file does
//     not choose - a launcher wallpaper, a browser toolbar in either theme.
//
// No dependencies: `zlib` is in Node's standard library and a PNG is a container
// around a deflate stream. Nothing here is clever, it is the spec written out.

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const ROOT = path.join(__dirname, "..");

// From `app/lib/design/tokens.dart`, light theme. `seen` is the warmest
// temperature in the palette - the state a thing is in when you have just met
// it - which is as close to a seal's cinnabar as this product's own palette
// goes, and near enough that inventing a new red would be the worse sin.
const SEAL = [0xa8, 0x50, 0x2f]; // seen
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

// ---- geometry ----

const clamp = (v, low, high) => Math.min(high, Math.max(low, v));

/**
 * Signed distance to a rounded square centred on the unit box, and the reason
 * the mark is antialiased rather than stepped: at 16px a hard edge reads as a
 * lump, and the browser toolbar is mostly where this is seen.
 */
function roundedSquare(px, py, half, radius) {
  const dx = Math.abs(px) - (half - radius);
  const dy = Math.abs(py) - (half - radius);
  const outside = Math.hypot(Math.max(dx, 0), Math.max(dy, 0));
  return outside + Math.min(Math.max(dx, dy), 0) - radius;
}

/**
 * Signed distance to one stroke of the glyph: a rectangle, not a capsule.
 *
 * The obvious way to draw a thick line is distance-to-segment, which gives you
 * **round caps** - and round caps are what make a mark look moulded rather than
 * carved. A seal is cut into stone with a flat blade, so every stroke ends
 * square. This measures in the stroke's own frame and takes the box distance.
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

// `11x`, as strokes in a box running -0.5..0.5 with y pointing down.
//
// The two ones carry their flag - the short diagonal at the top left. Without it
// they are two bars, the mark reads as `||x`, and the name is gone. The x is cut
// to x-height and sits on the same baseline, so the three glyphs read as a word
// rather than three signs at three sizes.
const BAR = 0.050; // half-thickness of a numeral stroke
const CUT = 0.044; // the x is drawn a little finer, so it does not read heavier
const TOP = -0.26;
const BASE = 0.26;
const XTOP = -0.02;

const STROKES = [
  // first 1
  [-0.31, TOP, -0.31, BASE, BAR],
  [-0.42, TOP + 0.11, -0.31, TOP, BAR * 0.78],
  // second 1
  [-0.07, TOP, -0.07, BASE, BAR],
  [-0.18, TOP + 0.11, -0.07, TOP, BAR * 0.78],
  // x
  [0.17, XTOP, 0.39, BASE, CUT],
  [0.39, XTOP, 0.17, BASE, CUT],
];

/**
 * The mark.
 *
 * `inset` is how far the seal sits inside the canvas: nearly nothing for a
 * toolbar or a launcher, more for iOS where the seal should look pressed onto a
 * sheet of paper rather than cropped by the icon's own rounding.
 */
function draw(size, { alpha, inset }) {
  // Half a pixel, in unit-box terms - the width the edges are feathered over.
  const feather = 0.75 / size;
  const half = 0.5 - inset;
  // A seal is a square with the corners knocked off, not a squircle. Much more
  // rounding than this and it stops reading as stone.
  const radius = half * 0.13;

  // **Optical sizing, and it is not optional.** Sixteen pixels cannot hold a
  // frame and three glyphs: drawn the same way as the large sizes, the frame
  // eats two pixels a side, the ones land on adjacent columns and `11` merges
  // into one blob. So the toolbar size drops the frame entirely and spends the
  // whole seal on the mark, drawn heavier because a one-pixel stem at this size
  // antialiases away to a grey suggestion. A logo is not one drawing scaled; it
  // is the same idea redrawn for the room it is in.
  const tiny = size < 24;

  // The frame (枠). A carved seal almost always has one, and it is most of what
  // separates this from a red box with writing in it. Thin, and it holds the
  // glyph off the edge.
  const frameAt = half * 0.87;
  const frameWeight = half * 0.034;

  // The glyph sits inside the frame, unless there is no frame to sit inside.
  const scale = tiny ? (half / 0.5) * 0.94 : (frameAt / 0.5) * 0.96;
  const weightOf = (w) => w * scale * (tiny ? 1.42 : 1);

  return png(size, alpha, (x, y) => {
    const px = (x + 0.5) / size - 0.5;
    const py = (y + 0.5) / size - 0.5;

    // How much of this pixel is seal.
    const body = roundedSquare(px, py, half, radius);
    const stamped = clamp(0.5 - body / feather, 0, 1);

    // How much of it is carved away - the frame, then the glyph.
    let carved = 0;
    if (!tiny) {
      const ring =
        Math.abs(roundedSquare(px, py, frameAt, radius * 0.9)) - frameWeight;
      carved = clamp(0.5 - ring / feather, 0, 1);
    }

    for (const [x1, y1, x2, y2, weight] of STROKES) {
      const d = stroke(
        px, py,
        x1 * scale, y1 * scale,
        x2 * scale, y2 * scale,
        weightOf(weight)
      );
      carved = Math.max(carved, clamp(0.5 - d / feather, 0, 1));
    }

    // Paper shows through the carving, so the glyph is the paper rather than a
    // third colour - which is what makes it a seal and not a red box with
    // writing on it.
    const ink = [
      SEAL[0] + (PAPER[0] - SEAL[0]) * carved,
      SEAL[1] + (PAPER[1] - SEAL[1]) * carved,
      SEAL[2] + (PAPER[2] - SEAL[2]) * carved,
    ].map(Math.round);

    return [...ink, stamped];
  });
}

// ---- the surfaces ----

function write(rel, buffer) {
  const file = path.join(ROOT, rel);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, buffer);
  console.log(`  ${rel}  (${buffer.length.toLocaleString()} bytes)`);
}

console.log("extension - seal on transparency, for either toolbar theme");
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
    draw(size, { alpha: false, inset: 0.085 })
  );
}

console.log("site - a favicon, and the tile iOS uses when a page is saved");
// The launch page had no icon at all until 22 Sep 2026: a live public page
// showing a browser's blank-document glyph in the tab. `apple-touch-icon` is
// written without alpha for the same reason the app icons are - iOS
// composites a saved page's tile onto white and a transparent corner reads
// as a chipped seal.
write("site/favicon.png", draw(32, { alpha: true, inset: 0.02 }));
write("site/apple-touch-icon.png", draw(180, { alpha: false, inset: 0.085 }));

console.log("\ndone. 11x, as a hakubun seal.");
