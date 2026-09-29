// The landscape at the top of Today, drawn in the popup (ADR-0094, ADR-0095).
//
// **A port of `app/lib/design/scene.dart`, not a second design.** The core
// composes the scene (`brain.scene`) - a mountain per path, a tree per concept
// at its temperature, mist for what is slipping, a lantern per piece of
// today's work, a cloud per five cards due, the season and the hour's light -
// and this file only draws what it was told, with the phone's own shapes and
// the phone's own colours for every hour. When the two disagree, the phone's
// painter is right and this one is stale.
//
// **Still, always.** The phone lets clouds drift and petals fall (ADR-0095 says
// motion is the phone's alone), so this is the phone's first instant: the
// picture its camera photographs.
//
// Two kinds of thing, kept apart as the phone keeps them:
//   - the stage (sky, ranges, lake, hills, grass) - the hour's colour, and
//     nothing about the reader;
//   - the facts (mountains, trees, mist, lanterns, clouds, the moon) - each
//     one proven by the log, and the only colour a fact carries is a
//     temperature, read from the popup's own `--t-*` tokens.

/** The same hash the sky, the phone and the core's layout use. */
export function hashToUnit(text, salt) {
  let hash = 2166136261 ^ salt;
  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  return ((hash >>> 0) % 10000) / 10000;
}

/** Where the land lies, as fractions of the stage's height - the phone's `Land`. */
export const LAND = {
  shore: 0.55,
  peakFoot: 0.58,
  peakRise: 0.44,
  farRidge: 0.645,
  nearRidge: 0.785,
  rulerRoom: 5,
};

// ---- colour -------------------------------------------------------------

function rgb(hex) {
  const h = hex.replace("#", "");
  return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)];
}

function hex([r, g, b]) {
  const two = (v) => Math.round(Math.max(0, Math.min(255, v))).toString(16).padStart(2, "0");
  return `#${two(r)}${two(g)}${two(b)}`;
}

/** `Color.lerp`, on `#rrggbb`. */
function mix(a, b, t) {
  const x = rgb(a);
  const y = rgb(b);
  return hex([0, 1, 2].map((i) => x[i] + (y[i] - x[i]) * t));
}

/** A colour at an alpha, as canvas takes it. */
function alpha(c, a) {
  const [r, g, b] = rgb(c);
  return `rgba(${r},${g},${b},${Math.max(0, Math.min(1, a)).toFixed(3)})`;
}

/** Reads any CSS colour the popup's tokens hold into `#rrggbb`. */
export function toHex(css) {
  const s = String(css ?? "").trim();
  if (/^#[0-9a-f]{6}$/i.test(s)) return s.toLowerCase();
  if (/^#[0-9a-f]{3}$/i.test(s)) return `#${[...s.slice(1)].map((c) => c + c).join("")}`.toLowerCase();
  const m = s.match(/rgba?\(\s*([\d.]+)[ ,]+([\d.]+)[ ,]+([\d.]+)/i);
  if (m) return hex([Number(m[1]), Number(m[2]), Number(m[3])]);
  return "#888888";
}

// ---- the hour's colours (the phone's `SkyLook`) -------------------------

const KEYS = [
  [-18, {
    zenith: "#060a1c", mid: "#111c44", horizon: "#2b3a74", glow: "#2b3566",
    cloudLit: "#4a5a94", cloudBody: "#1e2750", cloudShade: "#0f1533", range: "#1a2550",
    peak: "#223062", peakDeep: "#060a1d", lake: "#111a3c", hillFar: "#111834",
    hillNear: "#0a0f22", rim: "#6e83c8", mist: "#3a4676", stone: "#151a30", night: 1,
  }],
  [-8, {
    zenith: "#131c48", mid: "#2f3d7c", horizon: "#7670ac", glow: "#a886c0",
    cloudLit: "#c3a4d2", cloudBody: "#454c88", cloudShade: "#262d5e", range: "#3e4884",
    peak: "#465290", peakDeep: "#161d4a", lake: "#2c3670", hillFar: "#272f60",
    hillNear: "#171c42", rim: "#a698d8", mist: "#7479ae", stone: "#12162f", night: 0.75,
  }],
  [-1, {
    zenith: "#2b4488", mid: "#b07aa4", horizon: "#ffa874", glow: "#ffb872",
    cloudLit: "#ffc593", cloudBody: "#a27ca4", cloudShade: "#5e4e84", range: "#7c6fa2",
    peak: "#786ca0", peakDeep: "#3b3668", lake: "#c88fa6", hillFar: "#4b4376",
    hillNear: "#2b2754", rim: "#ffbe90", mist: "#ddafc0", stone: "#1c1936", night: 0.32,
  }],
  [6, {
    zenith: "#3468b6", mid: "#93a9d8", horizon: "#ffd6a0", glow: "#ffd592",
    cloudLit: "#ffebc8", cloudBody: "#f1ddd2", cloudShade: "#a995b4", range: "#95a5ce",
    peak: "#8391c2", peakDeep: "#4a5a90", lake: "#e2c8b0", hillFar: "#6c7ca8",
    hillNear: "#414e7c", rim: "#ffdca4", mist: "#f4e4d6", stone: "#23283e", night: 0.06,
  }],
  [16, {
    zenith: "#2869c6", mid: "#7fb1e8", horizon: "#e4f0f4", glow: "#fff3d2",
    cloudLit: "#ffffff", cloudBody: "#f7f6f4", cloudShade: "#b9c6de", range: "#9fb9dc",
    peak: "#88a2ce", peakDeep: "#4c6a9e", lake: "#bbd6ee", hillFar: "#7894ba",
    hillNear: "#4c6690", rim: "#fff4da", mist: "#f0f5f9", stone: "#283044", night: 0,
  }],
  [40, {
    zenith: "#1b5dc2", mid: "#5ea2ec", horizon: "#d2eafa", glow: "#ffffff",
    cloudLit: "#ffffff", cloudBody: "#ffffff", cloudShade: "#bdd1ec", range: "#a6c3e4",
    peak: "#8eaad6", peakDeep: "#506fa2", lake: "#a6cef0", hillFar: "#82a2c6",
    hillNear: "#52729a", rim: "#ffffff", mist: "#f2f7fb", stone: "#2a3246", night: 0,
  }],
];

/** The look at a sun `sun` degrees above the horizon, blended between keys. */
export function lookAt(sun) {
  if (sun <= KEYS[0][0]) return KEYS[0][1];
  if (sun >= KEYS[KEYS.length - 1][0]) return KEYS[KEYS.length - 1][1];
  for (let i = 1; i < KEYS.length; i++) {
    const [hi, b] = KEYS[i];
    if (sun <= hi) {
      const [lo, a] = KEYS[i - 1];
      const t = (sun - lo) / (hi - lo);
      const out = {};
      for (const key of Object.keys(a)) {
        out[key] = key === "night" ? a.night + (b.night - a.night) * t : mix(a[key], b[key], t);
      }
      return out;
    }
  }
  return KEYS[KEYS.length - 1][1];
}

// ---- reading the core's answer -----------------------------------------

const STAGES = new Set(["unlit", "seen", "encoded", "mastered", "cooling"]);

/**
 * The core's scene, checked the way `SceneView.parse` checks it: anything
 * malformed is the empty scene, never a throw - a picture is not worth a
 * broken popup.
 */
export function readScene(raw) {
  const d = raw && typeof raw === "object" && !Array.isArray(raw) ? raw : {};
  const unit = (v) => (typeof v === "number" && Number.isFinite(v) ? Math.max(0, Math.min(1, v)) : 0);
  const whole = (v) => (typeof v === "number" && Number.isFinite(v) ? Math.trunc(v) : 0);
  const light = d.light && typeof d.light === "object" ? d.light : {};
  const num = (v, lo, hi, dflt) => (typeof v === "number" && Number.isFinite(v) ? Math.max(lo, Math.min(hi, v)) : dflt);
  return {
    season: typeof d.season === "string" && d.season ? d.season : null,
    peaks: (Array.isArray(d.peaks) ? d.peaks : [])
      .filter((p) => p && typeof p === "object")
      .map((p) => ({
        exam: typeof p.exam === "string" ? p.exam : "",
        x: unit(p.x),
        height: unit(p.height),
        recall: unit(p.recall),
        form: Math.max(0, Math.min(2, whole(p.form))),
      })),
    trees: (Array.isArray(d.trees) ? d.trees : [])
      .filter((t) => t && typeof t === "object")
      .map((t) => ({
        concept: typeof t.concept === "string" ? t.concept : "",
        x: unit(t.x),
        depth: unit(t.depth),
        // Null is a partner's shape with no warmth shared (ADR-0096).
        known: typeof t.stage === "string",
        stage: STAGES.has(t.stage) ? t.stage : "unlit",
      })),
    mist: unit(d.mist),
    lanterns: Math.max(0, Math.min(5, whole(d.lanterns))),
    clouds: Math.max(0, Math.min(6, whole(d.clouds))),
    light: {
      sun: num(light.sun, -90, 90, 60),
      across: num(light.across, 0, 1, 0.5),
    },
  };
}

// ---- the painter --------------------------------------------------------

const DEEP = "#05070f";
const WHITE = "#ffffff";
const LANTERN_LIGHT = "#fff0c8";
const MOON_LIGHT = "#fff7e2";

/**
 * Paints `scene` into `ctx` over a `width` x `height` box.
 *
 * `palette` is `{ ground, unlit, seen, encoded, mastered, cooling }` as
 * `#rrggbb`. `moon` is `{ lit, x, y, r }` in the box's coordinates, or null
 * with no path. Returns what it drew, counted, so a test can hold it to the
 * scene it was given.
 */
export function paintScene(ctx, scene, { width: w, height: h, palette, moon = null }) {
  const drawn = { peaks: 0, trees: 0, lanterns: 0, clouds: 0, moon: false };
  if (!(w > 0 && h > 0)) return drawn;
  const look = lookAt(scene.light.sun);
  const fromRight = look.night > 0.5 ? true : scene.light.across >= 0.5;
  const seed = scene.peaks.length === 0 ? "valley" : scene.peaks.map((p) => p.exam).join("+");
  const horizon = h * LAND.shore;

  ctx.save();
  ctx.lineCap = "round";
  ctx.lineJoin = "round";

  const vertical = (top, bottom, stops) => {
    const g = ctx.createLinearGradient(0, top, 0, bottom);
    for (const [at, colour] of stops) g.addColorStop(at, colour);
    return g;
  };
  const radial = (x, y, r, stops) => {
    const g = ctx.createRadialGradient(x, y, 0, x, y, Math.max(0.01, r));
    for (const [at, colour] of stops) g.addColorStop(at, colour);
    return g;
  };
  const circle = (x, y, r, fill) => {
    ctx.fillStyle = fill;
    ctx.beginPath();
    ctx.arc(x, y, Math.max(0, r), 0, Math.PI * 2);
    ctx.fill();
  };
  const blurred = (sigma, draw) => {
    ctx.save();
    ctx.filter = `blur(${sigma}px)`;
    draw();
    ctx.restore();
  };
  const line = (width, colour) => {
    ctx.lineWidth = width;
    ctx.strokeStyle = colour;
  };

  // ---- the sky ----
  ctx.fillStyle = look.horizon;
  ctx.fillRect(0, 0, w, h);
  ctx.fillStyle = vertical(0, horizon, [[0, look.zenith], [0.58, look.mid], [1, look.horizon]]);
  ctx.fillRect(0, 0, w, horizon);

  // Stars at night: the stage, not concepts - concepts are trees.
  if (look.night > 0.02) {
    const top = horizon * 0.92;
    if (look.night > 0.4) {
      blurred(10, () => {
        ctx.fillStyle = alpha("#b9c4ff", 0.1 * look.night);
        ctx.beginPath();
        ctx.moveTo(-20, top * 0.95);
        ctx.bezierCurveTo(w * 0.3, top * 0.55, w * 0.55, top * 0.2, w + 20, -10);
        ctx.lineTo(w + 20, 18);
        ctx.bezierCurveTo(w * 0.58, top * 0.42, w * 0.34, top * 0.78, -20, top * 1.1);
        ctx.closePath();
        ctx.fill();
      });
    }
    const count = Math.round((w * top) / 260);
    for (let i = 0; i < count; i++) {
      const bright = hashToUnit(`star-${i}`, 17);
      circle(
        hashToUnit(`star-${i}`, 7) * w,
        hashToUnit(`star-${i}`, 13) * top,
        bright > 0.93 ? 1.3 : bright > 0.6 ? 0.8 : 0.55,
        alpha(WHITE, (0.25 + 0.75 * bright) * look.night),
      );
    }
  }

  // The sun, its glow, and its rays when it is low.
  const sun = scene.light.sun;
  if (sun >= -12) {
    const high = Math.max(-0.2, Math.min(1, sun / 62));
    const at = { x: scene.light.across * w, y: horizon - high * (horizon - 6) };
    const strength = sun < 0 ? Math.max(0, Math.min(1, 1 + sun / 12)) : 1;
    const gy = Math.min(at.y, horizon);
    const reach = w * (sun < 14 ? 0.62 : 0.42);
    circle(at.x, gy, reach, radial(at.x, gy, reach, [
      [0, alpha(look.glow, 0.62 * strength)],
      [0.35, alpha(look.glow, 0.18 * strength)],
      [1, alpha(look.glow, 0)],
    ]));
    if (sun >= -1.5) {
      if (sun < 16) {
        const rays = Math.max(0, Math.min(1, 1 - sun / 16));
        for (let i = 0; i < 7; i++) {
          const a = -Math.PI / 2 + (i - 3) * 0.26 + hashToUnit(`ray-${i}`, 3) * 0.08;
          const len = w * (0.55 + hashToUnit(`ray-${i}`, 5) * 0.3);
          ctx.fillStyle = radial(at.x, at.y, len, [[0, alpha(look.glow, 0.16 * rays)], [1, alpha(look.glow, 0)]]);
          ctx.beginPath();
          ctx.moveTo(at.x, at.y);
          ctx.lineTo(at.x + Math.cos(a - 0.035) * len, at.y + Math.sin(a - 0.035) * len);
          ctx.lineTo(at.x + Math.cos(a + 0.035) * len, at.y + Math.sin(a + 0.035) * len);
          ctx.closePath();
          ctx.fill();
        }
      }
      const disc = mix("#ffa160", "#fffbef", Math.max(0, Math.min(1, sun / 22)));
      blurred(6, () => circle(at.x, at.y, 13, alpha(disc, 0.45)));
      circle(at.x, at.y, 7.5, disc);
    }
  }

  // Two far ranges behind the paths' mountains, faded by distance.
  for (let layer = 0; layer < 2; layer++) {
    const base = h * (LAND.shore + 0.01);
    const ridge = h * (layer === 0 ? 0.36 : 0.44);
    const a = hashToUnit(`${seed}/range-${layer}`, 23);
    const b = hashToUnit(`${seed}/range-${layer}`, 29);
    ctx.fillStyle = mix(look.range, look.horizon, layer === 0 ? 0.55 : 0.3);
    ctx.beginPath();
    ctx.moveTo(0, base);
    for (let i = 0; i <= 36; i++) {
      const u = i / 36;
      ctx.lineTo(
        u * w,
        ridge + h * (0.05 * Math.sin(2 * Math.PI * (u * 1.6 + a)) +
          0.03 * Math.sin(2 * Math.PI * (u * 3.9 + b)) +
          0.015 * Math.sin(2 * Math.PI * (u * 9.1 + a + b))),
      );
    }
    ctx.lineTo(w, base);
    ctx.closePath();
    ctx.fill();
  }

  // ---- clouds: one per five cards due; none is a clear sky ----
  const n = scene.clouds;
  const lowest = h * 0.3;
  const highest = 8;
  for (let i = 0; i < n; i++) {
    const key = `cloud-${i}`;
    const scale = 0.75 + 0.55 * hashToUnit(key, 61);
    const span = 92 * scale;
    const start = ((i + 0.5) / n + (hashToUnit(key, 71) - 0.5) * 0.18) * (w + span);
    const x = (start % (w + span)) - span / 2;
    const y = highest + (lowest - highest) * hashToUnit(key, 73);
    cumulus(x, y, scale, key);
    drawn.clouds++;
  }

  function cumulus(bx, by, scale, key) {
    const puffs = 4 + Math.floor(hashToUnit(key, 79) * 4);
    const width = 92 * scale * (0.8 + 0.5 * hashToUnit(key, 89));
    const crown = 0.3 + 0.4 * hashToUnit(key, 97);
    const ovals = [];
    for (let j = 0; j < puffs; j++) {
      const u = (j + 0.5) / puffs;
      const lift = Math.max(0.15, 1 - Math.abs(u - crown) / 0.62);
      const r = scale * (7 + 15 * lift) * (0.75 + 0.5 * hashToUnit(`${key}-${j}`, 83));
      const cx = bx - width / 2 + u * width + (hashToUnit(`${key}-${j}`, 87) - 0.5) * 6;
      const cy = by - r * 0.55 - lift * 8 * scale;
      ovals.push([cx, cy, r]);
      if (lift > 0.8) ovals.push([cx + (hashToUnit(`${key}-${j}`, 91) - 0.5) * r, cy - r * 0.7, r * 0.62]);
    }
    const body = (dx = 0, dy = 0) => {
      ctx.beginPath();
      for (const [cx, cy, r] of ovals) {
        ctx.moveTo(cx + dx + r, cy + dy);
        ctx.arc(cx + dx, cy + dy, r, 0, Math.PI * 2);
      }
    };
    const top = Math.min(...ovals.map(([, cy, r]) => cy - r));
    ctx.save();
    // A flat base: everything below it cut away.
    ctx.beginPath();
    ctx.rect(bx - width, top - 2, width * 2, by - top + 2);
    ctx.clip();
    ctx.fillStyle = vertical(top, by, [[0, look.cloudLit], [0.55, look.cloudBody], [1, look.cloudShade]]);
    body();
    ctx.fill();
    // The lit rim on the light's side: the shade pushed away from the light.
    body();
    ctx.clip();
    const side = fromRight ? 1 : -1;
    blurred(3 * scale, () => {
      ctx.fillStyle = alpha(look.cloudShade, 0.35);
      body(-side * 3 * scale, 2.5 * scale);
      ctx.fill();
    });
    ctx.restore();
  }

  // ---- the land ----
  const peaks = [...scene.peaks].sort((a, b) => b.height - a.height);

  function mountain(cx, foot, rise, form, id) {
    const bw = rise * (form === 2 ? 2.6 : 1.9);
    const lean = (hashToUnit(id, 19) - 0.5) * 0.12 * bw;
    ctx.moveTo(cx - bw, foot);
    if (form === 1) {
      const a = cx - 0.18 * bw + lean;
      const b = cx + 0.26 * bw + lean;
      ctx.bezierCurveTo(cx - 0.7 * bw, foot - 0.1 * rise, a - 0.2 * bw, foot - 0.8 * rise, a, foot - rise);
      ctx.quadraticCurveTo((a + b) / 2, foot - 0.62 * rise, b, foot - 0.84 * rise);
      ctx.bezierCurveTo(b + 0.22 * bw, foot - 0.62 * rise, cx + 0.7 * bw, foot - 0.08 * rise, cx + bw, foot);
    } else if (form === 2) {
      const steps = [[-0.78, 0.46], [-0.46, 0.86], [-0.14, 0.66], [0.2, 1.0], [0.52, 0.7], [0.8, 0.4]];
      let last = [cx - bw, foot];
      for (const [dx, dy] of steps) {
        const next = [cx + dx * bw + lean, foot - dy * rise];
        ctx.quadraticCurveTo((last[0] + next[0]) / 2, Math.min(last[1], next[1]) - rise * 0.06, next[0], next[1]);
        last = next;
      }
      ctx.quadraticCurveTo(cx + 0.92 * bw, foot - 0.14 * rise, cx + bw, foot);
    } else {
      const top = cx + lean;
      ctx.bezierCurveTo(cx - 0.55 * bw, foot - 0.1 * rise, top - 0.14 * bw, foot - 0.86 * rise, top - 0.07 * bw, foot - rise);
      ctx.lineTo(top + 0.07 * bw, foot - rise);
      ctx.bezierCurveTo(top + 0.14 * bw, foot - 0.86 * rise, cx + 0.55 * bw, foot - 0.1 * rise, cx + bw, foot);
    }
    return bw;
  }

  for (const peak of peaks) {
    const foot = h * LAND.peakFoot;
    const rise = Math.max(18, peak.height * h * LAND.peakRise);
    const cx = peak.x * w;
    const top = mix(look.peak, look.peakDeep, 0.25 + 0.75 * peak.recall);
    ctx.fillStyle = vertical(foot - rise, foot, [[0, top], [1, mix(top, look.horizon, 0.55)]]);
    ctx.beginPath();
    const bw = mountain(cx, foot, rise, peak.form, peak.exam);
    ctx.closePath();
    ctx.fill();

    ctx.save();
    ctx.beginPath();
    mountain(cx, foot, rise, peak.form, peak.exam);
    ctx.closePath();
    ctx.clip();
    // The side away from the light, in shade, folding at the summit.
    const g = ctx.createLinearGradient(cx - bw, 0, cx + bw, 0);
    const deep = alpha(look.peakDeep, 0.34);
    // `withValues(alpha: 0.22)` on the phone sets the alpha, not a share of it.
    const soft = alpha(look.peakDeep, 0.22);
    const clear = alpha(look.peakDeep, 0);
    const sunlit = alpha(look.rim, 0.1 + 0.12 * look.night);
    const stops = fromRight ? [deep, soft, clear, sunlit] : [sunlit, clear, soft, deep];
    [0, 0.44, 0.56, 1].forEach((at, i) => g.addColorStop(at, stops[i]));
    ctx.fillStyle = g;
    ctx.fillRect(cx - bw, foot - rise - 4, 2 * bw, rise + 4);
    // Gullies, the strokes that say rock rather than paper.
    line(0.9, alpha(look.peakDeep, 0.1 + 0.1 * peak.recall));
    for (let i = 0; i < 4; i++) {
      const a = hashToUnit(`${peak.exam}-g${i}`, 3);
      const b = hashToUnit(`${peak.exam}-g${i}`, 5);
      const side = (a - 0.5) * 1.6;
      const from = cx + side * 0.3 * bw;
      const start = foot - rise * (0.78 - 0.3 * Math.abs(side));
      const length = rise * (0.22 + 0.3 * b);
      ctx.beginPath();
      ctx.moveTo(from, start);
      ctx.quadraticCurveTo(from + side * 0.1 * bw + (b - 0.5) * 6, start + length * 0.5, from + side * 0.22 * bw, start + length);
      ctx.stroke();
    }
    if (scene.season === "winter") {
      ctx.fillStyle = mix(look.rim, WHITE, 0.6);
      ctx.beginPath();
      ctx.moveTo(0, foot - rise - 4);
      ctx.lineTo(w, foot - rise - 4);
      for (let i = 24; i >= 0; i--) {
        ctx.lineTo((w * i) / 24, foot - rise * (0.66 + 0.08 * hashToUnit(`${peak.exam}-snow-${i}`, 7)));
      }
      ctx.closePath();
      ctx.fill();
    }
    ctx.restore();
    // The ridge picked out in light.
    line(1, alpha(look.rim, 0.25 + 0.35 * peak.recall));
    ctx.beginPath();
    mountain(cx, foot, rise, peak.form, peak.exam);
    ctx.stroke();
    drawn.peaks++;
  }

  // ---- the lake, holding the mountains upside down ----
  {
    const shore = h * LAND.shore;
    const bottom = h * (LAND.farRidge + 0.06);
    ctx.fillStyle = vertical(shore, bottom, [[0, mix(look.lake, look.horizon, 0.35)], [1, mix(look.lake, look.mid, 0.35)]]);
    ctx.fillRect(0, shore, w, bottom - shore);
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, shore, w, bottom - shore);
    ctx.clip();
    ctx.save();
    ctx.translate(0, 2 * shore);
    ctx.scale(1, -1);
    for (const peak of peaks) {
      const rise = Math.max(18, peak.height * h * LAND.peakRise);
      ctx.fillStyle = alpha(mix(look.peak, look.peakDeep, 0.25 + 0.75 * peak.recall), 0.32);
      ctx.beginPath();
      mountain(peak.x * w, shore, rise * 0.9, peak.form, peak.exam);
      ctx.closePath();
      ctx.fill();
    }
    ctx.restore();
    let column = null;
    let gleam = null;
    if (sun > -3 && sun < 30) {
      column = scene.light.across * w;
      gleam = look.glow;
    } else if (look.night > 0.5 && moon && moon.lit > 0.05) {
      column = moon.x;
      gleam = "#fff4d6";
    }
    if (column !== null) {
      const cy = shore + (bottom - shore) * 0.45;
      const rx = 17;
      const ry = ((bottom - shore) * 1.3) / 2;
      ctx.save();
      ctx.translate(column, cy);
      ctx.scale(1, ry / rx);
      circle(0, 0, rx, radial(0, 0, rx, [[0, alpha(gleam, 0.38)], [1, alpha(gleam, 0)]]));
      ctx.restore();
      for (let i = 0; i < 12; i++) {
        const v = hashToUnit(`gleam-${i}`, 3);
        const y = shore + 2 + v * (bottom - shore - 3);
        const half = 1.5 + 5 * v * hashToUnit(`gleam-${i}`, 5);
        const off = (hashToUnit(`gleam-${i}`, 7) - 0.5) * (6 + 14 * v);
        line(0.9, alpha(gleam, 0.75 * (1 - v * 0.5)));
        ctx.beginPath();
        ctx.moveTo(column + off - half, y);
        ctx.lineTo(column + off + half, y);
        ctx.stroke();
      }
    }
    for (let i = 0; i < 7; i++) {
      const y = shore + 3 + hashToUnit(`ripple-${i}`, 3) * (bottom - shore - 4);
      const x = hashToUnit(`ripple-${i}`, 7) * w;
      const len = 18 + 40 * hashToUnit(`ripple-${i}`, 11);
      line(0.7, alpha(mix(look.lake, WHITE, 0.5), 0.35));
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x + len, y);
      ctx.stroke();
    }
    ctx.restore();
    line(0.8, alpha(look.rim, 0.45));
    ctx.beginPath();
    ctx.moveTo(0, shore);
    ctx.lineTo(w, shore);
    ctx.stroke();
  }

  // ---- the moon, after the mountains and the water ----
  if (moon) {
    paintMoon(ctx, moon, look);
    drawn.moon = true;
  }

  // ---- mist, hills, trees, lanterns, grass ----
  const ridgeAt = (x, far) => {
    const u = x / w;
    const key = far ? "far" : "near";
    const a = hashToUnit(`${seed}/${key}`, 23);
    const b = hashToUnit(`${seed}/${key}`, 29);
    return far
      ? h * LAND.farRidge + 4.5 * Math.sin(2 * Math.PI * (u * 1.3 + a)) + 2.5 * Math.sin(2 * Math.PI * (u * 2.9 + b))
      : h * LAND.nearRidge + 3.5 * Math.sin(2 * Math.PI * (u * 1.1 + a)) + 2.0 * Math.sin(2 * Math.PI * (u * 3.7 + b));
  };

  const mist = (top, bottom) => {
    if (scene.mist <= 0) return;
    const s = Math.min(1, scene.mist);
    ctx.fillStyle = vertical(top, bottom, [[0, alpha(look.mist, 0)], [0.55, alpha(look.mist, 0.85 * s)], [1, alpha(look.mist, 0.45 * s)]]);
    ctx.fillRect(0, top, w, bottom - top);
  };

  const hill = (far) => {
    const colour = far ? look.hillFar : look.hillNear;
    const top = h * (far ? LAND.farRidge : LAND.nearRidge) - 8;
    ctx.fillStyle = vertical(top, h, [[0, colour], [1, mix(colour, DEEP, far ? 0.18 : 0.32)]]);
    ctx.beginPath();
    ctx.moveTo(0, h + 1);
    for (let i = 0; i <= 48; i++) ctx.lineTo((w * i) / 48, ridgeAt((w * i) / 48, far));
    ctx.lineTo(w, h + 1);
    ctx.closePath();
    ctx.fill();
    const winter = scene.season === "winter";
    line(far ? 1 : 1.3, alpha(winter ? "#f4f7ff" : look.rim, winter ? 0.8 : far ? 0.35 : 0.45));
    ctx.beginPath();
    for (let i = 0; i <= 48; i++) {
      const x = (w * i) / 48;
      if (i === 0) ctx.moveTo(x, ridgeAt(x, far));
      else ctx.lineTo(x, ridgeAt(x, far));
    }
    ctx.stroke();
    if (!far) {
      line(0.7, alpha(mix(colour, look.rim, 0.28), 0.55));
      for (let i = 0; i < Math.round(w / 6); i++) {
        const x = hashToUnit(`grass-${i}`, 3) * w;
        const ground = ridgeAt(x, false);
        const y = ground + 3 + hashToUnit(`grass-${i}`, 7) * (h - ground - 10);
        const len = 2.5 + 2.5 * hashToUnit(`grass-${i}`, 11);
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(x + len * 0.35, y - len);
        ctx.stroke();
      }
    }
  };

  const trunk = mix(look.hillNear, DEEP, 0.55);
  const crown = (stage) => mix(palette[stage] ?? palette.unlit, "#0a0e1c", look.night * 0.28);

  const stem = (fx, fy, tx, ty, width, colour) => {
    line(width, colour);
    ctx.beginPath();
    ctx.moveTo(fx, fy);
    ctx.quadraticCurveTo((fx + tx) / 2 + (tx - fx) * 0.4, (fy + ty) / 2, tx, ty);
    ctx.stroke();
  };
  const leaf = (x, y, lw, lh, turn, colour) => {
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(turn);
    ctx.fillStyle = colour;
    ctx.beginPath();
    ctx.ellipse(0, 0, lw / 2, lh / 2, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  };
  const conifer = (rx, ry, tall, wide, tiers, lean, colour) => {
    stem(rx, ry, rx + lean * 0.2, ry - tall * 0.3, wide * 0.13, trunk);
    const step = (tall * 0.72) / tiers;
    const lit = mix(colour, WHITE, 0.28);
    const edge = mix(colour, DEEP, 0.55);
    for (let i = 0; i < tiers; i++) {
      const base = ry - tall * 0.2 - i * step;
      const apex = base - step * 1.55;
      const half = (wide / 2) * (1 - i * 0.26);
      const x = rx + lean * (0.3 + 0.35 * i);
      const tier = () => {
        ctx.beginPath();
        ctx.moveTo(x - half, base);
        ctx.quadraticCurveTo(x - half * 0.35, base - step * 0.55, x, apex);
        ctx.quadraticCurveTo(x + half * 0.35, base - step * 0.55, x + half, base);
        ctx.quadraticCurveTo(x, base + step * 0.16, x - half, base);
        ctx.closePath();
      };
      ctx.fillStyle = colour;
      tier();
      ctx.fill();
      ctx.save();
      tier();
      ctx.clip();
      ctx.fillStyle = alpha(lit, 0.55);
      if (fromRight) ctx.fillRect(x + half * 0.05, apex, half * 0.95, base + step - apex);
      else ctx.fillRect(x - half, apex, half * 0.95, base + step - apex);
      ctx.restore();
      line(0.55, alpha(edge, 0.7));
      tier();
      ctx.stroke();
    }
  };

  const place = (t) => {
    const x = 6 + t.x * (w - 12);
    const farY = ridgeAt(x, true);
    const nearY = ridgeAt(x, false);
    const grow = Math.max(0.8, Math.min(1.4, h / 148));
    if (t.depth < 0.5) {
      const d = t.depth / 0.5;
      return { x, y: farY + 3 + d * Math.max(0, nearY - farY - 11), s: (0.66 + 0.18 * d) * grow };
    }
    const d = (t.depth - 0.5) / 0.5;
    const bottom = h - LAND.rulerRoom;
    return { x, y: nearY + 4 + d * Math.max(0, bottom - nearY - 4), s: (0.88 + 0.3 * d) * grow };
  };

  const tree = (t) => {
    const { x, y, s } = place(t);
    const lean = (hashToUnit(t.concept, 31) - 0.5) * 2.4 * s;
    const vary = 0.88 + 0.24 * hashToUnit(t.concept, 37);
    drawn.trees++;
    if (!t.known) {
      conifer(x, y, 16 * s * vary, 8.4 * s, 2, lean, mix(look.hillNear, WHITE, 0.34));
      return;
    }
    if (t.stage !== "unlit") {
      ctx.save();
      ctx.translate(x + (fromRight ? -3 : 3) * s, y + 0.4);
      ctx.scale(1, 2.2 / 9);
      circle(0, 0, 4.5 * s, alpha(DEEP, 0.22));
      ctx.restore();
    }
    switch (t.stage) {
      case "unlit":
        // A seed: the outline of a thing not yet grown, as an unlit star is a ring.
        line(0.8, alpha(mix(look.hillNear, WHITE, 0.42), 0.85));
        ctx.beginPath();
        ctx.arc(x, y - 1.1 * s, 1.1 * s, 0, Math.PI * 2);
        ctx.stroke();
        break;
      case "seen": {
        const tall = 7 * s * vary;
        const tx = x + lean * 0.4;
        const ty = y - tall;
        stem(x, y, tx, ty, 0.8 * s, trunk);
        const c = crown("seen");
        leaf(tx - 1.8 * s, ty + 0.6 * s, 3 * s, 1.5 * s, -0.6, c);
        leaf(tx + 1.8 * s, ty, 3 * s, 1.5 * s, 0.6, c);
        break;
      }
      case "encoded":
        conifer(x, y, 14 * s * vary, 7.4 * s, 2, lean, crown("encoded"));
        break;
      case "mastered":
        conifer(x, y, 21 * s * vary, 10.5 * s, 3, lean, crown("mastered"));
        break;
      case "cooling": {
        // Bare: what was learned is slipping, and its leaves are falling.
        const tall = 15 * s * vary;
        const tx = x + lean;
        const ty = y - tall;
        stem(x, y, tx, ty, 1.1 * s, trunk);
        line(0.8 * s, trunk);
        for (const [at, dx, dy] of [[0.45, -4, -4.2], [0.62, 3.8, -3.6], [0.8, -2.6, -3]]) {
          const fx = x + (tx - x) * at;
          const fy = y + (ty - y) * at;
          ctx.beginPath();
          ctx.moveTo(fx, fy);
          ctx.lineTo(fx + dx * s, fy + dy * s);
          ctx.stroke();
        }
        const c = crown("cooling");
        leaf(tx + 4.2 * s, ty + 5 * s, 2.6 * s, 1.3 * s, 0.9, c);
        leaf(tx + 6 * s, ty + 10.5 * s, 2.6 * s, 1.3 * s, -0.4, c);
        leaf(tx - 3 * s, ty + 12 * s, 2.4 * s, 1.2 * s, 0.3, c);
        break;
      }
    }
  };

  mist(h * (LAND.shore - 0.12), h * LAND.farRidge + 4);
  hill(true);
  for (const t of scene.trees) if (t.depth < 0.5) tree(t);
  mist(h * LAND.nearRidge - 14, h * LAND.nearRidge + 2);
  hill(false);
  for (const t of scene.trees) if (t.depth >= 0.5) tree(t);

  // Lanterns along the near hill, from the right: today's work, lit.
  const bottom = h - LAND.rulerRoom;
  for (let i = 0; i < scene.lanterns; i++) {
    const x = w - 22 - i * 19 - hashToUnit(`lantern-${i}`, 53) * 5;
    const y = Math.min(bottom, ridgeAt(x, false) + 7 + hashToUnit(`lantern-${i}`, 59) * 8);
    paintLantern(ctx, x, y, look.stone, 0.35 + 0.65 * look.night);
    drawn.lanterns++;
  }

  // Blades against the frame's lower edge, dark, as a foreground is.
  ctx.fillStyle = mix(look.hillNear, "#03050b", 0.45);
  ctx.beginPath();
  for (let x = -2; x < w + 2; x += 3.2) {
    const i = Math.round(x * 10);
    const tall = 3 + 7 * hashToUnit(`blade-${i}`, 3);
    const lean = (hashToUnit(`blade-${i}`, 5) - 0.4) * 3.5;
    ctx.moveTo(x - 1.2, h + 1);
    ctx.quadraticCurveTo(x + lean * 0.3, h - tall * 0.6, x + lean, h - tall);
    ctx.quadraticCurveTo(x + 0.4, h - tall * 0.5, x + 1.2, h + 1);
    ctx.closePath();
  }
  ctx.fill();

  // The painting meets the page.
  ctx.fillStyle = vertical(h - 9, h, [[0, alpha(palette.ground, 0)], [1, palette.ground]]);
  ctx.fillRect(0, h - 9, w, 9);

  ctx.restore();
  return drawn;
}

/** A stone lantern, lit, standing on (`x`, `y`). */
function paintLantern(ctx, x, y, stone, glow) {
  ctx.save();
  ctx.translate(x, y);
  ctx.fillStyle = stone;
  ctx.fillRect(-3.5, -1.6, 7, 1.6);
  ctx.fillRect(-1.1, -5.7, 2.2, 4.2);
  ctx.fillRect(-3, -6.8, 6, 1.2);
  // The fire box and its window.
  ctx.fillRect(-2.6, -10.9, 5.2, 4);
  if (glow > 0) {
    ctx.save();
    ctx.filter = "blur(4.5px)";
    ctx.fillStyle = alpha(LANTERN_LIGHT, 0.42 * glow);
    ctx.beginPath();
    ctx.arc(0, -8.9, 6, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }
  ctx.fillStyle = LANTERN_LIGHT;
  ctx.fillRect(-1.4, -10.1, 2.8, 2.4);
  // The roof, eaves turned up, and the jewel on top.
  const top = -10.9;
  ctx.fillStyle = stone;
  ctx.beginPath();
  ctx.moveTo(-5.2, top + 0.4);
  ctx.quadraticCurveTo(-2.6, top - 0.6, 0, top - 3);
  ctx.quadraticCurveTo(2.6, top - 0.6, 5.2, top + 0.4);
  ctx.closePath();
  ctx.fill();
  ctx.beginPath();
  ctx.arc(0, top - 3.8, 0.9, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

/**
 * The lit part of a moon at `lit`, as a path on `ctx`: the right limb, then
 * back up the terminator - half an ellipse `r·|1 − 2·lit|` wide, which makes
 * the lit *area* come out right, not only the silhouette (ADR-0092).
 */
function moonLit(ctx, cx, cy, r, lit) {
  ctx.beginPath();
  if (lit <= 0.004) return false;
  if (lit >= 0.996) {
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    return true;
  }
  const a = r * (1 - 2 * lit);
  ctx.moveTo(cx, cy - r);
  ctx.arc(cx, cy, r, -Math.PI / 2, Math.PI / 2, false);
  // A crescent's terminator bulges towards the light; a gibbous one away.
  ctx.ellipse(cx, cy, Math.max(0.01, Math.abs(a)), r, 0, Math.PI / 2, a > 0 ? -Math.PI / 2 : (3 * Math.PI) / 2, a > 0);
  ctx.closePath();
  return true;
}

/** The moon, as a manga artist draws one: a hairline limb and screentone in shadow. */
function paintMoon(ctx, { lit, x: cx, y: cy, r }, look) {
  ctx.save();
  // The unlit disc: the sky a shade lighter, so a new moon is still a moon.
  ctx.fillStyle = mix(look.mid, WHITE, 0.16 + 0.06 * look.night);
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fill();
  const anyLit = lit > 0.004;
  if (anyLit) {
    ctx.save();
    ctx.filter = `blur(${r * 0.5}px)`;
    ctx.fillStyle = alpha(MOON_LIGHT, 0.18 + 0.42 * look.night);
    moonLit(ctx, cx, cy, r, lit);
    ctx.fill();
    ctx.restore();
  }
  // The side in shadow, in screentone: the disc less the lit part.
  ctx.save();
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  if (anyLit) {
    ctx.clip();
    moonLit(ctx, cx, cy, r, lit);
    ctx.rect(cx - r - 2, cy - r - 2, 2 * r + 4, 2 * r + 4);
    ctx.clip("evenodd");
  } else {
    ctx.clip();
  }
  ctx.fillStyle = alpha(mix(look.mid, DEEP, 0.25), 0.55);
  const pitch = 3.1;
  const n = Math.ceil(r / pitch) + 2;
  const k = Math.SQRT1_2;
  for (let u = -n; u <= n; u++) {
    for (let v = -n; v <= n; v++) {
      const dx = (u - v) * pitch * k;
      const dy = (u + v) * pitch * k;
      if (dx * dx + dy * dy < (r + 1) * (r + 1)) {
        ctx.beginPath();
        ctx.arc(cx + dx, cy + dy, 0.6, 0, Math.PI * 2);
        ctx.fill();
      }
    }
  }
  ctx.restore();
  // The limb.
  ctx.lineWidth = 0.9;
  ctx.strokeStyle = alpha(MOON_LIGHT, 0.55);
  ctx.beginPath();
  ctx.arc(cx, cy, r - 0.45, 0, Math.PI * 2);
  ctx.stroke();
  if (anyLit) {
    ctx.fillStyle = MOON_LIGHT;
    moonLit(ctx, cx, cy, r, lit);
    ctx.fill();
    ctx.save();
    moonLit(ctx, cx, cy, r, lit);
    ctx.clip();
    ctx.lineWidth = 0.8;
    ctx.strokeStyle = alpha("#d9ccb0", 0.7);
    for (const [dx, dy, size] of [[0.34, -0.3, 0.17], [0.52, 0.22, 0.11], [-0.16, 0.36, 0.13], [0.08, -0.02, 0.07], [-0.42, -0.26, 0.08]]) {
      ctx.beginPath();
      ctx.arc(cx + dx * r, cy + dy * r, size * r, 0, Math.PI * 2);
      ctx.stroke();
    }
    ctx.restore();
  }
  ctx.restore();
}
