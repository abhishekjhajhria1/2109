// Draws the extension's icons.
//
//   node extension/tools/make-icons.cjs
//
// The icons are generated rather than committed as opaque binaries, for the
// same reason `test/preview.cjs` generates the design gallery: a PNG nobody can
// regenerate is a PNG nobody dares change. The whole mark is four numbers - a
// ground, a star, its glow, and a radius - and they are all right here.
//
// Chrome needs these for three separate things, and it is worth knowing which,
// because two of them fail silently:
//
//   - the toolbar button (falls back to a grey puzzle piece)
//   - the extensions page and the Chrome Web Store listing
//   - `chrome.notifications`, whose `iconUrl` is **required** for a basic
//     notification - without it the call throws and the companion is mute
//
// No dependencies: `zlib` is in Node's standard library, and a PNG is a
// container around a deflate stream. Nothing here is clever, it is just the
// spec written out.

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const OUT = path.join(__dirname, "..", "icons");

// The mark: one mastered star on the night ground. Both values are lifted from
// popup.css's dark theme, because the icon is the app seen from very far away
// and it should not be a fourth opinion about what the app looks like.
const GROUND = [11, 13, 20];       // --ground, dark
const STAR = [199, 214, 245];      // --t-mastered, dark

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
 * A round star with a soft falloff, on a round ground.
 *
 * Antialiased by sampling the distance from centre as a float rather than
 * testing a boolean - at 16px a hard edge reads as a lump, and the toolbar is
 * mostly where this is seen.
 */
function draw(size) {
  const centre = (size - 1) / 2;
  const groundRadius = size * 0.5;
  const starRadius = size * 0.17;
  const glowRadius = size * 0.42;

  // One byte of filter (0 = none) per scanline, then RGBA left to right.
  const raw = Buffer.alloc(size * (1 + size * 4));

  for (let y = 0; y < size; y++) {
    const row = y * (1 + size * 4);
    raw[row] = 0;

    for (let x = 0; x < size; x++) {
      const dx = x - centre;
      const dy = y - centre;
      const distance = Math.sqrt(dx * dx + dy * dy);

      // Outside the disc the icon is transparent, so it sits on any toolbar.
      const inside = clamp(groundRadius - distance, 0, 1);
      // The star itself, plus a glow that fades to nothing by `glowRadius`.
      const core = clamp(starRadius + 0.5 - distance, 0, 1);
      const glow = Math.max(0, 1 - distance / glowRadius) ** 2.2;
      const light = clamp(core + glow * 0.72, 0, 1);

      const at = row + 1 + x * 4;
      for (let channel = 0; channel < 3; channel++) {
        raw[at + channel] = Math.round(
          GROUND[channel] + (STAR[channel] - GROUND[channel]) * light
        );
      }
      raw[at + 3] = Math.round(255 * inside);
    }
  }

  const header = Buffer.alloc(13);
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
  header[8] = 8; // bit depth
  header[9] = 6; // colour type: RGBA
  // 10, 11, 12 are compression, filter and interlace - all zero, all the only
  // values the spec allows.

  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk("IHDR", header),
    chunk("IDAT", zlib.deflateSync(raw, { level: 9 })),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

function clamp(value, low, high) {
  return Math.min(high, Math.max(low, value));
}

fs.mkdirSync(OUT, { recursive: true });

for (const size of [16, 32, 48, 128]) {
  const file = path.join(OUT, `${size}.png`);
  fs.writeFileSync(file, draw(size));
  console.log(`wrote ${path.relative(path.join(__dirname, "..", ".."), file)}`);
}
