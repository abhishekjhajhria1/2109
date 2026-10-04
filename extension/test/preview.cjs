// Builds a browsable preview of the popup from the real stylesheet.
//
//   node extension/test/preview.cjs [out.html]
//
// The point is that **the preview cannot drift**. A hand-written mockup of a UI
// is wrong within a week and then quietly misleads whoever is judging the
// design. This reads `extension/src/popup.css`, rescopes every rule from the
// document to a `.frame` element, and drops the result into a page that shows
// several frames at once — both themes, side by side, which a popup can never
// do for itself because it only ever gets the OS setting.
//
// What lives here rather than in the extension: fixture data, and the gallery
// around the frames. Everything visual comes from the stylesheet.
//
// If a frame here looks wrong, the stylesheet is wrong. That is the whole idea.

const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const OUT = process.argv[2] || path.join(ROOT, "..", "target", "popup-preview.html");

// ---- rescoping ----------------------------------------------------------
//
// The popup owns a whole document; a frame is one element inside another
// document. Three rules bridge that, and the rest is a mechanical prefix.

/** Splits CSS into top-level blocks, respecting nesting inside `@media`. */
function blocks(css) {
  const out = [];
  let depth = 0;
  let start = 0;

  for (let i = 0; i < css.length; i++) {
    if (css[i] === "{") depth++;
    else if (css[i] === "}") {
      depth--;
      if (depth === 0) {
        out.push(css.slice(start, i + 1));
        start = i + 1;
      }
    }
  }
  const tail = css.slice(start).trim();
  if (tail) out.push(tail);
  return out;
}

function scopeSelector(selector) {
  return selector
    .split(",")
    .map((one) => {
      const s = one.trim();
      if (!s) return s;
      // The popup's document root and body both become the frame itself.
      if (s === ":root" || s === "body") return ".frame";
      if (s === "#app") return ".frame .app";
      // A universal reset would escape the frame and hit the whole page.
      if (s === "*" || s.startsWith("*,")) return null;
      if (s.startsWith(".frame")) return s;
      return `.frame ${s}`;
    })
    .filter(Boolean)
    .join(",\n");
}

function scopeRule(rule) {
  const brace = rule.indexOf("{");
  if (brace === -1) return "";
  const selector = scopeSelector(rule.slice(0, brace));
  if (!selector) return "";
  return `${selector} ${rule.slice(brace)}`;
}

/**
 * Rewrites the stylesheet so every rule applies inside `.frame`.
 *
 * The dark-mode block is the interesting one: in the popup it is a media query
 * the OS decides, and here it has to become a plain class so both themes can be
 * on screen together. Its inner `:root` becomes `.frame[data-sky="dark"]`, and
 * the light tokens on bare `:root` become `.frame[data-sky="light"]`.
 */
function rescope(css) {
  const out = [];

  for (const block of blocks(css)) {
    const trimmed = block.trim();
    if (!trimmed) continue;

    if (trimmed.startsWith("@media")) {
      const head = trimmed.slice(0, trimmed.indexOf("{"));
      const body = trimmed.slice(trimmed.indexOf("{") + 1, trimmed.lastIndexOf("}"));

      if (/prefers-color-scheme:\s*dark/.test(head)) {
        // Unwrap: the media query becomes the [data-sky] attribute.
        for (const inner of blocks(body)) {
          const rule = inner.trim();
          if (!rule) continue;
          const brace = rule.indexOf("{");
          const sel = rule.slice(0, brace).trim();
          const decls = rule.slice(brace);
          out.push(sel === ":root" ? `.frame[data-sky="dark"] ${decls}` : scopeRule(rule));
        }
        continue;
      }

      // Anything else (reduced motion) stays a media query, scoped inside.
      const inner = blocks(body).map(scopeRule).filter(Boolean).join("\n\n");
      out.push(`${head}{\n${inner}\n}`);
      continue;
    }

    const brace = trimmed.indexOf("{");
    const sel = brace === -1 ? "" : trimmed.slice(0, brace).trim();

    if (sel === ":root") {
      out.push(`.frame[data-sky="light"] ${trimmed.slice(brace)}`);
      continue;
    }

    const scoped = scopeRule(trimmed);
    if (scoped) out.push(scoped);
  }

  return out.join("\n\n");
}

// ---- the page -----------------------------------------------------------

const CHROME = `
  :root {
    --page-bg: #f4f5f8;
    --page-panel: #ffffff;
    --page-rule: #dfe2ea;
    --page-ink: #16181f;
    --page-soft: #5a6072;
    --page-faint: #8b91a2;
    --page-mark: #a85436;
    --display: "Newsreader", ui-serif, Georgia, serif;
    --pmono: "IBM Plex Mono", ui-monospace, Menlo, monospace;
    --pui: system-ui, -apple-system, "Segoe UI", sans-serif;
  }
  @media (prefers-color-scheme: dark) {
    :root:not([data-theme="light"]) {
      --page-bg: #0a0b11; --page-panel: #12141c; --page-rule: #242835;
      --page-ink: #e9eaf2; --page-soft: #8c92a6; --page-faint: #636980;
      --page-mark: #dda45c;
    }
  }
  :root[data-theme="dark"] {
    --page-bg: #0a0b11; --page-panel: #12141c; --page-rule: #242835;
    --page-ink: #e9eaf2; --page-soft: #8c92a6; --page-faint: #636980;
    --page-mark: #dda45c;
  }

  *, *::before, *::after { box-sizing: border-box; }

  body {
    margin: 0; padding: 0 20px 88px;
    background: var(--page-bg); color: var(--page-ink);
    font-family: var(--pui); line-height: 1.55;
  }
  .wrap { max-width: 1120px; margin: 0 auto; }

  header { padding: 76px 0 40px; border-bottom: 1px solid var(--page-rule); }
  .eyebrow {
    font-family: var(--pmono); font-size: 10px; letter-spacing: 0.2em;
    text-transform: uppercase; color: var(--page-faint); margin: 0 0 18px;
  }
  .page-title {
    font-family: var(--display); font-size: clamp(32px, 5.6vw, 50px);
    font-weight: 300; letter-spacing: -0.022em; line-height: 1.06;
    margin: 0 0 20px; text-wrap: balance;
  }
  .lede { font-size: 17px; line-height: 1.6; color: var(--page-soft); max-width: 60ch; margin: 0; }
  .lede strong { color: var(--page-ink); font-weight: 500; }

  section { padding: 54px 0 0; }
  h2 {
    font-family: var(--display); font-size: 27px; font-weight: 400;
    letter-spacing: -0.015em; margin: 0 0 8px;
  }
  .note { color: var(--page-soft); font-size: 14.5px; max-width: 68ch; margin: 0 0 28px; }
  .note code {
    font-family: var(--pmono); font-size: 12.5px; background: var(--page-panel);
    border: 1px solid var(--page-rule); border-radius: 4px; padding: 1px 5px;
  }

  .gallery { display: flex; flex-wrap: wrap; gap: 30px; align-items: flex-start; }
  .specimen { display: flex; flex-direction: column; gap: 11px; }
  .caption {
    font-family: var(--pmono); font-size: 10px; letter-spacing: 0.14em;
    text-transform: uppercase; color: var(--page-faint); margin: 0;
  }
  .caption b { color: var(--page-ink); font-weight: 500; }

  /* The frame's size, type and colour all come from the generated block
     below — this only rounds the corner and lifts it off the page. */
  .frame {
    border-radius: 15px; overflow: hidden; position: relative;
    box-shadow: 0 20px 46px rgba(0, 0, 0, 0.18);
  }

  .ramp { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 14px; }
  .swatch {
    border: 1px solid var(--page-rule); border-radius: 12px;
    overflow: hidden; background: var(--page-panel);
  }
  .swatch .band { height: 58px; display: flex; }
  .swatch .band > div { flex: 1; display: grid; place-items: center; }
  .swatch .band svg {
    width: 17px; height: 17px; fill: none;
    stroke-width: 2; stroke-linecap: round; stroke-linejoin: round;
  }
  .swatch .meta { padding: 12px 14px; }
  .swatch .name { font-size: 13.5px; font-weight: 600; }
  .swatch .desc { font-size: 12.5px; color: var(--page-soft); margin-top: 2px; }
  .swatch .hex {
    font-family: var(--pmono); font-size: 10.5px; color: var(--page-faint);
    margin-top: 8px; display: flex; gap: 12px;
  }

  .decisions {
    display: grid; gap: 1px; background: var(--page-rule);
    border: 1px solid var(--page-rule); border-radius: 13px; overflow: hidden;
  }
  .decision { background: var(--page-panel); padding: 20px 22px; }
  .decision h4 {
    margin: 0 0 6px; font-size: 15px; font-weight: 600;
    display: flex; align-items: baseline; gap: 9px;
  }
  .decision h4 span {
    font-family: var(--pmono); font-size: 10px; letter-spacing: 0.12em;
    text-transform: uppercase; color: var(--page-mark);
  }
  .decision p { margin: 0; font-size: 14px; color: var(--page-soft); max-width: 76ch; }

  footer {
    margin-top: 62px; padding-top: 24px; border-top: 1px solid var(--page-rule);
    font-size: 13px; color: var(--page-faint);
  }
  footer code { font-family: var(--pmono); font-size: 12px; }
`;

const BODY = `
<div class="wrap">
  <header>
    <p class="eyebrow">Nogging &middot; extension popup &middot; the stylesheet on a 2 Sep fixture</p>
    <p class="page-title">Type between hairlines.<br>Colour only means heat.</p>
    <p class="lede">
      Since 24 Sep 2026 the popup is a <strong>ledger</strong>, as the phone is: rows of type
      between hairlines, no panel, no tile in a temperature. Where a row is about a concept its
      temperature travels as a pip beside its own word. <strong>This gallery draws the real
      stylesheet over a fixture written on 2 Sep</strong>, so some blocks below show markup the
      popup no longer has; <code>test/camera.cjs</code> photographs the real extension after a
      reader has used it, and is the picture to trust.
    </p>
  </header>

  <section>
    <h2>Today, in both skies</h2>
    <p class="note">
      The home screen, because the question a candidate opens this to ask is &ldquo;what
      should I do now&rdquo;. Attention is ordered: work that is due beats knowledge that is
      slipping, which beats reading that is waiting &mdash; and the headline names only one of
      them, since a headline that lists everything is a list.
    </p>
    <div class="gallery" id="today-gallery"></div>
  </section>

  <section>
    <h2>Before it knows you</h2>
    <p class="note">
      The failure mode of every second-brain app is the empty first day. An empty sky is still
      a sky &mdash; faint unlit points, waiting. The census bar only appears once there is
      something to count, and untouched concepts get an <em>outlined</em> tile rather than a
      filled one, so &ldquo;not started&rdquo; never competes with anything that has been.
    </p>
    <div class="gallery" id="states-gallery"></div>
  </section>

  <section>
    <h2>Map and Library</h2>
    <p class="note">
      The map is the same renderer as the sliver at larger scale. Node size carries state and
      recall modulates it, so a mastered concept unseen for months looks like it is fading
      rather than fine. Positions are hashed from concept ids: a star never moves between
      openings. In the Library the tile takes its glyph from what the thing is &mdash; page,
      play, quote &mdash; the one place the icon carries information the colour does not.
    </p>
    <div class="gallery" id="panes-gallery"></div>
  </section>

  <section>
    <h2>The companion</h2>
    <p class="note">
      One observation, then what to do with the time &mdash; and hidden far more often than
      it is shown, because silence is the common case and a companion that finds something
      to say every day is one that is making things up. It gets a left rule and no panel: a
      boxed, tinted callout reads as an alert, and this is a remark. The rule is the only
      mark in the whole design that carries no temperature, because what it says is
      <em>about</em> your learning state without being one. The tone picker shows a real
      sentence under it &mdash; nobody can choose a voice from the word &ldquo;roast&rdquo;,
      and everybody can choose one from a line.
    </p>
    <div class="gallery" id="companion-gallery"></div>
  </section>

  <section>
    <h2>How one thing works</h2>
    <p class="note">
      The one screen where colour is the content rather than a label on it. Every name is a
      star at <em>this</em> reader&rsquo;s temperature, so the pattern of warm and cold across
      a page answers &ldquo;how much of this do I already hold&rdquo; before a word is read
      &mdash; and the same page reads differently to two people, which is the thing an
      encyclopaedia structurally cannot do. Chips rather than rows: eight rows is a scroll,
      eight stars is a constellation. The gap sentence names what will not land yet and points
      at it; it never withholds the page, because the one property this surface has that the
      roadmap does not is that you can open it anywhere.
    </p>
    <div class="gallery" id="workings-gallery"></div>
  </section>

  <section>
    <h2>The stellar sequence</h2>
    <p class="note">
      Real stars run red &rarr; amber &rarr; white &rarr; blue-white as they get hotter, and
      knowledge is read the same way. Cooling is shifted violet so it can never be mistaken
      for barely-seen. Each hue is muted a step from full chroma &mdash; five of them share a
      list, and at full saturation one always wins.
    </p>
    <div class="ramp" id="ramp"></div>
  </section>

  <section>
    <h2>Decisions worth arguing with</h2>
    <div class="decisions" id="decisions"></div>
  </section>

  <footer>
    <p>
      Generated from <code>extension/src/popup.css</code> by
      <code>extension/test/preview.cjs</code>. Every rule above is the shipping stylesheet
      with its selectors rescoped to a frame, so this page cannot drift from the extension.
      Fixture data and the gallery are the generator&rsquo;s; everything visual is not.
    </p>
  </footer>
</div>
`;

// The fixture script. Mirrors popup.js's renderer rather than importing it,
// because popup.js talks to `chrome.runtime` on load and there is no extension
// here — but the drawing maths is copied verbatim and must stay that way.
const SCRIPT = String.raw`
const NS = "http://www.w3.org/2000/svg";
const TEMPERATURES = ["mastered", "encoded", "seen", "cooling", "unlit"];
const WORDS = { mastered: "mastered", encoded: "learned", seen: "seen", cooling: "slipping", unlit: "untouched" };

// Copied verbatim from popup.js, shapes-as-data and all — no innerHTML here
// either, so the preview cannot demonstrate a pattern the extension forbids.
const GLYPHS = {
  review: [
    ["rect", { x: 3.5, y: 5.5, width: 17, height: 13, rx: 2.5 }],
    ["path", { d: "M3.5 10h17" }],
  ],
  slipping: [["path", { d: "M12 5.5v10" }], ["path", { d: "M7.8 11.8 12 16l4.2-4.2" }]],
  saved: [["path", { d: "M6.5 4.5h11v15l-5.5-4-5.5 4z" }]],
  concept: [["circle", { cx: 12, cy: 12, r: 6.2 }]],
  article: [["path", { d: "M6 3.5h7.5L18 8v12.5H6z" }], ["path", { d: "M13.5 3.5V8H18" }]],
  video: [["path", { d: "M8.5 5.5v13l10.5-6.5z" }]],
  pdf: [["path", { d: "M6 3.5h7.5L18 8v12.5H6z" }], ["path", { d: "M9 15h6" }]],
  selection: [
    ["path", { d: "M6 8h12" }],
    ["path", { d: "M6 12h12" }],
    ["path", { d: "M6 16h7" }],
  ],
  chevron: [["path", { d: "m1.5 1.5 5 5.5-5 5.5" }]],
};

function hashToUnit(text, salt) {
  let hash = 2166136261 ^ salt;
  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  return ((hash >>> 0) % 10000) / 10000;
}

function drawSky(canvas, nodes, opts) {
  const { density = 2400, scale = 1 } = opts || {};
  const ratio = window.devicePixelRatio || 1;
  const width = canvas.clientWidth, height = canvas.clientHeight;
  if (!width || !height) return;
  canvas.width = Math.round(width * ratio);
  canvas.height = Math.round(height * ratio);

  const ctx = canvas.getContext("2d");
  ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
  ctx.clearRect(0, 0, width, height);

  const cs = getComputedStyle(canvas);
  const token = (n) => cs.getPropertyValue(n).trim();
  const glow = token("--glow") === "1";
  const palette = Object.fromEntries(TEMPERATURES.map((s) => [s, token("--t-" + s)]));

  if (!nodes.length) {
    ctx.fillStyle = palette.unlit;
    ctx.globalAlpha = 0.55;
    for (let i = 0; i < Math.round((width * height) / 900); i++) {
      ctx.beginPath();
      ctx.arc(hashToUnit("empty-" + i, 7) * width, hashToUnit("empty-" + i, 13) * height, 1.3, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;
    return;
  }

  const inset = 14 * scale;
  const placed = nodes.slice(0, 220).map((n) => Object.assign({}, n, {
    x: inset + hashToUnit(n.id, 3) * (width - inset * 2),
    y: inset + hashToUnit(n.id, 11) * (height - inset * 2),
    r: scale * (1.8 + (n.state === "mastered" ? 2.4 : n.state === "encoded" ? 1.5 : 0.7))
      * (0.72 + 0.28 * (n.recall == null ? 1 : n.recall)),
  }));

  ctx.strokeStyle = token("--d-link");
  ctx.lineWidth = 1;
  for (let i = 0; i < placed.length; i++) {
    for (let j = i + 1; j < placed.length; j++) {
      const dx = placed[i].x - placed[j].x, dy = placed[i].y - placed[j].y;
      if (dx * dx + dy * dy < density) {
        ctx.beginPath();
        ctx.moveTo(placed[i].x, placed[i].y);
        ctx.lineTo(placed[j].x, placed[j].y);
        ctx.stroke();
      }
    }
  }

  for (const n of placed) {
    const fill = palette[n.state] || palette.unlit;
    ctx.fillStyle = fill;
    if (glow && (n.state === "mastered" || n.state === "encoded")) {
      ctx.shadowColor = fill;
      ctx.shadowBlur = (n.state === "mastered" ? 11 : 6) * scale;
    } else ctx.shadowBlur = 0;
    ctx.beginPath();
    ctx.arc(n.x, n.y, n.r, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.shadowBlur = 0;
}

const SUBJECTS = [
  "quant/arithmetic/ratio-proportion", "quant/arithmetic/percentages", "quant/algebra/linear-equations",
  "quant/algebra/quadratics", "quant/geometry/triangles", "quant/geometry/circles",
  "quant/numbers/divisibility", "quant/numbers/remainders", "verbal/rc/inference",
  "verbal/rc/main-idea", "verbal/cr/assumption", "verbal/cr/strengthen", "verbal/cr/weaken",
  "verbal/sc/modifiers", "verbal/sc/parallelism", "data/tables/interpretation",
  "quant/probability/combinations", "quant/probability/conditional", "quant/sequences/ap",
  "quant/sequences/gp", "verbal/cr/boldface", "verbal/rc/tone", "quant/geometry/coordinate",
  "quant/mensuration/volumes", "quant/arithmetic/time-work", "quant/arithmetic/speed-distance",
  "verbal/sc/subject-verb", "verbal/cr/evaluate", "data/graphs/reading", "quant/algebra/inequalities",
];

function makeNodes(count, mix) {
  const states = [];
  for (const key of Object.keys(mix)) for (let i = 0; i < mix[key]; i++) states.push(key);
  return states.slice(0, count).map((state, i) => ({
    id: SUBJECTS[i % SUBJECTS.length] + "-" + i,
    state,
    recall: state === "cooling" ? 0.55 : state === "mastered" ? 0.94 : 0.8,
  }));
}

const MATURE_MIX = { mastered: 14, encoded: 19, seen: 22, cooling: 5, unlit: 34 };
const EARLY_MIX = { encoded: 2, seen: 5, unlit: 11 };
const matureNodes = makeNodes(94, MATURE_MIX);
const earlyNodes = makeNodes(18, EARLY_MIX);

const el = (tag, cls, text) => {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text !== undefined) node.textContent = text;
  return node;
};

function svgOf(shapes, viewBox) {
  const svg = document.createElementNS(NS, "svg");
  svg.setAttribute("viewBox", viewBox || "0 0 24 24");
  svg.setAttribute("aria-hidden", "true");
  for (const [tag, attrs] of shapes) {
    const shape = document.createElementNS(NS, tag);
    for (const [name, value] of Object.entries(attrs)) shape.setAttribute(name, value);
    svg.appendChild(shape);
  }
  return svg;
}

function tile(state, glyph) {
  const t = el("span", "tile");
  if (state) t.dataset.state = state;
  t.appendChild(svgOf(GLYPHS[glyph] || GLYPHS.concept));
  return t;
}

function chevron() {
  const c = el("span", "chev");
  c.appendChild(svgOf(GLYPHS.chevron, "0 0 8 14"));
  return c;
}

const pip = (state) => {
  const p = el("span", "pip");
  if (state) p.dataset.state = state;
  return p;
};

function row(o) {
  const r = el("div", "row");
  const main = el("div", "row-main");
  main.appendChild(el("div", "row-t", o.title));
  if (o.sub) main.appendChild(el("div", "row-s", o.sub));
  r.append(tile(o.state, o.glyph), main);
  if (o.count !== undefined) r.appendChild(el("span", "row-n", String(o.count)));
  if (o.acts) r.appendChild(chevron());
  return r;
}

function rowsOf(items) {
  const list = el("div", "rows");
  for (const item of items) list.appendChild(row(item));
  return list;
}

function censusBlock(mix) {
  const wrap = el("div", "census");
  const bar = el("div", "census-bar");
  const legend = el("ul", "legend");
  for (const state of TEMPERATURES) {
    const n = mix[state] || 0;
    if (!n) continue;
    const seg = el("div", "census-seg");
    seg.dataset.state = state;
    seg.style.flexGrow = String(n);
    bar.appendChild(seg);
    const li = el("li");
    li.append(pip(state), el("b", null, String(n)), document.createTextNode(" " + WORDS[state]));
    legend.appendChild(li);
  }
  wrap.append(bar, legend);
  return wrap;
}

function navbar(active) {
  const nav = el("nav", "navbar");
  for (const name of ["Today", "Map", "Library"]) {
    const b = el("div", "nav-btn");
    b.setAttribute("aria-selected", String(name === active));
    b.append(el("span", "dot"), document.createTextNode(name));
    nav.appendChild(b);
  }
  return nav;
}

const skies = [];
function addSky(parent, nodes, id, opts) {
  const c = el("canvas", "sky");
  c.id = id;
  parent.appendChild(c);
  skies.push({ canvas: c, nodes, opts });
}

function head(title, label) {
  const h = el("div", "pane-head");
  const t = el("h1", null, title);
  h.append(t, el("span", "label", label));
  return h;
}

function frame(sky, build) {
  const f = el("div", "frame");
  f.dataset.sky = sky;
  const app = el("div", "app");
  build(app);
  f.appendChild(app);
  return f;
}

function specimen(label, detail, node) {
  const s = el("div", "specimen");
  const cap = el("p", "caption");
  cap.append(el("b", null, label), document.createTextNode(" · " + detail));
  s.append(node, cap);
  return s;
}

function pane(extra) {
  const p = el("section", "pane on");
  if (extra) p.classList.add(extra);
  return p;
}

function buildToday(app) {
  addSky(app, matureNodes, "sliver", { density: 2400, scale: 1 });
  const p = pane();
  p.appendChild(head("Today", "Fri 29 Aug"));
  const h = el("p", "headline");
  h.append(el("em", null, "12 cards"), document.createTextNode(" ready to review — about 9 minutes."));
  p.appendChild(h);
  p.appendChild(censusBlock(MATURE_MIX));
  p.appendChild(rowsOf([
    { state: "encoded", glyph: "review", title: "Due for review", sub: "about 9 min", count: 12 },
    { state: "cooling", glyph: "slipping", title: "Slipping away", sub: "recall below target", count: 5 },
    { state: "seen", glyph: "saved", title: "Saved, unread", sub: "1h 12m of reading", count: 7, acts: true },
  ]));
  p.appendChild(companionBlock({
    said: "3 concepts are cooling while 6 new things wait unread.",
    plan: [
      ["review", "encoded", "Review 12 cards - about 9 minutes.", "9m"],
      ["watch", "seen", "Watch \"CAT 2024 Quant walkthrough\" - 42 minutes.", "42m"],
      ["wander", "unlit", "Or just look at how remainders work. No reason needed.", null],
    ],
  }));

  const offer = el("p", "offer");
  offer.append(el("strong", null, "Look underneath"),
    document.createTextNode("You keep missing the same card. Something beneath it may be missing."));
  p.appendChild(offer);
  p.appendChild(el("div", "primary", "Save this page"));
  app.append(p, navbar("Today"));
}

/**
 * The companion, as Today shows it.
 *
 * A left rule and no panel: a boxed, tinted callout reads as an alert and this
 * is a remark. The rule is ink rather than a temperature - what it says is
 * *about* your learning state without being one, and it is the only mark in the
 * whole design that carries no temperature.
 */
function companionBlock({ said, plan }) {
  const block = el("div", "companion");
  block.appendChild(el("p", "voice", said));
  block.appendChild(rowsOf(
    plan.map(([kind, state, title, sub]) => ({
      state,
      glyph: { review: "review", watch: "video", read: "article", wander: "concept" }[kind],
      title,
      sub,
    }))
  ));
  block.appendChild(el("div", "tune", "Tune this"));
  return block;
}

function buildTuning(app) {
  const surface = el("section", "setup");

  const bar = el("div", "workings-head");
  bar.append(el("h2", "setup-title", "The companion"), el("div", "quit", "Done"));

  const body = el("div", "setup-body");

  const pick = (label, options, note) => {
    const section = el("section", "part");
    section.appendChild(el("span", "label", label));
    const row = el("div", "choices");
    for (const [name, detail, on] of options) {
      const choice = el("div", "choice");
      choice.setAttribute("aria-checked", String(Boolean(on)));
      choice.append(el("b", null, name));
      if (detail) choice.append(el("span", null, detail));
      row.appendChild(choice);
    }
    section.appendChild(row);
    if (note) section.appendChild(el("p", "sub", note));
    return section;
  };

  body.appendChild(pick(
    "How should it talk to you?",
    [["Plain", "States it and stops."], ["Warm", "Kind about it."],
     ["Roast", "Blunt, and allowed to be funny.", true]],
    "“14 unopened, oldest 31 days. At this point it is not a reading list, it is a museum.”"
  ));

  const when = el("section", "part");
  when.appendChild(el("span", "label", "When do you mean to work?"));
  const days = el("div", "choices days");
  for (const [name, on] of [["M", true], ["T", true], ["W", true], ["T", true],
    ["F", true], ["S", false], ["S", false]]) {
    const day = el("div", "choice");
    day.setAttribute("aria-checked", String(on));
    day.append(el("b", null, name));
    days.appendChild(day);
  }
  when.appendChild(days);
  const dials = el("div", "dials");
  for (const [word, value] of [["around", "19:00"], ["for", "40m"]]) {
    const dial = el("label", "dial");
    // A real select element, so the frame is styled by the real stylesheet
    // rather than by something invented for the preview.
    const select = el("select");
    select.appendChild(el("option", null, value));
    dial.append(el("span", null, word), select);
    dials.appendChild(dial);
  }
  when.appendChild(dials);
  when.appendChild(el("p", "sub",
    "It will say at most one thing a day, inside that window, and only when it has "
    + "something true to say. Leave every day off and it never speaks first."));
  body.appendChild(when);

  body.appendChild(pick(
    "May it notice when you are free?",
    [["No", "It waits to be opened."], ["Yes", "Idle to active, nothing else.", true]],
    "Chrome can tell the extension that your machine went from idle to active — nothing "
    + "about which apps you use, which sites you visit, or what you are doing. It is off "
    + "until you turn it on, and you can turn it back off here."
  ));

  surface.append(bar, body);
  app.append(surface, navbar("Today"));
}

function buildEmpty(app) {
  addSky(app, [], "sliver", {});
  const p = pane();
  p.appendChild(head("Today", "Fri 29 Aug"));
  p.appendChild(el("p", "headline", "Nothing here yet. Save something worth keeping."));
  p.appendChild(rowsOf([{ state: "unlit", glyph: "concept", title: "Nothing waiting", sub: "you are caught up" }]));
  p.appendChild(el("div", "primary", "Save this page"));
  app.append(p, navbar("Today"));
}

function buildEarly(app) {
  addSky(app, earlyNodes, "sliver", { density: 2400, scale: 1 });
  const p = pane();
  p.appendChild(head("Today", "Fri 29 Aug"));
  const h = el("p", "headline");
  h.append(el("em", null, "3 things"), document.createTextNode(" waiting — 24m of reading."));
  p.appendChild(h);
  p.appendChild(censusBlock(EARLY_MIX));
  p.appendChild(rowsOf([
    { state: "seen", glyph: "saved", title: "Saved, unread", sub: "24m of reading", count: 3, acts: true },
  ]));
  const g = el("div", "group");
  g.appendChild(el("span", "label", "Up next"));
  g.appendChild(rowsOf([
    { state: "unlit", glyph: "concept", title: "Ratio proportion" },
    { state: "unlit", glyph: "concept", title: "Percentages" },
  ]));
  p.appendChild(g);
  const offer = el("p", "offer");
  offer.append(el("strong", null, "Mark what matters"),
    document.createTextNode("You have saved a few things. You can start marking the parts worth keeping."));
  p.appendChild(offer);
  p.appendChild(el("div", "primary", "Save this page"));
  app.append(p, navbar("Today"));
}

function buildMap(app) {
  const p = pane();
  p.appendChild(head("Map", "94 concepts"));
  addSky(p, matureNodes, "atlas", { density: 5200, scale: 1.35 });
  const legend = el("ul", "legend inline");
  for (const state of TEMPERATURES) {
    const li = el("li");
    li.append(pip(state), document.createTextNode(WORDS[state]));
    legend.appendChild(li);
  }
  p.appendChild(legend);
  app.append(p, navbar("Map"));
}

const LIBRARY = [
  ["Ratio and Proportion — the only three forms that matter", "article · 6 min · 4 marked", "article"],
  ["Sentence Correction: modifier placement", "article · 9 min", "article"],
  ["CAT 2024 Quant — full solutions walkthrough", "video · 42 min", "video"],
  ["Why remainders repeat: a cycle argument", "article · 5 min · 2 marked", "article"],
  ["Assumption questions, negated", "selection · 1 min", "selection"],
  ["Geometry formula sheet", "pdf", "pdf"],
  ["Reading under time pressure", "article · 11 min", "article"],
];

function buildLibrary(app) {
  addSky(app, matureNodes, "sliver", { density: 2400, scale: 1 });
  const p = pane();
  p.appendChild(head("Library", "7 items"));
  p.appendChild(rowsOf(LIBRARY.map((r) => ({ state: "seen", glyph: r[2], title: r[0], sub: r[1], acts: true }))));
  app.append(p, navbar("Library"));
}

// ---- workings ---------------------------------------------------------
//
// The surface where colour stops being a label and becomes the content: the
// pattern of warm and cold across one page is the answer to "how much of this
// do I already hold", which is the thing an encyclopaedia cannot show. Two
// specimens, because the same page has to serve the syllabus and the sofa.

function starChip(state, name) {
  const chip = el("div", "star");
  chip.dataset.state = state;
  chip.append(pip(state), document.createTextNode(name));
  return chip;
}

function partOf(label, stars, more) {
  const section = el("section", "part");
  section.appendChild(el("span", "label", label));
  const row = el("div", "stars");
  for (const [state, name] of stars) row.appendChild(starChip(state, name));
  if (more) row.appendChild(el("span", "more", "+" + more + " more"));
  section.appendChild(row);
  return section;
}

function workingsFrame({ subject, state, you, gap, parts, previous }) {
  return (app) => {
    const surface = el("section", "workings");

    const bar = el("div", "workings-head");
    const back = el("div", "back");
    back.append(svgOf(GLYPHS.chevron, "0 0 8 14"), document.createTextNode(previous));
    bar.append(back, el("div", "quit", "Close"));

    const body = el("div", "workings-body");
    const head = el("div", "subject");
    head.append(pip(state), el("h2", null, subject));
    body.append(head, el("p", "you", you));

    if (gap) {
      const line = el("p", "gapline");
      line.append(
        document.createTextNode(gap[0]),
        el("b", "name", gap[1]),
        document.createTextNode(gap[2])
      );
      body.appendChild(line);
    }

    const sections = el("div");
    for (const [label, stars, more] of parts) sections.appendChild(partOf(label, stars, more));
    body.appendChild(sections);

    const legend = el("ul", "legend inline");
    for (const state of TEMPERATURES) {
      const item = el("li");
      item.append(pip(state), document.createTextNode(WORDS[state]));
      legend.appendChild(item);
    }
    body.appendChild(legend);

    surface.append(bar, body);
    app.append(surface, navbar("Map"));
  };
}

const buildWorkingsSyllabus = workingsFrame({
  subject: "Bayes theorem",
  state: "cooling",
  you: "You knew this. It is slipping.",
  gap: ["One part of this will not land yet: ", "conditional probability", ". Start there."],
  previous: "Probability",
  parts: [
    ["Stands on", [
      ["unlit", "Conditional probability"],
      ["mastered", "Sample space"],
      ["encoded", "Independence"],
    ]],
    ["Inside it", [["seen", "Prior"], ["unlit", "Likelihood"], ["seen", "Posterior"]]],
    ["Shown by", [["mastered", "The two-child problem"], ["unlit", "Medical testing"]]],
    ["The same idea elsewhere", [
      ["encoded", "Expected value"],
      ["cooling", "Permutations"],
      ["unlit", "Markov chains"],
    ], 6],
  ],
});

// Zippers are not on the GMAT, and that is the point: this is the surface a
// user can arrive at with no goal, and the one that carries the app after the
// exam is over. See ADR-0013.
const buildWorkingsCuriosity = workingsFrame({
  subject: "Zipper",
  state: "seen",
  you: "You have read about this. Opening this lit it on your map.",
  gap: ["One part of this will not land yet: ", "friction", ". Start there."],
  previous: "The screw",
  parts: [
    ["Stands on", [["mastered", "Inclined plane"], ["unlit", "Friction"]]],
    ["Inside it", [["seen", "Slider"], ["unlit", "Teeth"], ["unlit", "Tape"]]],
    ["The same idea elsewhere", [
      ["mastered", "The screw"],
      ["encoded", "The wedge"],
      ["unlit", "The ramp"],
      ["unlit", "The chisel"],
    ]],
  ],
});

document.getElementById("today-gallery").append(
  specimen("Dark", "the sky", frame("dark", buildToday)),
  specimen("Light", "the chart", frame("light", buildToday)),
);
document.getElementById("states-gallery").append(
  specimen("First run", "an empty sky, not an empty box", frame("dark", buildEmpty)),
  specimen("Week one", "first stars, ladder offers highlighting", frame("dark", buildEarly)),
  specimen("Week one", "same state, chart", frame("light", buildEarly)),
);
document.getElementById("panes-gallery").append(
  specimen("Map", "94 concepts, five temperatures", frame("dark", buildMap)),
  specimen("Map", "chart", frame("light", buildMap)),
  specimen("Library", "glyph follows the kind", frame("light", buildLibrary)),
);
document.getElementById("companion-gallery").append(
  specimen("Tuning", "three questions, asked out loud", frame("dark", buildTuning)),
  specimen("Tuning", "on paper", frame("light", buildTuning)),
);
document.getElementById("workings-gallery").append(
  specimen("Workings", "a syllabus concept, half held", frame("dark", buildWorkingsSyllabus)),
  specimen("Workings", "the same page, on paper", frame("light", buildWorkingsSyllabus)),
  specimen("Workings", "no syllabus, no goal, still lights stars", frame("dark", buildWorkingsCuriosity)),
);

const RAMP = [
  ["Unlit", "In the syllabus, never touched. Outlined, not filled — it should not compete", "concept"],
  ["Seen", "Read once. A dim red star: the coolest thing that still burns", "saved"],
  ["Encoded", "Reviewed and holding. Amber", "review"],
  ["Mastered", "Blue-white — the hottest star, and the top of the scale", "concept"],
  ["Cooling", "Was known, now slipping. Violet-shifted so it never reads as merely seen", "slipping"],
];

// Read the swatch values back out of the generated stylesheet rather than
// repeating them, so the ramp cannot disagree with the frames above it.
function tokenFor(sky, name) {
  const probe = el("div", "frame");
  probe.dataset.sky = sky;
  probe.style.position = "absolute";
  probe.style.visibility = "hidden";
  document.body.appendChild(probe);
  const value = getComputedStyle(probe).getPropertyValue(name).trim();
  probe.remove();
  return value;
}

const ramp = document.getElementById("ramp");
for (const [name, desc, glyph] of RAMP) {
  const key = "--t-" + name.toLowerCase();
  const light = tokenFor("light", key), dark = tokenFor("dark", key);

  const s = el("div", "swatch");
  const band = el("div", "band");
  for (const [bg, fg] of [[light, tokenFor("light", "--ground")], [dark, tokenFor("dark", "--ground")]]) {
    const cell = el("div");
    cell.style.background = bg;
    const g = svgOf(GLYPHS[glyph]);
    g.style.stroke = fg;
    cell.appendChild(g);
    band.appendChild(cell);
  }
  const meta = el("div", "meta");
  meta.appendChild(el("div", "name", name));
  meta.appendChild(el("div", "desc", desc));
  const hex = el("div", "hex");
  hex.append(el("span", null, "chart " + light), el("span", null, "sky " + dark));
  meta.appendChild(hex);
  s.append(band, meta);
  ramp.appendChild(s);
}

const DECISIONS = [
  ["Grouped, not fenced", "Changed", "Each row used to be its own bordered card with a gap between. Six outlines read as six things competing, not as a list. Now it is one filled panel with hairline dividers — and the dividers start at the text, not the panel edge, because a rule running into a corner radius makes the corner look broken."],
  ["The panel has no outline", "Changed", "It separates from the pane by fill alone: white on a faintly cool grey. Dark mode gets a whisper of a ring at 4.5% white, and only because two near-black fills genuinely cannot separate on value."],
  ["Colour moved into a tile", "Changed", "An 8px dot was carrying the whole temperature scale. A 26px saturated rounded square carries far more colour without spilling it across the row, and the glyph is punched out in the ground colour — near-white on the chart, near-black in the sky — so one rule keeps it legible in both themes."],
  ["Unlit is outlined, not filled", "New", "Every other temperature gets a solid tile. Untouched gets a 1.5px ring and a faint glyph, so a syllabus full of things you have not started does not shout as loudly as the things you have."],
  ["No brand accent", "Kept", "Chrome is ink. An accent would compete with the map on a screen whose entire job is showing what you know — and it collided with blue-white mastery, which is now the top of the scale."],
  ["Muted a step from full chroma", "Changed", "The old amber was #E9A544 and glared against near-black. Every hue came down a step: five temperatures share a list, and at full saturation one always wins the row."],
  ["System type, named honestly", "Fixed", "The stylesheet asked for Fraunces and IBM Plex Sans. MV3 extension pages cannot load remote fonts, so both silently fell back and the design described something no user ever saw. ui-serif gives New York on macOS and Georgia on Windows: real faces, already installed, zero bytes."],
  ["Recall modulates size", "New", "A mastered concept unseen for months should look like it is fading rather than fine. Node radius carries state and is then scaled by current recall, so decay shows before it becomes a category change."],
];

const dec = document.getElementById("decisions");
for (const [title, tag, body] of DECISIONS) {
  const d = el("div", "decision");
  const h = el("h4");
  h.append(document.createTextNode(title), el("span", null, tag));
  d.append(h, el("p", null, body));
  dec.appendChild(d);
}

const paint = () => skies.forEach((s) => drawSky(s.canvas, s.nodes, s.opts));
requestAnimationFrame(paint);
window.addEventListener("resize", paint);
`;

// ---- build ---------------------------------------------------------------

const css = fs.readFileSync(path.join(ROOT, "src", "popup.css"), "utf8");
const scoped = rescope(css);

const page = `<title>Constellation Popup</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Newsreader:opsz,wght@6..72,300;6..72,400&family=IBM+Plex+Mono:wght@400;500&display=swap">

<style>
${CHROME}
/* ── generated from extension/src/popup.css ──────────────────────────────
   Do not edit below this line. Run: node extension/test/preview.cjs        */

${scoped}
</style>
${BODY}
<script>
${SCRIPT}
</script>
`;

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, page, "utf8");

const rules = (scoped.match(/\{/g) || []).length;
console.log(`preview: ${rules} rules rescoped from popup.css`);
console.log(`wrote ${path.relative(process.cwd(), OUT)} (${(page.length / 1024).toFixed(1)} KB)`);
