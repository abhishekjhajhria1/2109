// The scroll film on saekhi.com's home page (dec-site-model-film, 4 Dec 2026).
//
// Seven pre-rendered shots in six settings play as the visitor scrolls: a scale model of a student's district
// on a black stone plinth, where the day's places ask one after another and then Saekhi's line of lamp-gold
// light draws through the streets connecting them (m1); a dive into the model (m2); then full size - the
// monsoon arcade at 8:05 (a1), the noon court (c1), the pergola street where the line forks (f1), the book
// canyon (l1) and the night terrace, where the line opens into one level line of gold (n1) that the title card
// takes up. Frames are WebP images drawn onto one canvas that stays in the viewport; neighbouring frames are
// cross-faded. Cuts are hidden in a dip to black. The words are HTML over the film, pinned to the places and
// pieces they belong to (film.json holds where every anchor is, frame by frame).
//
// What holds a visitor (dec-site-model-film): an hour rail that shows how far through the day they are and
// jumps to any hour; their own hour marked on it and on the model (the browser's clock, nothing sent); at each
// chapter's rest, a button to hold and see the same place without Saekhi - the line dark, the pieces where
// they fell.
//
// Loading: the first frame is the page's poster image; the rest load coarse to fine (every 8th frame of every
// shot, then every 4th, 2nd, 1st), the visitor's own shot first. Compressed frames are kept; only about 40 are
// decoded at a time. Under reduced motion, Save-Data or no scripts, no frames load: the page shows stills.

// a new folder per version of the film, so a year-long cache never serves an old frame (public/_headers)
export const BASE = "/assets/film-2";
// how many viewport heights of scroll each shot takes; the last `hold` of it rests on the shot's last frame;
// `dip` hides the cut into the next shot in black
export const PARTS = [
  { id: "m1", len: 3.6, hold: 0.1, dip: false, hour: null },
  { id: "m2", len: 1.5, hold: 0, dip: true, hour: null },
  { id: "a1", len: 2.2, hold: 0.18, dip: true, hour: "8:05" },
  { id: "c1", len: 2.0, hold: 0.18, dip: true, hour: "12:40" },
  { id: "f1", len: 1.6, hold: 0.2, dip: true, hour: "1:15" },
  { id: "l1", len: 2.4, hold: 0.16, dip: true, hour: "3:00" },
  { id: "n1", len: 2.2, hold: 0.34, dip: false, hour: "11:30" },
];
const DIP = 0.05;             // the share of a shot's scroll spent dipping to black at a hidden cut
const DECODED_MAX = 40;
const FETCH_AT_ONCE = 4;

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
const smooth = (a, b, x) => {
  const t = clamp((x - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
};
const idx = (id) => PARTS.findIndex((p) => p.id === id);

// which beat of words shows when (part, t in 0..1 of the part's scroll)
const BEATS = {
  s1: (p, t) => (p === "m1" ? 1 - smooth(0.24, 0.32, t) : 0),
  q: (p, t) => (p === "m1" ? smooth(0.42, 0.46, t) * (1 - smooth(0.55, 0.59, t)) : 0),
  s2: (p, t) => (p === "m1" ? smooth(0.6, 0.66, t) : p === "m2" ? 1 - smooth(0.25, 0.4, t) : 0),
  s3: (p, t) => (p === "a1" ? smooth(0.12, 0.2, t) * (1 - smooth(0.92, 0.97, t)) : 0),
  court: (p, t) => (p === "c1" ? smooth(0.1, 0.18, t) * (1 - smooth(0.92, 0.97, t)) : 0),
  fork: (p, t) => (p === "f1" ? smooth(0.12, 0.2, t) * (1 - smooth(0.92, 0.97, t)) : 0),
  s4: (p, t) => (p === "l1" ? smooth(0.12, 0.2, t) * (1 - smooth(0.92, 0.97, t)) : 0),
  s5: (p, t) => (p === "n1" ? smooth(0.62, 0.76, t) : 0),
};
// the cards each shot shows
const CARDS = { a1: ["w1", "w2"], c1: ["p0", "p1"], f1: ["p2"], l1: ["student"] };

export function startFilm({ section, canvas, veil, cardsLayer, placesLayer, beats, rail, hold, without, words, places, onBeat }) {
  const ctx = canvas.getContext("2d", { alpha: false });
  let meta = null;
  let phone = false;
  const blobs = {}; // shot -> [Blob]
  const bitmaps = new Map(); // "a1:12" -> ImageBitmap
  const decoding = new Set();
  let want = { shot: "m1", f: 0 };
  let W = 0, H = 0, dpr = 1;
  let lastDraw = "";

  // ---------------------------------------------------------------- layout
  const total = PARTS.reduce((s, p) => s + p.len, 0);
  const starts = {};
  { let at = 0; for (const p of PARTS) { starts[p.id] = at; at += p.len; } }
  section.style.height = `${(total + 1) * 100}vh`;
  function resize() {
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    W = canvas.clientWidth; H = canvas.clientHeight;
    canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
    // the phone set for narrow portrait screens; the desktop set otherwise
    const was = phone;
    phone = H > W && Math.min(W, H) * dpr < 1400;
    if (meta && was !== phone) reload();
    lastDraw = "";
  }

  // ---------------------------------------------------------------- where the scroll is in the film
  function position() {
    const r = section.getBoundingClientRect();
    const p = clamp(-r.top / window.innerHeight, 0, total);
    for (const part of PARTS) {
      const at = starts[part.id];
      if (p <= at + part.len || part === PARTS[PARTS.length - 1]) return { part: part.id, t: clamp((p - at) / part.len, 0, 1), p, total };
    }
    return { part: "n1", t: 1, p, total };
  }

  // ---------------------------------------------------------------- loading, coarse to fine
  const queue = [];
  function plan() {
    queue.length = 0;
    const seen = new Set();
    for (const step of [8, 4, 2, 1]) {
      for (const part of PARTS) {
        const n = meta.shots[part.id]?.frames || 0;
        for (let i = 0; i < n; i += step) {
          const k = `${part.id}:${i}`;
          if (!seen.has(k)) { seen.add(k); queue.push([part.id, i]); }
        }
        if (n && !seen.has(`${part.id}:${n - 1}`)) { seen.add(`${part.id}:${n - 1}`); queue.push([part.id, n - 1]); }
      }
    }
  }
  let inflight = 0;
  function pump() {
    while (inflight < FETCH_AT_ONCE && queue.length) {
      // the visitor's own shot first, then the next one, then the rest in order
      let pick = queue.findIndex(([s]) => s === want.shot);
      if (pick < 0) { const nx = PARTS[idx(want.shot) + 1]?.id; pick = queue.findIndex(([s]) => s === nx); }
      if (pick < 0) pick = 0;
      const [shot, i] = queue.splice(pick, 1)[0];
      if (blobs[shot]?.[i]) continue;
      inflight++;
      fetch(`${BASE}/${phone ? "m" : "d"}/${shot}/${String(i).padStart(4, "0")}.webp`)
        .then((r) => (r.ok ? r.blob() : null))
        .then((b) => { if (b) (blobs[shot] ||= [])[i] = b; })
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
        .then((bm) => { bitmaps.set(k, bm); evict(); lastDraw = ""; })
        .catch(() => {})
        .finally(() => decoding.delete(k));
    }
    return null;
  }
  function evict() {
    if (bitmaps.size <= DECODED_MAX) return;
    const g = (shot, i) => idx(shot) * 1000 + i;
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

  // ---------------------------------------------------------------- pinned words: a frame's anchor on the screen
  function screen(shot, a, f) {
    if (!a || !geom) return null;
    const pt = a.pts[clamp(Math.round(f), 0, a.pts.length - 1)];
    if (!pt || !pt[2]) return null;
    // anchor in master pixels, then into the image actually shown (the phone set is a crop), then onto the screen
    let x = pt[0] * meta.master[0], y = pt[1] * meta.master[1];
    if (phone) x -= meta.shots[shot].crop[clamp(Math.round(f), 0, meta.shots[shot].crop.length - 1)];
    const sx = geom.x / dpr + x * geom.s, sy = geom.y / dpr + y * geom.s;
    if (sx < 8 || sx > W - 8 || sy < 70 || sy > H - 8) return null;
    return [sx, sy];
  }

  // the cards: what landed on someone (a hollow ring), then what Saekhi did (a gold dot)
  const cardEls = {};
  function card(id) {
    if (cardEls[id]) return cardEls[id];
    const el = document.createElement("div");
    el.className = "fcard";
    el.innerHTML = '<i aria-hidden="true"></i><b></b><span></span>';
    cardsLayer.appendChild(el);
    return (cardEls[id] = el);
  }
  function cards(shot, f) {
    const set = words().cards;
    const ids = CARDS[shot] || [];
    for (const [id, el] of Object.entries(cardEls)) if (!ids.includes(id)) el.classList.remove("on");
    for (const id of ids) {
      const a = meta.shots[shot].anchors?.[id];
      const el = card(id);
      const w = set[id];
      const c = a?.cleared ?? Infinity;
      const at = a && f >= Math.max(0, c - 18) ? screen(shot, a, f) : null;
      if (!w || !at) { el.classList.remove("on"); continue; }
      const done = f >= c;
      el.classList.add("on");
      el.classList.toggle("done", done);
      el.querySelector("b").textContent = done ? w.done : w.problem;
      el.querySelector("span").textContent = done ? "Saekhi" : w.who;
      const cw = el.offsetWidth || 220, ch = el.offsetHeight || 52;
      let left = clamp(at[0] - 12, 10, W - cw - 10);
      let top = clamp(at[1] - ch - 28, 72, H - ch - 10), drop = 26;
      // a card never sits on the words of the beat on screen. Beside the words if it fits (its stem still
      // drops at the piece's x); otherwise above them (on a phone the words span the width), where its stem
      // shortens or goes when the piece it belongs to is no longer just below it
      const lines = wordsLines();
      const hits = (x, y) => lines.filter((r) => x < r.right + 14 && x + cw > r.left - 14 && y < r.bottom + 10 && y + ch + drop > r.top - 10);
      const hit = hits(left, top);
      if (hit.length) {
        const beside = Math.max(...hit.map((r) => r.right)) + 22;
        const room = W - (W > 900 ? 150 : 10); // the hour rail stands at the right on a wide screen
        if (beside + cw <= room && beside - at[0] < 200 && !hits(beside, top).length) left = beside;
        else {
          top = Math.min(...lines.map((r) => r.top)) - ch - 18;
          const gap = at[1] - (top + ch);
          drop = gap > 0 && gap <= 48 ? gap : 0;
          if (top < 72) { el.classList.remove("on"); continue; }
        }
      }
      el.style.transform = `translate(${Math.round(left)}px, ${Math.round(top)}px)`;
      el.style.setProperty("--stem", `${Math.round(at[0] - left)}px`);
      el.style.setProperty("--drop", `${Math.round(drop)}px`);
    }
  }

  // the model's places: each asks (a hollow ring and its name and hour), then the line reaches it (gold)
  const placeEls = {};
  function placeEl(id) {
    if (placeEls[id]) return placeEls[id];
    const el = document.createElement("div");
    el.className = "fplace";
    el.innerHTML = '<i aria-hidden="true"></i><b></b><span></span><em>now</em>';
    placesLayer.appendChild(el);
    return (placeEls[id] = el);
  }
  function placesAt(shot, f) {
    const list = places();
    const now = nowPlace(list);
    for (const p of list) {
      const el = placeEl(p.id);
      const asks = meta.shots.m1?.asks?.[p.id], lit = meta.shots.m1?.places?.[p.id];
      const showing = shot === "m1" && asks && f >= (asks.at ?? Infinity) && !(p.id === "night" && f < (lit?.lit ?? Infinity));
      const at = showing ? screen("m1", asks, f) : null;
      if (!at) { el.classList.remove("on"); continue; }
      el.classList.add("on");
      el.classList.toggle("done", f >= (lit?.lit ?? Infinity));
      el.classList.toggle("now", p.id === now);
      el.querySelector("b").textContent = p.label;
      el.querySelector("span").textContent = p.time;
      el.style.transform = `translate(${Math.round(at[0])}px, ${Math.round(at[1])}px)`;
    }
  }
  // the visitor's own hour, from the browser's clock: the last place of the day whose hour has come
  function nowPlace(list) {
    const d = new Date(), m = d.getHours() * 60 + d.getMinutes();
    let best = list[list.length - 1]?.id;
    for (const p of list) if (p.min <= m) best = p.id;
    if (m < list[0].min) best = list[list.length - 1].id;
    return best;
  }

  // ---------------------------------------------------------------- the hour rail
  const railEls = rail ? [...rail.querySelectorAll("[data-part]")] : [];
  function railAt(pos) {
    if (!rail) return;
    const i = idx(pos.part);
    for (const el of railEls) {
      const j = idx(el.dataset.part);
      const span = el.dataset.part === "m1" ? (i <= 1) : j === i;
      el.classList.toggle("here", span);
      el.classList.toggle("past", j < i && !(el.dataset.part === "m1" && i <= 1));
    }
    rail.style.setProperty("--p", (pos.p / pos.total).toFixed(4));
    rail.classList.toggle("off", pos.p > pos.total - 0.2);
  }
  function jump(id) {
    const top = section.getBoundingClientRect().top + scrollY;
    return top + (starts[id] + (id === "m1" ? 0 : 0.02)) * innerHeight;
  }

  // ---------------------------------------------------------------- hold: the same place, without Saekhi
  let holding = false, holdShot = null;
  function holdAt(pos) {
    if (!hold) return;
    const part = PARTS[idx(pos.part)];
    const sh = meta.shots[pos.part];
    const resting = sh?.without && part.hold > 0 && pos.t >= 1 - part.hold && pos.t <= 1 - (part.dip ? DIP : 0) - 0.01;
    hold.classList.toggle("on", !!resting);
    hold.inert = !resting;
    if (resting && holdShot !== pos.part) {
      holdShot = pos.part;
      without.src = `${BASE}/${phone ? "m" : "d"}/${pos.part}/without.webp`;
    }
    if (!resting && holding) release();
  }
  function press(e) { if (e) e.preventDefault(); holding = true; without.classList.add("on"); hold.classList.add("down"); }
  function release() { holding = false; without.classList.remove("on"); hold?.classList.remove("down"); }
  if (hold) {
    hold.addEventListener("pointerdown", press);
    for (const ev of ["pointerup", "pointerleave", "pointercancel", "blur"]) hold.addEventListener(ev, release);
    hold.addEventListener("keydown", (e) => { if ((e.key === " " || e.key === "Enter") && !e.repeat) press(e); });
    hold.addEventListener("keyup", (e) => { if (e.key === " " || e.key === "Enter") release(); });
    hold.addEventListener("contextmenu", (e) => e.preventDefault());
  }

  // ---------------------------------------------------------------- the words of each beat
  let shown = null; // the beat most on screen, whose box the cards keep clear of
  function beatsAt(pos) {
    let best = 0; shown = null;
    for (const [id, el] of Object.entries(beats)) {
      const v = BEATS[id] ? BEATS[id](pos.part, pos.t) : 0;
      el.style.opacity = v.toFixed(3);
      el.style.visibility = v > 0.01 ? "visible" : "hidden";
      el.inert = v < 0.5;
      if (v > 0.3 && v > best && !el.classList.contains("title")) { best = v; shown = el; }
    }
  }
  // the lines of type themselves, not the beat's box: a card may sit beside a short headline line
  const range = document.createRange();
  function wordsLines() {
    if (!shown) return [];
    const s = canvas.getBoundingClientRect(), out = [];
    for (const el of shown.querySelectorAll("h1, h2, p")) {
      range.selectNodeContents(el);
      for (const r of range.getClientRects()) out.push({ left: r.left - s.left, right: r.right - s.left, top: r.top - s.top, bottom: r.bottom - s.top });
    }
    return out;
  }

  // ---------------------------------------------------------------- each frame of the page
  let raf = 0;
  function tick() {
    raf = 0;
    if (!meta) return;
    let pos = position();
    let shot = pos.part;
    // a shot not encoded yet (while the film is still rendering): hold the nearest one that is
    if (!meta.shots[shot]) {
      const have = PARTS.map((p) => p.id).filter((id) => meta.shots[id]);
      if (!have.length) return;
      shot = have.reduce((a, b) => (Math.abs(idx(b) - idx(pos.part)) < Math.abs(idx(a) - idx(pos.part)) ? b : a));
    }
    const part = PARTS[idx(pos.part)];
    const n = meta.shots[shot].frames;
    const moving = shot === pos.part ? clamp(pos.t / (1 - part.hold), 0, 1) : idx(shot) < idx(pos.part) ? 1 : 0;
    const f = moving * (n - 1);
    // the dip to black at a hidden cut: the end of a shot that dips, and the start of the shot after it
    const prev = PARTS[idx(pos.part) - 1];
    let dark = 0;
    if (part.dip) dark = Math.max(dark, smooth(1 - DIP, 1, pos.t));
    if (prev?.dip) dark = Math.max(dark, 1 - smooth(0, DIP, pos.t));
    want = { shot, f: Math.round(f) };
    draw(shot, f);
    veil.style.opacity = dark.toFixed(3);
    // cards and places sit above the words' dark pool, so the dip to black fades them itself
    cardsLayer.style.opacity = placesLayer.style.opacity = (1 - dark).toFixed(3);
    beatsAt(pos);
    cards(shot, f);
    placesAt(shot, f);
    railAt(pos);
    holdAt(pos);
    onBeat?.(pos);
  }
  const ask = () => { if (!raf) raf = requestAnimationFrame(tick); };

  fetch(`${BASE}/film.json`)
    .then((r) => r.json())
    .then((m) => { meta = m; resize(); plan(); pump(); ask(); })
    .catch(() => {});
  addEventListener("scroll", ask, { passive: true });
  addEventListener("resize", () => { resize(); ask(); });
  // keep redrawing while frames arrive, so a decoded frame replaces the nearest one at once
  setInterval(() => { if (!document.hidden) ask(); }, 120);
  return { refresh: () => { lastDraw = ""; ask(); }, jump, nowPlace: () => nowPlace(places()) };
}
