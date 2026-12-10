// The scenery behind saekhi.com: one lake between hills, painted in five
// hours of light, and the same lake on a cheerful morning with people doing
// what they came to do while a butler carries the day's things on a tray.
//
// Run from website/:  node scripts/scenery.mjs
// It needs Playwright with Chromium (to paint the SVG) and Python 3 with
// Pillow (scripts/scenery.py encodes AVIF and WebP and refuses any picture
// with purple in it). Neither is a dependency of the site: like
// scripts/plates.py, this is run by hand and its output is committed.
//
// Every run paints the same pictures: the noise is seeded. The ridge function
// also writes src/content/horizons.gen.ts, the quiet horizons drawn at the foot
// of the wall's tiles, so the tiles and the scenery are one landscape.
import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const require = createRequire(import.meta.url);
const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const OUT = join(ROOT, "public/assets/scenery");
const TMP = join(ROOT, "node_modules/.scenery");
const ONLY = process.argv.slice(2);

/* ---------- seeded noise ---------- */
function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
function noise1(seed) {
  const r = rng(seed);
  const v = Array.from({ length: 512 }, r);
  return (x) => {
    const i = Math.floor(x), f = x - i;
    const a = v[((i % 512) + 512) % 512], b = v[(((i + 1) % 512) + 512) % 512];
    const u = f * f * (3 - 2 * f);
    return a + (b - a) * u;
  };
}
function fbm(seed, oct = 5) {
  const ns = Array.from({ length: oct }, (_, k) => noise1(seed * 31 + k * 7919));
  return (x) => {
    let s = 0, amp = 1, fr = 1, norm = 0;
    for (const n of ns) { s += amp * n(x * fr); norm += amp; amp *= 0.5; fr *= 2.03; }
    return s / norm;
  };
}

/* ---------- colour ---------- */
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const toHex = (c) => "#" + c.map((v) => Math.round(Math.max(0, Math.min(255, v))).toString(16).padStart(2, "0")).join("");
const mix = (a, b, t) => toHex(hex(a).map((v, i) => v + (hex(b)[i] - v) * t));

/* ---------- the hours ---------- */
// Every colour sits in the site's warm paper family or its blue-greys and
// greens: never a purple. scenery.py checks the painted result anyway.
const HOURS = {
  dawn: {
    sky: ["#BFD3E2", "#E9D7CC", "#F7D8BE", "#FAE6C3"], at: [0, 0.38, 0.72, 1],
    sun: { x: 0.3, y: 0.34, r: 0.035, core: "#FFF4DC", glow: "#FFE3BC", glowA: 0.75, size: 0.55 },
    ridge: "#5D6B76", haze: "#F2DCC9", rim: "#FFE7CF", rimA: 0.5,
    lake: ["#E6D6CB", "#B9C2C6", "#7F8E95"], land: ["#7E8C6E", "#55644F", "#36423A"],
    tree: "#34413A", treeLit: "#6F7F5E", clouds: "#FBE9DC", cloudA: 0.55, lights: 0.12, stars: 0,
  },
  morning: {
    sky: ["#9DC3E3", "#C4DCEF", "#E3EDF2", "#F6EED5"], at: [0, 0.42, 0.78, 1],
    sun: { x: 0.28, y: 0.3, r: 0.03, core: "#FFFBEE", glow: "#FFF1CF", glowA: 0.6, size: 0.5 },
    ridge: "#4E6878", haze: "#E4ECEE", rim: "#FFF6E2", rimA: 0.45,
    lake: ["#CFE0EA", "#9DB7C6", "#62808F"], land: ["#93B07E", "#668A5E", "#3E5A45"],
    tree: "#36533F", treeLit: "#86A56A", clouds: "#FFFFFF", cloudA: 0.7, lights: 0, stars: 0,
  },
  day: {
    sky: ["#7FAED8", "#A9CBE8", "#D3E5F2", "#EAF1F1"], at: [0, 0.4, 0.8, 1],
    sun: { x: 0.64, y: 0.1, r: 0.026, core: "#FFFFFA", glow: "#F4F8FF", glowA: 0.55, size: 0.45 },
    ridge: "#476377", haze: "#DCE7EE", rim: "#F7FBFF", rimA: 0.35,
    lake: ["#BBD4E6", "#86A9C0", "#4F7389"], land: ["#8FB27A", "#5F885A", "#3A5743"],
    tree: "#30503B", treeLit: "#7FA463", clouds: "#FFFFFF", cloudA: 0.8, lights: 0, stars: 0,
  },
  dusk: {
    sky: ["#8FA8BC", "#D9C2B8", "#F2C6AA", "#F8D9A4"], at: [0, 0.4, 0.74, 1],
    sun: { x: 0.78, y: 0.38, r: 0.034, core: "#FFF0CF", glow: "#FFCF9C", glowA: 0.8, size: 0.6 },
    ridge: "#45505B", haze: "#EBC9B2", rim: "#FFD9B0", rimA: 0.55,
    lake: ["#E8C8B0", "#A9A39F", "#5E6670"], land: ["#8A835E", "#5C5A44", "#35362D"],
    tree: "#2A322E", treeLit: "#6B6A4C", clouds: "#F9D7C2", cloudA: 0.6, lights: 0.35, stars: 0,
  },
  night: {
    sky: ["#0F151B", "#16212A", "#1E2E3A", "#2A3D4A"], at: [0, 0.45, 0.8, 1],
    sun: { x: 0.73, y: 0.18, r: 0.022, core: "#EEEBE5", glow: "#AFC4D3", glowA: 0.28, size: 0.32, moon: true },
    ridge: "#0D1317", haze: "#26384A", rim: "#7F97A8", rimA: 0.3,
    lake: ["#22323E", "#17222B", "#0D1418"], land: ["#1D2722", "#141B18", "#0C110F"],
    tree: "#0A0F0D", treeLit: "#1E2A24", clouds: "#3A4C5A", cloudA: 0.35, lights: 0.55, stars: 1,
  },
};
HOURS.butler = {
  ...HOURS.morning,
  sky: ["#92BFE4", "#BCD9F0", "#E2EEF3", "#F8EFD3"],
  land: ["#A5C98B", "#79A86A", "#4C7650"], treeLit: "#97BC72",
};

/* ---------- pieces ---------- */
const ridgeLine = (seed, w, base, amp, freq, sharp = 0, step = 6) => {
  const f = fbm(seed);
  const pts = [];
  for (let x = -step; x <= w + step; x += step) {
    let n = f((x / w) * freq);
    if (sharp) n = n * (1 - sharp) + (1 - Math.abs(n * 2 - 1)) * sharp;
    pts.push([x, base - amp * n]);
  }
  return pts;
};
const pathOf = (pts, bottom) =>
  "M" + pts.map(([x, y]) => `${x.toFixed(1)},${y.toFixed(1)}`).join("L") + (bottom != null ? `L${pts.at(-1)[0]},${bottom}L${pts[0][0]},${bottom}Z` : "");

function blob(r, cx, cy, rx, ry, wob = 0.16, n = 64) {
  // An irregular round shape: a circle whose radius wanders with noise.
  const nz = noise1(Math.floor(r() * 1e6));
  const off = r() * 50;
  const pts = [];
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    const k = 1 + wob * (nz(off + i * 0.45) - 0.5) * 2;
    pts.push([cx + Math.cos(a) * rx * k, cy + Math.sin(a) * ry * k]);
  }
  // smooth: a quadratic curve through the midpoints, so edges read as brushed, not cut
  const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
  const f = (q) => `${q[0].toFixed(1)},${q[1].toFixed(1)}`;
  let d = "M" + f(m(pts[n - 1], pts[0]));
  for (let i = 0; i < n; i++) d += "Q" + f(pts[i]) + " " + f(m(pts[i], pts[(i + 1) % n]));
  return d + "Z";
}

function trees(r, cx, baseY, size, tone, lit, sunX, id, kind = "oak") {
  // A tree painted in three values: a dark mass, a lit flank toward the sun,
  // a few bright clumps, each a cluster of leaf clumps rather than one disc.
  const side = Math.sign(sunX - cx) || 1;
  const mid = mix(tone, lit, 0.5);
  const bright = mix(lit, "#FFF6DA", 0.18);
  const tall = kind === "poplar";
  const cw = size * (tall ? 0.34 : 0.66), ch = size * (tall ? 0.95 : 0.66);
  const ccy = baseY - size * (tall ? 0.6 : 0.72);
  const trunkW = size * (tall ? 0.035 : 0.05);
  let s = `<path d="M${cx - trunkW},${baseY} C${cx - trunkW * 0.6},${baseY - size * 0.3} ${cx - trunkW * 0.5},${baseY - size * 0.5} ${cx - trunkW * 1.6},${ccy} L${cx + trunkW * 1.4},${ccy} C${cx + trunkW * 0.5},${baseY - size * 0.5} ${cx + trunkW * 0.6},${baseY - size * 0.3} ${cx + trunkW},${baseY} Z" fill="${tone}"/>`;
  const clumps = [];
  const n = tall ? 12 : 18;
  clumps.push([cx, ccy, cw * 0.5, ch * 0.5]);
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2 + r() * 0.5, d = 0.45 + r() * 0.35;
    clumps.push([cx + Math.cos(a) * d * cw * 0.62, ccy + Math.sin(a) * d * ch * 0.6, cw * (0.24 + r() * 0.12), ch * (0.22 + r() * 0.12)]);
  }
  s += `<g fill="${tone}">` + clumps.map(([x, y, rx, ry]) => `<path d="${blob(r, x, y, rx, ry, 0.14)}"/>`).join("") + "</g>";
  const litC = clumps.filter(([x, y]) => (x - cx) * side > -cw * 0.15 && y < ccy + ch * 0.25);
  s += `<clipPath id="c${id}">` + clumps.map(([x, y, rx, ry]) => `<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="${rx.toFixed(1)}" ry="${ry.toFixed(1)}"/>`).join("") + `</clipPath>`;
  s += `<g clip-path="url(#c${id})"><g fill="${mid}">` + litC.map(([x, y, rx, ry]) => `<path d="${blob(r, x + side * rx * 0.25, y - ry * 0.3, rx * 0.8, ry * 0.72, 0.14)}"/>`).join("") + "</g>";
  s += `<g fill="${bright}" opacity=".7">` + litC.filter(() => r() < 0.4).map(([x, y, rx, ry]) => `<path d="${blob(r, x + side * rx * 0.4, y - ry * 0.45, rx * 0.38, ry * 0.3, 0.1)}"/>`).join("") + "</g></g>";
  return `<g>${s}</g>`;
}

function shrubs(r, x0, x1, y, h, tone, lit, flowers) {
  let s = "", f = "";
  for (let x = x0; x < x1; x += h * (0.5 + r() * 0.9)) {
    const w = h * (0.7 + r() * 0.9), hh = h * (0.5 + r() * 0.5);
    s += `<path d="${blob(r, x, y - hh * 0.5, w * 0.6, hh * 0.55, 0.2, 40)}"/>`;
    if (flowers) for (let k = 0; k < 4; k++) if (r() < 0.6)
      f += `<circle cx="${(x + (r() - 0.5) * w).toFixed(1)}" cy="${(y - hh * (0.2 + r() * 0.7)).toFixed(1)}" r="${(h * 0.05 + r() * h * 0.04).toFixed(1)}" fill="${flowers[Math.floor(r() * flowers.length)]}"/>`;
  }
  return `<g fill="${tone}">${s}</g><g fill="${lit}" opacity=".0"></g>${f}`;
}

function cypress(cx, baseY, h, tone) {
  const w = h * 0.16;
  return `<path d="M${cx},${baseY - h} C${cx + w * 0.9},${baseY - h * 0.7} ${cx + w},${baseY - h * 0.15} ${cx + w * 0.4},${baseY} L${cx - w * 0.4},${baseY} C${cx - w},${baseY - h * 0.15} ${cx - w * 0.9},${baseY - h * 0.7} ${cx},${baseY - h} Z" fill="${tone}"/>`;
}

function town(r, x0, x1, baseY, unit, tone, lightsShare) {
  // A small town on the far shore: blocks, a few pitched roofs, one tower.
  let s = "", lit = "", refl = "";
  let x = x0;
  while (x < x1) {
    const bw = unit * (1.2 + r() * 2.2), bh = unit * (1 + r() * 2.4);
    const tower = r() < 0.08;
    const h = tower ? unit * 5 : bh;
    s += `<rect x="${x.toFixed(1)}" y="${(baseY - h).toFixed(1)}" width="${bw.toFixed(1)}" height="${h.toFixed(1)}"/>`;
    if (!tower && r() < 0.45) s += `<path d="M${x - unit * 0.1},${baseY - h} L${x + bw / 2},${baseY - h - unit * 0.9} L${x + bw + unit * 0.1},${baseY - h} Z"/>`;
    if (tower) s += `<path d="M${x},${baseY - h} L${x + bw / 2},${baseY - h - unit * 1.6} L${x + bw},${baseY - h} Z"/>`;
    if (lightsShare > 0) {
      for (let wy = baseY - h + unit * 0.45; wy < baseY - unit * 0.3; wy += unit * 0.62)
        for (let wx = x + unit * 0.3; wx < x + bw - unit * 0.3; wx += unit * 0.55)
          if (r() < lightsShare) {
            lit += `<rect x="${wx.toFixed(1)}" y="${wy.toFixed(1)}" width="${(unit * 0.22).toFixed(1)}" height="${(unit * 0.3).toFixed(1)}"/>`;
            if (r() < 0.5) refl += `<rect x="${wx.toFixed(1)}" y="${(baseY + (baseY - wy) * 0.5 + unit * 0.2).toFixed(1)}" width="${(unit * 0.22).toFixed(1)}" height="${(unit * (0.8 + r() * 1.6)).toFixed(1)}"/>`;
          }
    }
    x += bw + unit * (0.05 + r() * 0.5);
  }
  return { blocks: `<g fill="${tone}">${s}</g>`, lit, refl };
}

/* ---------- people (only in the butler's morning) ---------- */
// Drawn in a 100-unit-tall frame, feet at y=0, facing right; flip with scale(-1,1).
const SKIN = ["#C68E6A", "#8D5B3E", "#E0B08C", "#A8714F"];
const butler = (s) => `
<g>
  <ellipse cx="2" cy="0" rx="20" ry="2.6" fill="#2F4A33" opacity=".22"/>
  <path d="M-6,-50 L-9,-1 L-2,-1 L1,-36 L5,-1 L12,-1 L7,-50 Z" fill="#23272D"/>
  <path d="M-10,-1 L-1,-1 L-1,1 L-11,1 Z M4,-1 L14,-1 L14,1 L4,1 Z" fill="#14171A"/>
  <path d="M-9,-84 C-12,-70 -12,-58 -10,-50 L-14,-34 L-8,-36 L-5,-50 L8,-50 C9,-62 9,-74 6,-84 Z" fill="#23272D"/>
  <path d="M-1,-84 L5,-84 L2,-64 Z" fill="#F4F1EA"/>
  <path d="M0,-83 L4,-83 L2,-80 Z" fill="#14171A"/>
  <rect x="-1.6" y="-90" width="4.4" height="6.5" rx="1.5" fill="${s}"/>
  <circle cx="1" cy="-95" r="6.4" fill="${s}"/>
  <path d="M-5.4,-96 C-5.6,-102.5 7.2,-103 7.4,-96.5 C5,-99.5 -2,-99.5 -5.4,-96 Z" fill="#2B2420"/>
  <path d="M4,-80 C10,-74 12,-68 11,-62 L22,-62 L22,-58.6 L8,-58.6 C6,-64 4,-70 2,-76 Z" fill="#23272D"/>
  <circle cx="22.6" cy="-60.4" r="2" fill="${s}"/>
  <rect x="8" y="-64.6" width="30" height="2.4" rx="1.2" fill="#C9C3B8"/>
  <rect x="10.5" y="-70" width="4.6" height="5.4" rx=".8" fill="#F8DCD8" transform="rotate(-8 12.8 -67.3)"/>
  <rect x="15.6" y="-70.4" width="4.6" height="5.8" rx=".8" fill="#D9E8F5" transform="rotate(-3 17.9 -67.5)"/>
  <rect x="20.7" y="-70.2" width="4.6" height="5.6" rx=".8" fill="#F9DFCD" transform="rotate(2 23 -67.4)"/>
  <rect x="25.8" y="-70" width="4.6" height="5.4" rx=".8" fill="#F2E8C9" transform="rotate(6 28.1 -67.3)"/>
  <rect x="30.9" y="-69.6" width="4.6" height="5" rx=".8" fill="#D5EEDF" transform="rotate(10 33.2 -67.1)"/>
</g>`;

const reader = (s, shirt) => `
<g>
  <ellipse cx="10" cy="0" rx="26" ry="3" fill="#2F4A33" opacity=".22"/>
  <path d="M-4,-2 L26,-2 C30,-2 32,-6 30,-10 L22,-26 C20,-30 15,-30 13,-26 L10,-16 L-2,-16 Z" fill="#33414D"/>
  <path d="M8,-2 L34,-2 C38,-2 38,-7 34,-8 L22,-12 Z" fill="#2A3640"/>
  <path d="M-6,-14 C-8,-30 -6,-44 -2,-50 L10,-48 C13,-40 12,-28 10,-16 Z" fill="${shirt}"/>
  <circle cx="4" cy="-56" r="6.6" fill="${s}"/>
  <path d="M-2.6,-57 C-3.4,-64.4 10,-65.4 10.6,-58 C8,-61 1,-61.5 -2.6,-57 Z" fill="#1E1A17"/>
  <path d="M8,-40 L22,-34 L19,-31 L6,-35 Z" fill="${shirt}"/>
  <path d="M15,-41 L27,-31 L22,-27 L11,-37 Z" fill="#F4F1EA"/>
  <path d="M15,-41 L18,-30 L22,-27 L11,-37 Z" fill="#E3DED5"/>
  <circle cx="22" cy="-31" r="1.8" fill="${s}"/>
</g>`;

const painter = (s, shirt) => `
<g>
  <ellipse cx="14" cy="0" rx="30" ry="2.8" fill="#2F4A33" opacity=".22"/>
  <path d="M-5,-48 L-7,-1 L0,-1 L2,-34 L4,-1 L11,-1 L7,-48 Z" fill="#3B4650"/>
  <path d="M-8,-1 L1,-1 L1,1 L-9,1 Z M3,-1 L12,-1 L12,1 L3,1 Z" fill="#1F262B"/>
  <path d="M-8,-82 C-11,-68 -10,-56 -7,-46 L8,-46 C10,-58 10,-72 6,-82 Z" fill="${shirt}"/>
  <path d="M5,-78 C12,-74 16,-70 19,-66 L17,-63 C13,-66 8,-70 3,-72 Z" fill="${shirt}"/>
  <circle cx="19.5" cy="-64.5" r="1.9" fill="${s}"/>
  <path d="M19,-64 L25,-74" stroke="#4A5059" stroke-width="1.1" stroke-linecap="round"/>
  <rect x="-2" y="-89" width="4.6" height="6.5" rx="1.5" fill="${s}"/>
  <circle cx="0.6" cy="-94" r="6.4" fill="${s}"/>
  <path d="M-6,-93 C-7,-104 9,-104 7.4,-95 C9,-89 7.8,-84 6,-82 C6,-88 4,-92 0,-94 C-3,-94 -5,-92 -6,-88 Z" fill="#2B2420"/>
  <path d="M24,-1 L31,-70 M44,-1 L35,-70 M33.4,-70 L36,-1" stroke="#7A5A3E" stroke-width="1.6" stroke-linecap="round"/>
  <rect x="22" y="-76" width="24" height="18" fill="#FAF8F4" stroke="#7A5A3E" stroke-width="1"/>
  <rect x="24" y="-74" width="20" height="7" fill="#C4DCEF"/>
  <path d="M24,-67 L29,-71 L34,-68 L39,-72 L44,-68 L44,-64 L24,-64 Z" fill="#7F9AA8"/>
  <rect x="24" y="-64" width="20" height="4" fill="#9FC48E"/>
</g>`;

const runner = (s, shirt) => `
<g>
  <ellipse cx="2" cy="0" rx="14" ry="2.2" fill="#2F4A33" opacity=".2"/>
  <path d="M-2,-48 L-14,-26 L-22,-20 L-19,-17 L-9,-23 L2,-40 Z" fill="#2E3B44"/>
  <path d="M2,-48 L10,-28 L6,-2 L12,-2 L16,-28 L8,-50 Z" fill="#2E3B44"/>
  <path d="M5,-2 L15,-2 L15,0.6 L4,0.6 Z" fill="#F4F1EA"/>
  <path d="M-6,-82 C-8,-70 -6,-58 -3,-46 L9,-48 C10,-60 9,-72 5,-82 Z" fill="${shirt}"/>
  <path d="M4,-78 L14,-66 L22,-70 L23,-67 L13,-61 L1,-72 Z" fill="${s}"/>
  <path d="M-4,-78 L-14,-64 L-10,-56 L-7,-58 L-9,-64 L-1,-72 Z" fill="${s}"/>
  <rect x="-1" y="-89" width="4.4" height="6" rx="1.5" fill="${s}"/>
  <circle cx="2" cy="-94" r="6.2" fill="${s}"/>
  <path d="M-4,-94 C-4.6,-101.4 8.6,-102 8.2,-95.4 C5,-98 0,-98 -4,-94 Z" fill="#1E1A17"/>
</g>`;

const friends = (s1, s2, c1, c2) => `
<g>
  <ellipse cx="0" cy="0" rx="36" ry="3" fill="#2F4A33" opacity=".22"/>
  <rect x="-34" y="-30" width="68" height="4" rx="1" fill="#8A6A4A"/>
  <rect x="-34" y="-46" width="68" height="3.4" rx="1" fill="#8A6A4A"/>
  <rect x="-34" y="-39" width="68" height="3.4" rx="1" fill="#8A6A4A"/>
  <path d="M-30,-26 L-30,0 M30,-26 L30,0 M-30,-46 L-30,-30 M30,-46 L30,-30" stroke="#5E4732" stroke-width="2.4"/>
  <path d="M-22,-30 L-8,-30 L-6,-1 L-11,-1 L-13,-25 L-22,-25 Z" fill="#33414D"/>
  <path d="M-24,-30 C-26,-44 -24,-56 -20,-62 L-9,-60 C-7,-50 -8,-40 -10,-30 Z" fill="${c1}"/>
  <circle cx="-14" cy="-68" r="6.2" fill="${s1}"/>
  <path d="M-20,-68 C-21,-76 -7,-77 -7.6,-69 C-9,-63 -9,-60 -11,-58 C-11,-64 -12,-67 -14,-68 C-17,-68 -19,-66 -20,-62 Z" fill="#2B2420"/>
  <path d="M8,-30 L22,-30 L22,-25 L13,-25 L11,-1 L6,-1 Z" fill="#3B4650"/>
  <path d="M10,-30 C8,-40 9,-52 12,-60 L23,-62 C26,-54 26,-42 24,-30 Z" fill="${c2}"/>
  <path d="M12,-56 L2,-50 L-2,-53 L-1,-50 L11,-46 Z" fill="${s2}"/>
  <circle cx="17" cy="-68" r="6.2" fill="${s2}"/>
  <path d="M11,-69 C10.6,-76 24,-77 23.4,-69.6 C20,-72 15,-72 11,-69 Z" fill="#1E1A17"/>
</g>`;

/* ---------- one picture ---------- */
function scene(name, W, H, tall) {
  const P = HOURS[name];
  const r = rng(tall ? 1729 : 271828);
  const horizon = H * (tall ? 0.47 : 0.565);
  const lakeBottom = H * (tall ? 0.6 : 0.715);
  const sx = P.sun.x * W * (tall ? 1 : 1), sy = P.sun.y * H * (tall ? 0.92 : 1);
  const span = tall ? 0.55 : 1; // the tall frame shows a narrower slice of the same hills
  const parts = [];

  // sky
  parts.push(`<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">${P.sky.map((c, i) => `<stop offset="${P.at[i]}" stop-color="${c}"/>`).join("")}</linearGradient>
<rect width="${W}" height="${horizon + 2}" fill="url(#sky)"/>`);

  // stars
  if (P.stars) {
    let st = "";
    for (let i = 0; i < (tall ? 160 : 260); i++) {
      const x = r() * W, y = r() * horizon * 0.8, rr = r() < 0.08 ? 1.6 + r() : 0.5 + r() * 0.9;
      st += `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${rr.toFixed(2)}" opacity="${(0.35 + r() * 0.6).toFixed(2)}"/>`;
    }
    parts.push(`<g fill="#EEEBE5">${st}</g>`);
  }

  // sun or moon glow
  const gR = Math.max(W, H) * P.sun.size;
  parts.push(`<radialGradient id="glow" cx="${sx}" cy="${sy}" r="${gR}" gradientUnits="userSpaceOnUse">
  <stop offset="0" stop-color="${P.sun.glow}" stop-opacity="${P.sun.glowA}"/><stop offset=".35" stop-color="${P.sun.glow}" stop-opacity="${P.sun.glowA * 0.35}"/><stop offset="1" stop-color="${P.sun.glow}" stop-opacity="0"/></radialGradient>
<rect width="${W}" height="${horizon}" fill="url(#glow)"/>`);
  const disc = P.sun.r * Math.min(W, H) * (tall ? 1.5 : 1);
  if (P.sun.moon) {
    parts.push(`<circle cx="${sx}" cy="${sy}" r="${disc}" fill="${P.sun.core}"/><circle cx="${sx + disc * 0.38}" cy="${sy - disc * 0.18}" r="${disc * 0.92}" fill="${P.sky[1]}" opacity=".0"/>`);
  } else {
    parts.push(`<circle cx="${sx}" cy="${sy}" r="${disc}" fill="${P.sun.core}" opacity=".95"/>`);
  }

  // clouds: long soft banks, blurred, never puffs
  let cl = "";
  for (let i = 0; i < (tall ? 7 : 9); i++) {
    const cy = horizon * (0.12 + r() * 0.62), cx = r() * W, len = W * (0.12 + r() * 0.26);
    for (let k = 0; k < 5; k++)
      cl += `<ellipse cx="${(cx + (k - 2) * len * 0.22 + r() * 30).toFixed(1)}" cy="${(cy + (r() - 0.5) * 10).toFixed(1)}" rx="${(len * (0.22 + r() * 0.2)).toFixed(1)}" ry="${(H * (0.006 + r() * 0.012)).toFixed(1)}"/>`;
  }
  parts.push(`<filter id="soft" x="-20%" y="-200%" width="140%" height="500%"><feGaussianBlur stdDeviation="${(H * 0.006).toFixed(1)}"/></filter>
<g fill="${P.clouds}" opacity="${P.cloudA}" filter="url(#soft)">${cl}</g>`);

  // ranges, far to near; each fades into mist at its foot
  const layers = [
    { seed: 7, base: horizon - H * 0.02, amp: H * 0.3, freq: 1.5 * span, sharp: 0.75, t: 0.84, fuzz: 0 },
    { seed: 23, base: horizon - H * 0.01, amp: H * 0.19, freq: 2.6 * span, sharp: 0.5, t: 0.68, fuzz: 0 },
    { seed: 37, base: horizon + H * 0.004, amp: H * 0.11, freq: 3.8 * span, sharp: 0.25, t: 0.5, fuzz: H * 0.004 },
    { seed: 53, base: horizon + H * 0.006, amp: H * 0.055, freq: 5.5 * span, sharp: 0.05, t: 0.32, fuzz: H * 0.005 },
  ];
  const ridgePaths = [];
  layers.forEach((L, i) => {
    const pts = ridgeLine(L.seed, W, L.base, L.amp, L.freq, L.sharp, 4);
    if (L.fuzz) { const fz = fbm(L.seed + 999, 3); pts.forEach((pt) => { pt[1] -= L.fuzz * Math.pow(fz(pt[0] / 26), 2) * 1.6; }); }
    const top = mix(P.ridge, P.haze, L.t);
    const foot = mix(P.ridge, P.haze, Math.min(1, L.t + 0.22));
    const d = pathOf(pts, horizon + 1);
    ridgePaths.push({ d, top, foot });
    parts.push(`<linearGradient id="r${i}" x1="0" y1="${Math.min(...pts.map((p) => p[1]))}" x2="0" y2="${horizon}" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="${top}"/><stop offset="1" stop-color="${foot}"/></linearGradient>
<path d="${d}" fill="url(#r${i})"/>
<path d="${pathOf(pts)}" fill="none" stroke="${P.rim}" stroke-opacity="${(P.rimA * (1 - i * 0.18)).toFixed(2)}" stroke-width="${(H * 0.0014).toFixed(2)}"/>`);
  });

  // far shore: cypresses and the town
  let shore = "";
  const shoreTone = mix(P.ridge, P.haze, 0.3);
  for (let i = 0; i < (tall ? 10 : 16); i++) {
    const x = r() * W, h = H * (0.012 + r() * 0.02);
    if (Math.abs(x - W * 0.42) < W * 0.12) continue;
    shore += cypress(x, horizon + 1, h, shoreTone);
  }
  const T = town(r, W * (tall ? 0.18 : 0.31), W * (tall ? 0.62 : 0.5), horizon + 1, H * (tall ? 0.0055 : 0.0085), mix(P.ridge, P.haze, 0.38), P.lights);
  parts.push(shore + T.blocks + (T.lit ? `<g fill="#F4D79E">${T.lit}</g>` : ""));

  // the lake: the sky upside down, the hills mirrored, ripples and the sun's path
  parts.push(`<linearGradient id="lake" x1="0" y1="${horizon}" x2="0" y2="${lakeBottom}" gradientUnits="userSpaceOnUse">${P.lake.map((c, i) => `<stop offset="${i / (P.lake.length - 1)}" stop-color="${c}"/>`).join("")}</linearGradient>
<rect y="${horizon}" width="${W}" height="${lakeBottom - horizon + 4}" fill="url(#lake)"/>
<clipPath id="lk"><rect y="${horizon}" width="${W}" height="${lakeBottom - horizon + 4}"/></clipPath>
<filter id="wet"><feGaussianBlur stdDeviation="${(H * 0.0016).toFixed(1)},${(H * 0.003).toFixed(1)}"/></filter>
<g clip-path="url(#lk)" opacity=".42" filter="url(#wet)" transform="translate(0 ${2 * horizon}) scale(1 -1)">${ridgePaths.map((p) => `<path d="${p.d}" fill="${p.foot}"/>`).join("")}</g>`);
  let rip = "";
  for (let i = 0; i < (tall ? 70 : 120); i++) {
    const y = horizon + (lakeBottom - horizon) * Math.pow(r(), 1.4), x = r() * W, len = W * (0.01 + r() * 0.05) * (1 + (y - horizon) / (lakeBottom - horizon));
    rip += `<rect x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${len.toFixed(1)}" height="${(1 + r() * 1.4).toFixed(1)}" opacity="${(0.12 + r() * 0.25).toFixed(2)}"/>`;
  }
  parts.push(`<g fill="${P.sky[2]}">${rip}</g>`);
  if (!P.stars || P.sun.moon) {
    let path = "";
    const pathX = sx;
    for (let i = 0; i < (tall ? 40 : 60); i++) {
      const y = horizon + (lakeBottom - horizon) * Math.pow(r(), 1.2), spread = W * 0.012 + (y - horizon) * 0.25;
      const x = pathX + (r() - 0.5) * 2 * spread, len = W * (0.006 + r() * 0.03);
      path += `<rect x="${(x - len / 2).toFixed(1)}" y="${y.toFixed(1)}" width="${len.toFixed(1)}" height="${(1 + r() * 1.6).toFixed(1)}" opacity="${(0.3 + r() * 0.5).toFixed(2)}"/>`;
    }
    parts.push(`<g fill="${P.sun.core}">${path}</g>`);
  }
  if (T.refl) parts.push(`<g fill="#F4D79E" opacity=".45" filter="url(#wet)">${T.refl}</g>`);

  // the near shore: a lawn that rises toward us, a path along the water
  const landTop = ridgeLine(71, W, lakeBottom + H * 0.01, H * 0.035, 2.5, 0, 8);
  parts.push(`<linearGradient id="land" x1="0" y1="${lakeBottom}" x2="0" y2="${H}" gradientUnits="userSpaceOnUse">${P.land.map((c, i) => `<stop offset="${i / (P.land.length - 1)}" stop-color="${c}"/>`).join("")}</linearGradient>
<path d="${pathOf(landTop, H + 2)}" fill="url(#land)"/>`);
  const pathY = (x) => lakeBottom + H * (tall ? 0.05 : 0.045) + Math.sin((x / W) * Math.PI * 1.3 + 0.6) * H * 0.012;
  const ptsA = [], ptsB = [];
  for (let x = -10; x <= W + 10; x += 10) { ptsA.push([x, pathY(x) - H * 0.008]); ptsB.push([x, pathY(x) + H * 0.008 + (x / W) * H * 0.006]); }
  parts.push(`<path d="${"M" + ptsA.map((p) => p.join(",")).join("L") + "L" + ptsB.reverse().map((p) => p.join(",")).join("L") + "Z"}" fill="${mix(P.land[0], name === "night" ? "#2A3A44" : "#F2E8C9", 0.55)}" opacity=".8"/>`);

  // trees that frame the view
  const sunX = sx;
  const treeSpots = tall
    ? [[0.0, 0.9, 0.32, "oak"], [0.99, 0.82, 0.26, "oak"], [0.85, 0.665, 0.13, "poplar"], [0.89, 0.67, 0.11, "poplar"]]
    : [[0.05, 0.96, 0.36, "oak"], [0.96, 0.91, 0.32, "oak"], [0.865, 0.79, 0.21, "poplar"], [0.895, 0.795, 0.18, "poplar"], [0.585, 0.738, 0.075, "oak"]];
  // soft light on the lawn, and each tree's shadow thrown away from the sun
  const lit = name === "night" ? "#2A3A44" : "#FFF6D6";
  let lawn = "";
  for (let i = 0; i < (tall ? 4 : 6); i++) lawn += `<ellipse cx="${(r() * W).toFixed(1)}" cy="${(lakeBottom + (H - lakeBottom) * (0.3 + r() * 0.6)).toFixed(1)}" rx="${(W * (tall ? 0.3 + r() * 0.3 : 0.08 + r() * 0.14)).toFixed(1)}" ry="${(H * (0.012 + r() * 0.02)).toFixed(1)}"/>`;
  parts.push(`<filter id="mist" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${(H * 0.012).toFixed(1)}"/></filter>
<g fill="${lit}" opacity="${name === "night" ? 0.18 : 0.12}" filter="url(#mist)">${lawn}</g>`);
  const away = -Math.sign(sunX - W / 2) || 1;
  parts.push(`<g fill="${P.land[2]}" opacity=".35" filter="url(#mist)">` + treeSpots.map(([tx, ty, ts]) => `<ellipse cx="${(tx * W + away * ts * H * 0.35).toFixed(1)}" cy="${(ty * H).toFixed(1)}" rx="${(ts * H * 0.55).toFixed(1)}" ry="${(ts * H * 0.07).toFixed(1)}"/>`).join("") + "</g>");
  // shrubs along the water, with a few flowers in the site's fills by day
  const fl = name === "night" ? null : ["#F8DCD8", "#F9DFCD", "#F2E8C9", "#FFFFFF", "#F0B8B0"];
  const shrubTone = mix(P.tree, P.treeLit, 0.25);
  parts.push(shrubs(r, W * 0.12, W * 0.26, lakeBottom + H * 0.018, H * 0.03, shrubTone, P.treeLit, fl));
  parts.push(shrubs(r, W * 0.7, W * 0.83, lakeBottom + H * 0.02, H * 0.028, shrubTone, P.treeLit, fl));
  treeSpots.forEach(([tx, ty, ts, kind], i) => parts.push(trees(r, tx * W, ty * H, ts * H, P.tree, P.treeLit, sunX, `${name}${i}`, kind)));

  // people, in the morning only
  if (name === "butler") {
    const u = H * (tall ? 0.0014 : 0.0016);
    const put = (x, y, sc, g, flip) => `<g transform="translate(${(x * W).toFixed(1)} ${(y * H).toFixed(1)}) scale(${flip ? -sc * u : sc * u} ${sc * u})">${g}</g>`;
    const ppl = tall
      ? [
          put(0.13, 0.86, 1.0, reader(SKIN[0], "#2E5574")),
          put(0.5, 0.85, 1.12, butler(SKIN[1]), true),
          put(0.42, 0.655, 0.5, runner(SKIN[2], "#2D5A43")),
          put(0.77, 0.73, 0.78, painter(SKIN[3], "#84452A")),
          put(0.66, 0.96, 1.05, friends(SKIN[2], SKIN[1], "#66551F", "#893A3A")),
        ]
      : [
          put(0.105, 0.93, 1.2, reader(SKIN[0], "#2E5574")),
          put(0.3, 0.9, 1.3, butler(SKIN[1]), true),
          put(0.5, 0.775, 0.6, runner(SKIN[2], "#2D5A43")),
          put(0.68, 0.81, 0.95, painter(SKIN[3], "#84452A")),
          put(0.84, 0.95, 1.15, friends(SKIN[2], SKIN[1], "#66551F", "#893A3A")),
        ];
    parts.push(ppl.join(""));
  }

  // grain, so wide gradients never band, and a soft edge
  parts.push(`<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".85" numOctaves="2" seed="7" stitchTiles="stitch"/><feColorMatrix values="0 0 0 0 .5  0 0 0 0 .5  0 0 0 0 .5  0 0 0 .55 0"/></filter>
<rect width="${W}" height="${H}" filter="url(#grain)" opacity=".16" style="mix-blend-mode:overlay"/>
<radialGradient id="vig" cx=".5" cy=".45" r=".75"><stop offset=".6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="${name === "night" ? 0.25 : 0.1}"/></radialGradient>
<rect width="${W}" height="${H}" fill="url(#vig)"/>`);

  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${parts.join("\n")}</svg>`;
}

/* ---------- the wall's horizons ---------- */
function horizons() {
  const W = 400, H = 90;
  const sets = [101, 202, 303, 404, 505, 606, 707, 808, 909, 1010].map((seed) =>
    [0, 1, 2].map((k) => pathOf(ridgeLine(seed + k * 13, W, H - 6 - (2 - k) * 14 + k * 4, 26 - k * 7, 2.4 + k * 1.3, 0.35 - k * 0.12, 8).map(([x, y]) => [x, y]), H)));
  return `// Written by scripts/scenery.mjs from the same ridge function as the scenery. Do not edit.
// Each entry is three ridges, far to near, in a 400 x 90 box.
export const HORIZONS: [string, string, string][] = ${JSON.stringify(sets, null, 0)};
`;
}

/* ---------- run ---------- */
const JOBS = [
  ...["dawn", "morning", "day", "dusk", "night"].flatMap((n) => [
    { name: n, file: `${n}-wide`, W: 2400, H: 1500, out: [[1600, 1000]] },
    { name: n, file: `${n}-tall`, W: 1080, H: 1920, tall: true, out: [[810, 1440]] },
  ]),
  { name: "butler", file: "morning-butler-wide", W: 2400, H: 1500, out: [[1600, 1000], [2400, 1500]] },
  { name: "butler", file: "morning-butler-tall", W: 1080, H: 1920, tall: true, out: [[1080, 1920]] },
].filter((j) => !ONLY.length || ONLY.some((o) => j.file.startsWith(o)));

mkdirSync(OUT, { recursive: true });
mkdirSync(TMP, { recursive: true });
writeFileSync(join(ROOT, "src/content/horizons.gen.ts"), horizons());

const { chromium } = require("playwright");
const browser = await chromium.launch();
const page = await browser.newPage();
for (const j of JOBS) {
  const svg = scene(j.name, j.W, j.H, j.tall);
  writeFileSync(join(TMP, `${j.file}.svg`), svg);
  await page.setViewportSize({ width: j.W, height: j.H });
  await page.setContent(`<!doctype html><style>html,body{margin:0;background:#000}svg{display:block}</style>${svg}`);
  await page.screenshot({ path: join(TMP, `${j.file}.png`), clip: { x: 0, y: 0, width: j.W, height: j.H } });
  const sizes = j.out.map(([w, h]) => `${w}x${h}`).join(",");
  execFileSync("python3", [join(ROOT, "scripts/scenery.py"), join(TMP, `${j.file}.png`), OUT, j.file, sizes], { stdio: "inherit" });
}
await browser.close();
if (!process.env.KEEP) rmSync(TMP, { recursive: true, force: true });
