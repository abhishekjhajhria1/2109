// The scroll film on saekhi.com's home page (dec-site-masterpiece-film, 2 Dec 2026).
//
// Five pre-rendered shots play as the visitor scrolls: the tower at blue hour,
// the approach down the pool to its door, a cut through warm white, the atrium
// as Saekhi's light settles people's problems, one student getting her work
// done, and the calm hall. Frames are WebP images drawn onto one canvas that
// stays in the viewport; neighbouring frames are cross-faded so the motion
// stays smooth between them. The words are HTML over the film: sharp at any
// size, read by screen readers, and pinned to the window or person each card
// belongs to (film.json holds where every anchor is, frame by frame).
//
// Loading: the first frame is the page's poster image; the rest load coarse to
// fine (every 8th frame of every shot, then every 4th, 2nd, 1st), so the whole
// film can be scrubbed early. Compressed frames are kept; only about 40 are
// decoded at a time, around where the visitor is. Under reduced motion, Save-Data
// or no scripts, no frames load at all: the page shows five stills instead.

// a new folder per version of the film, so a year-long cache never serves an old frame (public/_headers)
const BASE = "/assets/film-1";
// how many viewport heights of scroll each part takes
const TIMELINE = [
  { id: "s1", len: 1.2 },
  { id: "s2", len: 2.6 },
  { id: "cut", len: 0.45 },
  { id: "s3", len: 2.4 },
  { id: "s4", len: 1.7 },
  { id: "s5", len: 1.3 },
];
const DECODED_MAX = 40;
const FETCH_AT_ONCE = 4;

const order = (id) => TIMELINE.findIndex((p) => p.id === id);
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
const smooth = (a, b, x) => {
  const t = clamp((x - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
};

export function startFilm({ section, canvas, white, cardsLayer, beats, words, onBeat }) {
  const ctx = canvas.getContext("2d", { alpha: false });
  let meta = null;
  let phone = false;
  const blobs = {}; // shot -> [Blob]
  const bitmaps = new Map(); // "s3:12" -> ImageBitmap
  const decoding = new Set();
  let want = { shot: "s1", f: 0 };
  let W = 0, H = 0, dpr = 1;
  let lastDraw = "";

  // ---------------------------------------------------------------- layout
  const total = TIMELINE.reduce((s, p) => s + p.len, 0);
  section.style.height = `${(total + 1) * 100}vh`;
  function resize() {
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    W = canvas.clientWidth; H = canvas.clientHeight;
    canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
    // the phone set for narrow portrait screens and touch devices held upright; the desktop set otherwise
    const portrait = H > W;
    const was = phone;
    phone = portrait && Math.min(W, H) * dpr < 1400;
    if (meta && was !== phone) reload();
    lastDraw = "";
  }

  // ---------------------------------------------------------------- where the scroll is in the film
  function position() {
    const r = section.getBoundingClientRect();
    const p = clamp(-r.top / window.innerHeight, 0, total);
    let at = 0;
    for (const part of TIMELINE) {
      if (p <= at + part.len || part === TIMELINE[TIMELINE.length - 1]) return { part: part.id, t: clamp((p - at) / part.len, 0, 1), p };
      at += part.len;
    }
    return { part: "s5", t: 1, p };
  }

  // ---------------------------------------------------------------- loading, coarse to fine
  const queue = [];
  function plan() {
    queue.length = 0;
    const seen = new Set();
    for (const step of [8, 4, 2, 1]) {
      for (const part of TIMELINE) {
        if (part.id === "cut") continue;
        const n = meta.shots[part.id]?.frames || 0;
        for (let i = 0; i < n; i += step) {
          const k = `${part.id}:${i}`;
          if (!seen.has(k)) { seen.add(k); queue.push([part.id, i]); }
        }
      }
    }
  }
  let inflight = 0;
  function pump() {
    while (inflight < FETCH_AT_ONCE && queue.length) {
      // the visitor's own shot first, then the next one, then the rest in order
      let pick = queue.findIndex(([s]) => s === want.shot);
      if (pick < 0) pick = 0;
      const [shot, i] = queue.splice(pick, 1)[0];
      if (blobs[shot]?.[i]) continue;
      inflight++;
      fetch(`${BASE}/${phone ? "m" : "d"}/${shot}/${String(i).padStart(4, "0")}.webp`)
        .then((r) => (r.ok ? r.blob() : null))
        .then((b) => {
          if (b) (blobs[shot] ||= [])[i] = b;
        })
        .catch(() => {})
        .finally(() => { inflight--; lastDraw = ""; pump(); });
    }
  }
  function reload() {
    for (const k of Object.keys(blobs)) delete blobs[k];
    for (const b of bitmaps.values()) b.close?.();
    bitmaps.clear();
    plan(); pump();
  }

  // ---------------------------------------------------------------- decoding, a window around the visitor
  function bitmap(shot, i) {
    const k = `${shot}:${i}`;
    const b = bitmaps.get(k);
    if (b) return b;
    const blob = blobs[shot]?.[i];
    if (blob && !decoding.has(k)) {
      decoding.add(k);
      createImageBitmap(blob)
        .then((bm) => {
          bitmaps.set(k, bm);
          evict();
          lastDraw = "";
        })
        .catch(() => {})
        .finally(() => decoding.delete(k));
    }
    return null;
  }
  function evict() {
    if (bitmaps.size <= DECODED_MAX) return;
    const order = TIMELINE.filter((p) => p.id !== "cut").map((p) => p.id);
    const g = (shot, i) => order.indexOf(shot) * 1000 + i;
    const here = g(want.shot, want.f);
    const far = [...bitmaps.keys()].sort((a, b) => {
      const [sa, ia] = a.split(":"), [sb, ib] = b.split(":");
      return Math.abs(g(sb, +ib) - here) - Math.abs(g(sa, +ia) - here);
    });
    while (bitmaps.size > DECODED_MAX) {
      const k = far.shift();
      bitmaps.get(k)?.close?.();
      bitmaps.delete(k);
    }
  }
  // the nearest frame we can show now, while the exact one decodes
  function nearest(shot, i) {
    const n = meta.shots[shot].frames;
    for (let d = 0; d < n; d++) {
      for (const j of [i - d, i + d]) {
        if (j < 0 || j >= n) continue;
        const b = bitmap(shot, j);
        if (b) return b;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------- drawing
  function cover(img) {
    const iw = img.width, ih = img.height;
    const s = Math.max(canvas.width / iw, canvas.height / ih);
    const w = iw * s, h = ih * s;
    return { x: (canvas.width - w) / 2, y: (canvas.height - h) / 2, w, h, s: s / dpr, iw, ih };
  }
  let geom = null;
  function draw(shot, fi) {
    const n = meta.shots[shot].frames;
    const f = clamp(fi, 0, n - 1);
    const i0 = Math.floor(f), i1 = Math.min(n - 1, i0 + 1), a = f - i0;
    // warm the neighbours either side, so scrolling on finds them decoded
    for (let d = 2; d <= 6; d++) { bitmap(shot, Math.min(n - 1, i0 + d)); bitmap(shot, Math.max(0, i0 - d)); }
    const b0 = bitmap(shot, i0) || nearest(shot, i0);
    const b1 = a > 0.02 ? bitmap(shot, i1) : null;
    const key = `${shot}:${i0}:${b0 ? 1 : 0}:${b1 ? Math.round(a * 20) : -1}:${canvas.width}`;
    if (key === lastDraw) return;
    lastDraw = key;
    if (!b0) return;
    if (!canvas.classList.contains("ready")) canvas.classList.add("ready");
    geom = cover(b0);
    ctx.globalAlpha = 1;
    ctx.drawImage(b0, geom.x, geom.y, geom.w, geom.h);
    if (b1) {
      ctx.globalAlpha = a;
      ctx.drawImage(b1, geom.x, geom.y, geom.w, geom.h);
      ctx.globalAlpha = 1;
    }
  }

  // ---------------------------------------------------------------- the cards, pinned to the world
  const cardEls = {};
  function card(id) {
    if (cardEls[id]) return cardEls[id];
    const el = document.createElement("div");
    el.className = "fcard";
    el.innerHTML = '<i aria-hidden="true"></i><b></b><span></span>';
    cardsLayer.appendChild(el);
    return (cardEls[id] = el);
  }
  function screen(shot, id, f) {
    const a = meta.shots[shot].anchors[id];
    if (!a || !geom) return null;
    const pt = a.pts[clamp(Math.round(f), 0, a.pts.length - 1)];
    if (!pt || !pt[2]) return null;
    // anchor in master pixels, then into the image actually shown (the phone set is a crop), then onto the screen
    let x = pt[0] * meta.master[0], y = pt[1] * meta.master[1];
    if (phone) x -= meta.shots[shot].crop[clamp(Math.round(f), 0, meta.shots[shot].crop.length - 1)];
    const sx = geom.x / dpr + x * geom.s, sy = geom.y / dpr + y * geom.s;
    if (sx < 8 || sx > W - 8 || sy < 60 || sy > H - 8) return null;
    return [sx, sy];
  }
  function cards(shot, f, t) {
    const show = {}; // id -> "problem" | "done"
    if (shot === "s1") { show.w1 = "problem"; show.w2 = "problem"; }
    if (shot === "s2" && t < 0.3) { show.w1 = "problem"; show.w2 = "problem"; }
    if (shot === "s3") {
      const live = ["p0", "p1", "p2"].filter((id) => {
        const c = meta.shots.s3.anchors[id]?.cleared;
        return c != null && f < c + 16;
      }).slice(0, 2);
      for (const id of live) show[id] = f >= meta.shots.s3.anchors[id].cleared ? "done" : "problem";
    }
    if (shot === "s4") {
      const c = meta.shots.s4.anchors.student?.cleared ?? 26;
      show.student = f >= c ? "done" : "problem";
    }
    const set = words().cards;
    for (const [id, el] of Object.entries(cardEls)) if (!show[id]) el.classList.remove("on");
    for (const [id, state] of Object.entries(show)) {
      const w = set[id];
      const at = screen(shot, id, f);
      const el = card(id);
      if (!w || !at) { el.classList.remove("on"); continue; }
      el.classList.add("on");
      el.classList.toggle("done", state === "done");
      el.querySelector("b").textContent = state === "done" ? w.done : w.problem;
      el.querySelector("span").textContent = state === "done" ? "Saekhi" : w.who;
      // keep the card on screen: it sits above its anchor, and slides left near the right edge
      const cw = el.offsetWidth || 220, ch = el.offsetHeight || 52;
      const left = clamp(at[0] - 14, 10, W - cw - 10);
      el.style.transform = `translate(${Math.round(left)}px, ${Math.round(at[1] - ch - 24)}px)`;
      el.style.setProperty("--stem", `${Math.round(at[0] - left)}px`);
    }
  }

  // ---------------------------------------------------------------- the words of each beat
  function beatsAt(pos) {
    const vis = {
      s1: pos.part === "s1" ? 1 - smooth(0.82, 1, pos.t) : 0,
      s2: pos.part === "s2" ? smooth(0.2, 0.32, pos.t) * (1 - smooth(0.7, 0.82, pos.t)) : 0,
      s3: pos.part === "s3" ? smooth(0.12, 0.24, pos.t) * (1 - smooth(0.85, 0.97, pos.t)) : 0,
      s4: pos.part === "s4" ? smooth(0.18, 0.3, pos.t) * (1 - smooth(0.88, 1, pos.t)) : 0,
      s5: pos.part === "s5" ? smooth(0.3, 0.55, pos.t) : 0,
    };
    for (const [id, el] of Object.entries(beats)) {
      const v = vis[id] || 0;
      el.style.opacity = v.toFixed(3);
      el.style.visibility = v > 0.01 ? "visible" : "hidden";
      el.inert = v < 0.5;
    }
  }

  // ---------------------------------------------------------------- each frame of the page
  let raf = 0;
  function tick() {
    raf = 0;
    if (!meta) return;
    let pos = position();
    let shot = pos.part, f = 0, w = 0;
    // a shot not encoded yet (while the film is still rendering): hold the nearest one that is
    if (pos.part !== "cut" && !meta.shots[shot]) {
      const have = TIMELINE.map((p) => p.id).filter((id) => meta.shots[id]);
      if (!have.length) return;
      shot = have.reduce((a, b) => (Math.abs(order(b) - order(pos.part)) < Math.abs(order(a) - order(pos.part)) ? b : a));
      pos = { part: shot, t: order(shot) < order(pos.part) ? 1 : 0, p: pos.p };
    }
    if (pos.part === "cut" && (!meta.shots.s2 || !meta.shots.s3)) { white.style.opacity = "1"; return; }
    if (pos.part === "cut") {
      shot = pos.t < 0.5 ? "s2" : "s3";
      f = shot === "s2" ? meta.shots.s2.frames - 1 : 0;
      w = 1;
    } else {
      f = pos.t * (meta.shots[shot].frames - 1);
      if (shot === "s2") w = smooth(0.86, 1, pos.t);
      if (shot === "s3") w = 1 - smooth(0, 0.12, pos.t);
    }
    want = { shot, f: Math.round(f) };
    draw(shot, f);
    white.style.opacity = w.toFixed(3);
    cards(shot, f, pos.t);
    beatsAt(pos);
    onBeat?.(pos);
  }
  const ask = () => { if (!raf) raf = requestAnimationFrame(tick); };

  fetch(`${BASE}/film.json`)
    .then((r) => r.json())
    .then((m) => {
      meta = m;
      resize();
      plan(); pump();
      ask();
    })
    .catch(() => {});
  addEventListener("scroll", ask, { passive: true });
  addEventListener("resize", () => { resize(); ask(); });
  // keep redrawing while frames arrive, so a decoded frame replaces the nearest one at once
  setInterval(() => { if (!document.hidden) ask(); }, 120);
  return { refresh: () => { lastDraw = ""; ask(); } };
}
