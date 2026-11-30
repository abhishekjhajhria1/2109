// The landscape behind saekhi.com's opening and its footer (30 Nov 2026, the
// owner: "Make our website like this", with a picture of one object floating
// over a sunlit hill). Saekhi's object is a cairn: seven smooth stones that
// lie heavy in the grass when the page opens - the day's load - and rise and
// balance in the air as you scroll, because Saekhi carries it.
//
// Everything is drawn on a 2D canvas, so a cheap phone pays little: the sky
// is one gradient, the grass and daisies are painted once into an offscreen
// canvas (again only when the light changes or the window resizes), and each
// frame adds the sun, a row of blades on the crest that move in the wind, and
// the stones. The light follows the visitor's own clock: dawn, noon, a warm
// evening, a deep blue night with stars and a moon. No purple anywhere
// (rule-no-purple): evenings go blue to peach to gold, nights go deep blue.

// The light at each hour of the day. Colours are [r, g, b].
var KEYS = [
  { h: 0, top: [5, 12, 26], mid: [10, 26, 46], hor: [24, 46, 70], sun: [214, 226, 240], lit: [30, 50, 46], dark: [8, 16, 18], stone: [118, 132, 148], amb: [26, 40, 60], stars: 1, glow: 0.25 },
  { h: 4.6, top: [6, 14, 30], mid: [12, 30, 52], hor: [30, 54, 80], sun: [214, 226, 240], lit: [30, 50, 46], dark: [8, 16, 18], stone: [118, 132, 148], amb: [26, 40, 60], stars: 1, glow: 0.25 },
  { h: 6.1, top: [64, 104, 156], mid: [150, 168, 186], hor: [248, 196, 138], sun: [255, 196, 124], lit: [126, 128, 62], dark: [34, 44, 28], stone: [196, 178, 160], amb: [92, 96, 110], stars: 0.12, glow: 1 },
  { h: 8, top: [56, 116, 188], mid: [126, 176, 222], hor: [240, 222, 190], sun: [255, 234, 196], lit: [130, 162, 66], dark: [38, 62, 30], stone: [214, 204, 190], amb: [104, 126, 150], stars: 0, glow: 0.8 },
  { h: 12, top: [42, 102, 180], mid: [100, 158, 218], hor: [196, 224, 240], sun: [255, 251, 240], lit: [118, 162, 62], dark: [42, 76, 34], stone: [220, 214, 204], amb: [110, 140, 170], stars: 0, glow: 0.55 },
  { h: 16, top: [50, 108, 178], mid: [128, 172, 216], hor: [238, 216, 176], sun: [255, 230, 176], lit: [128, 156, 60], dark: [40, 64, 30], stone: [216, 204, 186], amb: [106, 128, 150], stars: 0, glow: 0.8 },
  { h: 18.3, top: [34, 86, 146], hi: [118, 152, 162], mid: [238, 178, 110], hor: [252, 182, 98], sun: [255, 168, 82], lit: [126, 100, 48], dark: [30, 34, 24], stone: [206, 170, 138], amb: [96, 86, 96], stars: 0.05, glow: 1 },
  { h: 19.4, top: [14, 30, 58], mid: [34, 62, 100], hor: [76, 100, 130], sun: [214, 226, 240], lit: [42, 60, 54], dark: [10, 18, 20], stone: [128, 140, 154], amb: [34, 50, 72], stars: 0.6, glow: 0.3 },
  { h: 24, top: [5, 12, 26], mid: [10, 26, 46], hor: [24, 46, 70], sun: [214, 226, 240], lit: [30, 50, 46], dark: [8, 16, 18], stone: [118, 132, 148], amb: [26, 40, 60], stars: 1, glow: 0.25 }
];
var SUNRISE = 6, SUNSET = 18.6;

function lerp(a, b, k) { return a + (b - a) * k; }
function mixc(a, b, k) { return [lerp(a[0], b[0], k), lerp(a[1], b[1], k), lerp(a[2], b[2], k)]; }
function rgb(c, a) { return "rgba(" + Math.round(c[0]) + "," + Math.round(c[1]) + "," + Math.round(c[2]) + "," + (a == null ? 1 : a) + ")"; }
function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
function rng(seed) { return function () { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }

// The light at hour h (0-24, fractional).
export function lightAt(h) {
  h = ((h % 24) + 24) % 24;
  for (var i = 0; i < KEYS.length - 1; i++) {
    var a = KEYS[i], b = KEYS[i + 1];
    if (h >= a.h && h <= b.h) {
      var k = smooth(0, 1, (h - a.h) / (b.h - a.h)), o = { h: h };
      ["top", "mid", "hor", "sun", "lit", "dark", "stone", "amb"].forEach(function (n) { o[n] = mixc(a[n], b[n], k); });
      o.hi = mixc(a.hi || mixc(a.top, a.mid, 0.5), b.hi || mixc(b.top, b.mid, 0.5), k);
      o.stars = lerp(a.stars, b.stars, k); o.glow = lerp(a.glow, b.glow, k);
      return o;
    }
  }
  return lightAt(0);
}

export function createLand(canvas, opts) {
  opts = opts || {};
  var ctx = canvas.getContext("2d");
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var W = 0, H = 0, dpr = 1, hour = 12, L = lightAt(12), lift = opts.lift == null ? 0 : opts.lift;
  var grass = document.createElement("canvas"), gctx = grass.getContext("2d"), grassKey = "";
  var stars = [], crest = [], stones = [], t = 0, running = false, visible = true, raf = 0;
  var R = rng(opts.seed || 7);

  // Seven stones, biggest at the bottom of the cairn. Where each lies in the
  // grass at first, and how it sits in the balanced stack.
  var SIZES = [1, 0.82, 0.68, 0.55, 0.44, 0.34];
  for (var i = 0; i < SIZES.length; i++) {
    var shape = [];
    for (var a = 0; a < 28; a++) shape.push(1 + (R() - 0.5) * 0.035);
    for (var sm = 0; sm < 2; sm++) shape = shape.map(function (v, a2) { return (shape[(a2 + 27) % 28] + v * 2 + shape[(a2 + 1) % 28]) / 4; });
    stones.push({
      s: SIZES[i], flat: 0.36 + R() * 0.07, tilt: (R() - 0.5) * 0.1, nudge: (R() - 0.5) * 0.07, shape: shape,
      gx: [0.3, 0.64, 0.46, 0.74, 0.22, 0.56][i], gd: [0.55, 0.3, 0.85, 0.65, 0.25, 0.1][i], grot: (R() - 0.5) * 0.5,
      ph: R() * 6.28, tone: 0.9 + R() * 0.16, bulge: 0.08 + R() * 0.12
    });
  }
  // a speckle to make the stones read as stone, not plastic
  var speck = document.createElement("canvas"); speck.width = speck.height = 96;
  (function () { var sc = speck.getContext("2d"), r2 = rng(5); for (var q = 0; q < 900; q++) { sc.fillStyle = r2() < 0.5 ? "rgba(0,0,0," + (0.05 + r2() * 0.1) + ")" : "rgba(255,255,255," + (0.04 + r2() * 0.08) + ")"; sc.fillRect(r2() * 96, r2() * 96, 0.6 + r2() * 1.4, 0.6 + r2() * 1.4); } })();
  var speckPat = null;

  function hillY(x) {
    var cx = W / 2, r = Math.max(W * 1.15, H * 1.6), cy = crestY() + r;
    var dx = x - cx; return cy - Math.sqrt(Math.max(0, r * r - dx * dx));
  }
  function crestY() { return H * (W < 700 ? (opts.crestSmall || 0.8) : (opts.crest || 0.76)); }
  function unit() { return Math.min(W * (W < 700 ? (opts.unitSmall || 0.42) : 0.2), H * (W < 700 ? (opts.unitHSmall || 0.26) : 0.26), 300); }
  function ryOf(i, sc) { return unit() * stones[i].s * stones[i].flat * 0.62 * (sc == null ? 1 : sc); }
  // value noise for clumps of light and shade in the grass
  function vnoise(x, y) {
    function h(i, j) { var n = Math.sin(i * 127.1 + j * 311.7) * 43758.5453; return n - Math.floor(n); }
    var i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j, ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy);
    return lerp(lerp(h(i, j), h(i + 1, j), ux), lerp(h(i, j + 1), h(i + 1, j + 1), ux), uy);
  }

  function sunPos() {
    var h = L.h, day = h >= SUNRISE - 0.6 && h <= SUNSET + 0.6, k, alt, x, y;
    if (day) { k = (h - SUNRISE) / (SUNSET - SUNRISE); alt = Math.sin(Math.PI * Math.min(1, Math.max(0, k))); }
    else { var hh = h < SUNRISE ? h + 24 : h; k = (hh - (SUNSET + 0.6)) / (24 + SUNRISE - 0.6 - (SUNSET + 0.6)); alt = Math.sin(Math.PI * Math.min(1, Math.max(0, k))) * 0.55; }
    var reach = Math.min(1, alt / 0.5);
    x = W * (W < 700 ? lerp(0.92, 0.8, reach) : lerp(0.95, 0.74, reach));
    y = crestY() + H * 0.05 - alt * H * (day ? 1.6 : 0.95);
    return { x: x, y: y, alt: alt, moon: !day };
  }

  function resize() {
    var r = canvas.getBoundingClientRect();
    W = Math.max(1, Math.round(r.width)); H = Math.max(1, Math.round(r.height));
    dpr = Math.min(window.devicePixelRatio || 1, W * H > 1600000 ? 1.5 : 2);
    canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    var rs = rng(11); stars = [];
    for (var i = 0; i < 180; i++) stars.push({ x: rs() * W, y: rs() * crestY() * 0.9, r: rs() < 0.08 ? 1.4 : 0.4 + rs() * 0.7, ph: rs() * 6.28 });
    var rc = rng(23); crest = [];
    var n = Math.round(W / 3.2);
    for (var j = 0; j < n; j++) crest.push({ x: rc() * W, h: 5 + rc() * 11, lean: (rc() - 0.5) * 0.6, ph: rc() * 6.28, w: 0.7 + rc() * 0.8, shade: rc() });
    grassKey = "";
    draw();
  }

  // The grass and the daisies, painted once for this size and this light.
  function paintGrass() {
    var key = W + "x" + H + ":" + Math.round(L.h * 6);
    if (key === grassKey) return;
    grassKey = key;
    grass.width = Math.round(W * dpr); grass.height = Math.round(H * dpr);
    var g = gctx; g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, W, H);
    var cy = crestY(), sp = sunPos();
    // the ground under the blades
    g.beginPath(); g.moveTo(0, H);
    for (var x = 0; x < W; x += 8) g.lineTo(x, hillY(x));
    g.lineTo(W, hillY(W));
    g.lineTo(W, H); g.closePath();
    var base = g.createLinearGradient(0, cy, 0, H);
    base.addColorStop(0, rgb(mixc(L.lit, L.sun, 0.12))); base.addColorStop(0.35, rgb(mixc(L.lit, L.dark, 0.35))); base.addColorStop(1, rgb(L.dark));
    g.fillStyle = base; g.fill();
    g.save(); g.clip();
    // blades, far to near, in clumps of light and shade; brighter on the sun's side
    var rb = rng(97), count = Math.min(16000, Math.round(W * (H - cy) / 20)), blades = [];
    for (var i = 0; i < count; i++) {
      var bx = rb() * W, depth = Math.pow(rb(), 1.1), by = hillY(bx) + depth * (H - hillY(bx) + 24);
      blades.push([bx, by, rb(), rb(), rb()]);
    }
    blades.sort(function (a, b) { return a[1] - b[1]; });
    g.lineCap = "round";
    var sunSide = sp.moon ? 0 : (sp.x / W - 0.5) * 2;
    for (var b = 0; b < blades.length; b++) {
      var p = blades[b], y0 = hillY(p[0]), d = Math.min(1, Math.max(0, (p[1] - y0) / (H - y0 + 1)));
      var s = 0.4 + d * 2.3, len = (4 + p[2] * 10) * s, lean = (p[3] - 0.5) * s * 3.2;
      var clump = vnoise(p[0] / 70, p[1] / 26) * 0.7 + vnoise(p[0] / 19, p[1] / 9) * 0.3;
      var side = 0.5 + 0.5 * sunSide * ((p[0] / W) - 0.5) * 2;
      var shade = Math.min(1, Math.max(0, clump * 0.75 + p[4] * 0.35 + side * 0.25 - d * 0.28));
      var c = mixc(L.dark, L.lit, shade);
      if (p[4] > 0.82) c = mixc(c, [210, 220, 150], 0.18 * (1 - L.stars));
      if (d < 0.22 && !sp.moon && sp.alt < 0.6) c = mixc(c, L.sun, (0.22 - d) * 1.6 * (1 - sp.alt));
      g.strokeStyle = rgb(c); g.lineWidth = 0.5 + s * 0.5;
      g.beginPath(); g.moveTo(p[0], p[1]); g.quadraticCurveTo(p[0] + lean * 0.25, p[1] - len * 0.6, p[0] + lean, p[1] - len); g.stroke();
    }
    // daisies, more and bigger toward you
    var rd = rng(311), nd = Math.round(W / 9);
    var petal = mixc([250, 248, 240], L.amb, L.stars * 0.7), core = mixc([240, 182, 48], L.amb, L.stars * 0.7);
    for (var k = 0; k < nd; k++) {
      var dx = rd() * W, y1 = hillY(dx), dd = Math.pow(rd(), 0.7), dy = y1 + 12 + dd * (H - y1);
      var sz = 1.1 + dd * 5.5, rot = rd() * 6.28, tilt = 0.45 + rd() * 0.35;
      g.save(); g.translate(dx, dy); g.scale(1, tilt); g.rotate(rot);
      g.fillStyle = rgb(petal, 0.92);
      for (var q = 0; q < 9; q++) { g.rotate(6.283 / 9); g.beginPath(); g.ellipse(sz * 0.95, 0, sz * 0.75, sz * 0.26, 0, 0, 6.283); g.fill(); }
      g.fillStyle = rgb(core); g.beginPath(); g.arc(0, 0, sz * 0.42, 0, 6.283); g.fill();
      g.restore();
    }
    g.restore();
    // a cool shade along the bottom, so the hill turns toward you
    var low = g.createLinearGradient(0, H * 0.82, 0, H);
    low.addColorStop(0, "rgba(0,0,0,0)"); low.addColorStop(1, rgb(L.dark, 0.35));
    g.fillStyle = low; g.fillRect(0, cy, W, H - cy);
  }

  // Where stone i is: lying in the grass at k = 0, in the floating cairn at k = 1.
  function stonePlace(i, k, bob) {
    var u = unit(), st = stones[i], cy = crestY();
    // in the cairn
    var baseY = H * (W < 700 ? (opts.baseSmall || 0.62) : (opts.base || 0.6)), y = baseY, x = W / 2;
    for (var j = 0; j < i; j++) y -= ryOf(j) * 0.78 + ryOf(j + 1) * 0.86;
    x += st.nudge * u;
    var cyx = x, cyy = y + bob + Math.sin(t * 0.9 + st.ph) * (still ? 0 : 1.2);
    // in the grass: on the hill, smaller when farther away
    var gx = W * st.gx, gy0 = hillY(gx), depth = st.gd, gy = gy0 + 6 + depth * (H - gy0) * 0.42;
    var far = 0.42 + depth * 0.5, gs = st.s * far;
    var e = k * k * (3 - 2 * k);
    var arc = Math.sin(Math.PI * e) * u * 0.25;
    return {
      x: lerp(gx, cyx, e), y: lerp(gy - u * gs * st.flat * 0.55, cyy, e) - arc,
      rx: u * lerp(gs, st.s, e) * 0.62, ry: u * lerp(gs, st.s, e) * st.flat * 0.62,
      rot: lerp(st.grot, st.tilt, e), sink: 1 - e, scale: lerp(far, 1, e)
    };
  }

  function stonePath(p, st) {
    ctx.beginPath();
    for (var a = 0; a <= 28; a++) {
      var ang = a / 28 * 6.2832, r = st.shape[a % 28];
      var y = Math.sin(ang) * p.ry * r, top = y < 0 ? 1 + st.bulge * 0.6 : 1 - st.bulge * 0.3;
      var x = Math.cos(ang) * p.rx * r;
      if (a === 0) ctx.moveTo(x, y * top); else ctx.lineTo(x, y * top);
    }
    ctx.closePath();
  }
  function drawStone(p, st, sp) {
    var lx = Math.max(-1, Math.min(1, (sp.x - p.x) / (W * 0.45))), lift2 = sp.moon ? 0.5 : Math.max(0.2, sp.alt);
    var base = L.stone.map(function (v) { return v * st.tone; });
    var litc = mixc(base, L.sun, sp.moon ? 0.12 : 0.28).map(function (v) { return Math.min(255, v * 1.06); });
    var darkc = mixc(base, L.amb, 0.6).map(function (v) { return v * 0.5; });
    ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.rot);
    stonePath(p, st);
    var hx = lx * p.rx * 0.45, hy = -p.ry * (0.35 + lift2 * 0.35);
    var g = ctx.createRadialGradient(hx, hy, 0, hx * 0.3, hy * 0.1, Math.max(p.rx, p.ry) * 1.35);
    g.addColorStop(0, rgb(litc)); g.addColorStop(0.5, rgb(mixc(base, litc, 0.25))); g.addColorStop(0.85, rgb(mixc(base, darkc, 0.55))); g.addColorStop(1, rgb(darkc));
    ctx.fillStyle = g; ctx.fill();
    ctx.save(); ctx.clip();
    // the underside, lit only by the sky and the grass
    var u = ctx.createLinearGradient(0, -p.ry * 0.2, 0, p.ry * 1.05);
    u.addColorStop(0, "rgba(0,0,0,0)"); u.addColorStop(1, rgb(mixc(darkc, L.lit, 0.15), 0.75));
    ctx.fillStyle = u; ctx.fillRect(-p.rx * 1.2, -p.ry * 1.4, p.rx * 2.4, p.ry * 2.8);
    if (!speckPat) speckPat = ctx.createPattern(speck, "repeat");
    ctx.globalAlpha = 0.9; ctx.fillStyle = speckPat; ctx.fillRect(-p.rx * 1.2, -p.ry * 1.4, p.rx * 2.4, p.ry * 2.8); ctx.globalAlpha = 1;
    // a soft line of light on the sun's side
    var rim = ctx.createLinearGradient(lx > 0 ? p.rx : -p.rx, 0, 0, 0);
    rim.addColorStop(0, rgb(L.sun, sp.moon ? 0.18 : 0.32 * (1 - sp.alt * 0.5))); rim.addColorStop(0.25, rgb(L.sun, 0));
    ctx.fillStyle = rim; ctx.fillRect(-p.rx * 1.2, -p.ry * 1.4, p.rx * 2.4, p.ry * 2.8);
    // lying in the grass: the grass covers its lower edge
    if (p.sink > 0.02) {
      var cover = ctx.createLinearGradient(0, 0, 0, p.ry);
      cover.addColorStop(0, "rgba(0,0,0,0)"); cover.addColorStop(1, rgb(mixc(L.lit, L.dark, 0.45), p.sink * 0.95));
      ctx.fillStyle = cover; ctx.fillRect(-p.rx * 1.2, -p.ry * 1.4, p.rx * 2.4, p.ry * 2.8);
    }
    ctx.restore();
    ctx.restore();
  }

  function draw() {
    if (!W) return;
    var cy = crestY(), sp = sunPos();
    paintGrass();
    // sky
    var sky = ctx.createLinearGradient(0, 0, 0, H);
    sky.addColorStop(0, rgb(L.top)); sky.addColorStop(cy / H * 0.32, rgb(L.hi)); sky.addColorStop(cy / H * 0.66, rgb(L.mid)); sky.addColorStop(cy / H, rgb(L.hor)); sky.addColorStop(1, rgb(L.hor));
    ctx.fillStyle = sky; ctx.fillRect(0, 0, W, H);
    // stars
    if (L.stars > 0.02) {
      for (var i = 0; i < stars.length; i++) {
        var s = stars[i], tw = still ? 1 : 0.65 + 0.35 * Math.sin(t * 1.3 + s.ph);
        ctx.fillStyle = "rgba(235,242,250," + (L.stars * tw * (0.35 + s.r * 0.4) * (1 - s.y / cy * 0.6)) + ")";
        ctx.beginPath(); ctx.arc(s.x, s.y, s.r, 0, 6.283); ctx.fill();
      }
    }
    // the sun or the moon, and the air around it
    var glowR = Math.max(W, H) * (sp.moon ? 0.35 : 0.75), low = 1 - sp.alt;
    var glow = ctx.createRadialGradient(sp.x, sp.y, 0, sp.x, sp.y, glowR);
    glow.addColorStop(0, rgb(L.sun, (sp.moon ? 0.22 : 0.5) * L.glow)); glow.addColorStop(0.25, rgb(L.sun, (sp.moon ? 0.06 : 0.18 + low * 0.12) * L.glow)); glow.addColorStop(1, rgb(L.sun, 0));
    ctx.fillStyle = glow; ctx.fillRect(0, 0, W, H);
    var disc = sp.moon ? Math.min(W, H) * 0.022 : Math.min(W, H) * 0.028;
    if (sp.moon) {
      ctx.fillStyle = "rgba(236,240,246,.95)"; ctx.beginPath(); ctx.arc(sp.x, sp.y, disc, 0, 6.283); ctx.fill();
      ctx.fillStyle = rgb(L.top, 0.92); ctx.beginPath(); ctx.arc(sp.x + disc * 0.42, sp.y - disc * 0.2, disc * 0.88, 0, 6.283); ctx.fill();
    } else {
      var core = ctx.createRadialGradient(sp.x, sp.y, 0, sp.x, sp.y, disc * 2.2);
      core.addColorStop(0, "rgba(255,255,250,1)"); core.addColorStop(0.42, "rgba(255,252,238,.95)"); core.addColorStop(1, rgb(L.sun, 0));
      ctx.fillStyle = core; ctx.beginPath(); ctx.arc(sp.x, sp.y, disc * 2.2, 0, 6.283); ctx.fill();
    }
    // haze where the sky meets the hill
    var haze = ctx.createLinearGradient(0, cy - H * 0.2, 0, H);
    haze.addColorStop(0, rgb(L.hor, 0)); haze.addColorStop((H * 0.2) / (H * 0.2 + H - cy), rgb(mixc(L.hor, [255, 255, 255], L.stars > 0.5 ? 0 : 0.22), 0.5)); haze.addColorStop(1, rgb(mixc(L.hor, [255, 255, 255], L.stars > 0.5 ? 0 : 0.22), 0.5));
    ctx.fillStyle = haze; ctx.fillRect(0, cy - H * 0.2, W, H);

    // where each stone is now
    var k = lift, bob = still ? 0 : Math.sin(t * 0.55) * 6 * smooth(0.6, 1, k);
    var places = stones.map(function (st, i) {
      var ki = smooth(0.06 * i, 0.6 + 0.06 * i, k);
      return stonePlace(i, ki, bob);
    });
    // the cairn's shadow on the hill, softer the higher it floats
    var cairnK = smooth(0.4, 1, k), sx = W / 2 - (sp.x - W / 2) * 0.22, sy = hillY(sx) + 10;
    if (cairnK > 0.01) {
      var srx = unit() * (0.9 - cairnK * 0.25), sh = ctx.createRadialGradient(sx, sy, 0, sx, sy, srx);
      var sa = (sp.moon ? 0.22 : 0.42) * cairnK;
      sh.addColorStop(0, rgb(L.dark, sa)); sh.addColorStop(1, rgb(L.dark, 0));
      ctx.save(); ctx.translate(sx, sy); ctx.scale(1, 0.18); ctx.translate(-sx, -sy);
      ctx.fillStyle = sh; ctx.beginPath(); ctx.arc(sx, sy, srx, 0, 6.283); ctx.fill(); ctx.restore();
    }
    // stones still in the grass go behind the near grass; the rest after it
    var order = places.map(function (p, i) { return i; });
    ctx.drawImage(grass, 0, 0, W, H);
    // blades along the crest, moving in the wind
    ctx.lineCap = "round";
    for (var c = 0; c < crest.length; c++) {
      var b = crest[c], y0 = hillY(b.x) + 1.5, sway = still ? 0 : Math.sin(t * 1.4 + b.ph + b.x * 0.004) * 1.8;
      var col = mixc(L.dark, L.lit, 0.35 + b.shade * 0.5);
      if (!sp.moon && sp.alt < 0.5) col = mixc(col, L.sun, 0.35 * (1 - sp.alt));
      ctx.strokeStyle = rgb(col); ctx.lineWidth = b.w;
      ctx.beginPath(); ctx.moveTo(b.x, y0); ctx.quadraticCurveTo(b.x + b.lean * 2, y0 - b.h * 0.6, b.x + b.lean * 5 + sway, y0 - b.h); ctx.stroke();
    }
    // contact shadows of stones lying in the grass
    places.forEach(function (p) {
      if (p.sink < 0.05) return;
      var g2 = ctx.createRadialGradient(p.x, p.y + p.ry * 0.7, 0, p.x, p.y + p.ry * 0.7, p.rx * 1.3);
      g2.addColorStop(0, rgb(L.dark, 0.5 * p.sink)); g2.addColorStop(1, rgb(L.dark, 0));
      ctx.fillStyle = g2; ctx.save(); ctx.translate(p.x, p.y + p.ry * 0.7); ctx.scale(1, 0.35); ctx.beginPath(); ctx.arc(0, 0, p.rx * 1.3, 0, 6.283); ctx.fill(); ctx.restore();
    });
    // draw the lying ones far to near, then the cairn bottom to top
    order.sort(function (a, b) { var pa = places[a], pb = places[b]; return pa.sink > 0.5 && pb.sink > 0.5 ? pa.y - pb.y : a - b; });
    for (var n = 0; n < order.length; n++) {
      var idx = order[n], p = places[idx];
      // where a stone rests on the one below, a soft dark seam
      if (idx > 0 && p.sink < 0.3) {
        var below = places[idx - 1];
        var sy2 = p.y + p.ry * 0.62, sg = ctx.createRadialGradient(p.x, sy2, 0, p.x, sy2, p.rx * 0.8);
        sg.addColorStop(0, rgb(L.amb.map(function (v) { return v * 0.25; }), 0.5 * (1 - p.sink))); sg.addColorStop(1, rgb(L.amb, 0));
        ctx.save(); ctx.translate(p.x, sy2); ctx.scale(1, 0.3); ctx.translate(-p.x, -sy2);
        ctx.fillStyle = sg; ctx.beginPath(); ctx.arc(p.x, sy2, p.rx * 0.8, 0, 6.283); ctx.fill(); ctx.restore();
      }
      drawStone(p, stones[idx], sp);
    }
    // a little warm bloom over everything when the sun is low
    if (!sp.moon && low > 0.4) {
      var bl = ctx.createRadialGradient(sp.x, sp.y, 0, sp.x, sp.y, W * 0.5);
      bl.addColorStop(0, rgb(L.sun, 0.18 * (low - 0.4) * L.glow)); bl.addColorStop(1, rgb(L.sun, 0));
      ctx.globalCompositeOperation = "screen"; ctx.fillStyle = bl; ctx.fillRect(0, 0, W, H); ctx.globalCompositeOperation = "source-over";
    }
  }

  function loop() {
    raf = 0;
    if (!running || !visible) return;
    t += 0.016; draw();
    if (!still) raf = requestAnimationFrame(loop);
  }
  function kick() { if (!raf && running && visible) raf = requestAnimationFrame(loop); }

  var ro = new ResizeObserver(function () { resize(); });
  ro.observe(canvas);
  var io = new IntersectionObserver(function (e) { running = e[0].isIntersecting; kick(); });
  io.observe(canvas);
  document.addEventListener("visibilitychange", function () { visible = !document.hidden; kick(); });
  resize();

  return {
    setLift: function (p) { lift = Math.min(1, Math.max(0, p)); if (still) draw(); },
    setHour: function (h) { hour = h; L = lightAt(h); draw(); },
    hour: function () { return hour; }
  };
}
