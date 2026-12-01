// Saekhi's pixel world (1 Dec 2026, the owner: "for other pages do something
// creative maybe pixel art or minecraft like ... moving and carrying and doing
// things and saekhi helps them doing things super efficiently ... home page
// leading to other pages like a story and animation may continue").
//
// The home page's cloud is made of blocks; the other pages tell the same story
// in pixels. People carry the day's blocks. Saekhi's eaglet (the mascot the
// owner chose on 28 Nov: a young golden eaglet that sees the whole day from
// above) swoops down and does the carrying: it files each block where it
// belongs, catches what falls, guards what is yours, delivers what you send.
// One chapter a page, each a small loop that never repeats exactly.
//
// Drawn on a tiny canvas (64 pixels high) scaled up with crisp edges; about
// 15 frames a second, only while on screen; still under Reduce Motion. The
// sky behind is the page's own: the canvas is transparent.

var PAL = {
  // people
  h: "#3b2a20", s: "#e8b58c", e: "#1a1a1a", p: "#2d3a4a", f: "#1d2430",
  // the eaglet
  g: "#f2c14e", b: "#c98a2e", w: "#9c6418", W: "#e0a43a", k: "#ffcf3f", K: "#5a3d1c", t: "#f5c542",
  // the meadow
  grass0: "#9ccc65", grass1: "#7cb342", grass2: "#689f38", grass3: "#558b2f",
  // things
  wood: "#a0703f", woodD: "#7a5230", glow: "#ffd27f", ink: "#0e2440", white: "#fffaf2", screen: "#16314f"
};
// the nine groups of what Saekhi does, one colour each (no purple)
var GROUP = ["#ffd27f", "#9fd3ff", "#a8e6a1", "#ffb38a", "#8fe3d1", "#f6e27f", "#c4e86b", "#ff9fae", "#cfe0ff"];

function sprite(rows, map) {
  var px = [];
  rows.forEach(function (r, y) { for (var x = 0; x < r.length; x++) { var c = r[x]; if (c !== ".") px.push([x, y, (map && map[c]) || PAL[c] || c]); } });
  return { w: rows[0].length, h: rows.length, px: px };
}
function draw(ctx, spr, x, y, flip, tint) {
  x = Math.round(x); y = Math.round(y);
  for (var i = 0; i < spr.px.length; i++) {
    var p = spr.px[i]; ctx.fillStyle = tint && p[2] === PAL.c ? tint : p[2];
    ctx.fillRect(flip ? x + spr.w - 1 - p[0] : x + p[0], y + p[1], 1, 1);
  }
}

// people: walking (two frames), carrying with arms up, sitting at a desk typing
var LEGS_A = ["..p.p..", "..p.p..", ".ff.ff."], LEGS_B = ["..pp...", "..p.p..", ".ff..f."];
var BODY = ["..hhh..", ".hhhss.", ".hhsse.", "..sss..", ".ccccc.", ".ccccc.", ".scccs.", "..ccc..", "..ppp.."];
var CARRY = ["s.....s", "s.hhh.s", ".hhhss.", ".hhsse.", "..sss..", ".ccccc.", ".ccccc.", "..ccc..", "..ppp.."];
function person(shirt) {
  var m = { c: shirt };
  return {
    walk: [sprite(BODY.concat(LEGS_A), m), sprite(BODY.concat(LEGS_B), m)],
    carry: [sprite(CARRY.concat(LEGS_A), m), sprite(CARRY.concat(LEGS_B), m)],
    sit: [sprite(["..hhh..", ".hhhss.", ".hhsse.", "..sss..", ".ccccss", ".cccc..", ".ppppp.", ".p...p.", ".f...f."], m),
      sprite(["..hhh..", ".hhhss.", ".hhsse.", "..sss..", ".cccss.", ".ccccc.", ".ppppp.", ".p...p.", ".f...f."], m)],
    cheer: sprite(["s.hhh.s", "s.hhss.s", ".shhses", "..sss..", ".ccccc.", ".ccccc.", "..ccc..", "..ccc..", "..ppp.."].map(function (r) { return r.slice(0, 7); }).concat(LEGS_A), m)
  };
}
// the eaglet: wings up, wings down
var EAGLE = [
  sprite(["..ww........", "...www......", "....wWw.....", ".....bbbbgg.", "...bbbbbgggk", "..bbbbbbgegK", "....bbbbbgg.", ".....t..t..."]),
  sprite(["............", "............", ".....bbbbgg.", "...bbbbbgggk", "..bwwWbbgegK", "...wwww.bgg.", "....ww...t..", ".....t......"])
];
var blockCache = {};
function block(color) {
  if (blockCache[color]) return blockCache[color];
  var d = shade(color, -0.22), l = shade(color, 0.35);
  return (blockCache[color] = sprite(["LLLLd", "CCCCd", "CCCCd", "CCCCd", "dddd."], { L: l, C: color, d: d }));
}
function shade(hex, k) {
  var n = parseInt(hex.slice(1), 16), r = n >> 16, g = (n >> 8) & 255, b = n & 255;
  function f(v) { return Math.max(0, Math.min(255, Math.round(k > 0 ? v + (255 - v) * k : v * (1 + k)))); }
  return "#" + ((1 << 24) | (f(r) << 16) | (f(g) << 8) | f(b)).toString(16).slice(1);
}
function rnd(seed) { return function () { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }
function toward(o, tx, ty, speed, dt) {
  var dx = tx - o.x, dy = ty - o.y, d = Math.sqrt(dx * dx + dy * dy), step = speed * dt;
  if (d <= step || d < 0.01) { o.x = tx; o.y = ty; return true; }
  o.x += dx / d * step; o.y += dy / d * step; if (Math.abs(dx) > 0.2) o.face = dx < 0; return false;
}

// the window's own sky, in bands with a dithered seam, by day or by night
var NIGHT = false;
function skyFill(ctx, W, H, t) {
  var bands = NIGHT ? ["#0b1a33", "#0f2242", "#142c52", "#1b3863"] : ["#78b2ee", "#8cc0f2", "#a3cff5", "#bfdff8"], gy = H - 7, bh = Math.ceil(gy / bands.length);
  for (var i = 0; i < bands.length; i++) {
    ctx.fillStyle = bands[i]; ctx.fillRect(0, i * bh, W, bh);
    if (i < bands.length - 1) { ctx.fillStyle = bands[i + 1]; for (var x = (i % 2); x < W; x += 2) ctx.fillRect(x, (i + 1) * bh - 1, 1, 1); }
  }
  if (NIGHT) { ctx.fillStyle = "#e7eef4"; for (var k = 0; k < W; k += 17) { var y = (k * 13) % (gy - 8); if (((k + Math.floor(t * 2)) % 34) !== 0) ctx.fillRect(k, y, 1, 1); } }
}
// the meadow along the bottom, a couple of block clouds above
function ground(ctx, W, H, t) {
  var gy = H - 7;
  if (NIGHT) { PAL.grass0 = "#5d8a3a"; PAL.grass1 = "#4a7a2c"; PAL.grass2 = "#3f6b25"; PAL.grass3 = "#335a1e"; }
  else { PAL.grass0 = "#9ccc65"; PAL.grass1 = "#7cb342"; PAL.grass2 = "#689f38"; PAL.grass3 = "#558b2f"; }
  ctx.fillStyle = PAL.grass1; ctx.fillRect(0, gy, W, 2);
  ctx.fillStyle = PAL.grass2; ctx.fillRect(0, gy + 2, W, 2);
  ctx.fillStyle = PAL.grass3; ctx.fillRect(0, gy + 4, W, 3);
  ctx.fillStyle = PAL.grass0;
  for (var x = 0; x < W; x += 3) if ((x * 7) % 5 < 3) ctx.fillRect(x, gy - 1, 1, 1);
  for (var x2 = 5; x2 < W; x2 += 13) { ctx.fillStyle = x2 % 2 ? "#ffffff" : "#ffd54f"; ctx.fillRect(x2, gy - 1, 1, 1); }
  return gy;
}
function skyClouds(ctx, W, t) {
  if (NIGHT) return;
  ctx.fillStyle = "rgba(255,255,255,.9)";
  [[0.18, 6, 1], [0.7, 12, 0.7]].forEach(function (c) {
    var x = ((c[0] * W + t * 2 * c[2]) % (W + 30)) - 15, y = c[1];
    ctx.fillRect(Math.round(x), y + 2, 12, 3); ctx.fillRect(Math.round(x) + 2, y, 6, 2); ctx.fillRect(Math.round(x) + 7, y + 1, 3, 1);
  });
}
function sparkle(ctx, s) {
  var a = 1 - s.age / 0.8; if (a <= 0) return;
  ctx.fillStyle = "rgba(255,210,127," + a.toFixed(2) + ")";
  var r = 1 + Math.round(s.age * 4);
  ctx.fillRect(s.x, s.y - r, 1, 1); ctx.fillRect(s.x, s.y + r, 1, 1); ctx.fillRect(s.x - r, s.y, 1, 1); ctx.fillRect(s.x + r, s.y, 1, 1); ctx.fillRect(s.x, s.y, 1, 1);
}
function eagleDraw(ctx, eg, t) { draw(ctx, EAGLE[Math.floor(t * 6) % 2], eg.x - 6, eg.y - 4, eg.face); if (eg.carry) draw(ctx, block(eg.carry), eg.x - 2, eg.y + 4); }
function eagleHover(eg, x, y, t, dt) { return toward(eg, x + Math.sin(t * 1.3) * 6, y + Math.sin(t * 2.1) * 2, 34, dt); }

// ---------- the chapters ----------
var SCENES = {
  // The guide: a stack too tall to carry, filed block by block into the nine bins.
  guide: function (S) {
    var R = rnd(7), P = person("#3a6fd8"), me, eg, bins, falling, sparks;
    function newStack() { var st = []; for (var i = 0; i < 6; i++) { var g = Math.floor(R() * bins.length); st.push(g); } return st; }
    function layout() {
      var n = Math.max(3, Math.min(9, Math.floor((S.W * 0.55) / 14)));
      bins = []; for (var i = 0; i < n; i++) bins.push({ x: S.W - 6 - (n - i) * 14, fill: 0, g: i % 9 });
      me = { x: -10, y: 0, state: "in", stack: newStack(), face: false }; eg = { x: S.W * 0.5, y: 10, carry: null, face: false }; falling = []; sparks = [];
    }
    layout();
    return {
      layout: layout,
      update: function (dt, t) {
        var gy = S.H - 7, stopX = Math.max(8, S.W * 0.16);
        if (me.state === "in" && toward(me, stopX, 0, 14, dt)) me.state = "wait";
        if (me.state === "wait" && !me.stack.length && !eg.carry) { me.state = "out"; me.t = t; }
        if (me.state === "out" && toward(me, S.W + 12, 0, 22, dt)) { me.x = -10; me.y = 0; me.state = "in"; me.stack = newStack(); }
        if (!eg.carry) {
          if (me.state === "wait" && me.stack.length) { var top = gy - 13 - me.stack.length * 4 - 6; if (toward(eg, me.x + 3, top, 46, dt)) { eg.carryG = me.stack.pop(); eg.carry = GROUP[bins[eg.carryG].g]; } }
          else eagleHover(eg, S.W * 0.5, 9, t, dt);
        } else {
          var b = bins[eg.carryG]; if (toward(eg, b.x + 6, gy - 22, 46, dt)) { falling.push({ x: b.x + 4, y: eg.y + 4, vy: 0, bin: eg.carryG, c: eg.carry }); eg.carry = null; }
        }
        falling = falling.filter(function (f) { f.vy += 60 * dt; f.y += f.vy * dt; var b = bins[f.bin], top = gy - 3 - b.fill * 3 - 4; if (f.y >= top) { b.fill++; if (b.fill > 2) { b.fill = 0; sparks.push({ x: b.x + 6, y: gy - 12, age: 0 }); } return false; } return true; });
        sparks.forEach(function (s) { s.age += dt; }); sparks = sparks.filter(function (s) { return s.age < 0.8; });
      },
      draw: function (ctx, t) {
        var gy = ground(ctx, S.W, S.H, t);
        bins.forEach(function (b) {
          ctx.fillStyle = PAL.woodD; ctx.fillRect(b.x, gy - 10, 12, 10);
          ctx.fillStyle = PAL.wood; ctx.fillRect(b.x + 1, gy - 9, 10, 9);
          ctx.fillStyle = GROUP[b.g]; ctx.fillRect(b.x, gy - 11, 12, 2);
          for (var k = 0; k < b.fill; k++) { ctx.fillStyle = GROUP[b.g]; ctx.fillRect(b.x + 2, gy - 4 - k * 3, 8, 2); }
        });
        var walking = me.state !== "wait", fr = walking ? Math.floor(t * 8) % 2 : 0;
        var bob = me.state === "out" ? Math.abs(Math.sin(t * 9)) * 2 : 0;
        var spr = me.stack.length ? P.carry[fr] : P.walk[fr], py = gy - spr.h - bob;
        draw(ctx, spr, me.x, py, false);
        var sway = me.stack.length > 3 ? Math.round(Math.sin(t * 3) * (me.stack.length - 3) * 0.6) : 0;
        me.stack.forEach(function (g, i) { draw(ctx, block(GROUP[bins[g].g]), me.x + 1 + Math.round(sway * i / me.stack.length), py - 5 - i * 4); });
        falling.forEach(function (f) { draw(ctx, block(f.c), f.x, f.y); });
        eagleDraw(ctx, eg, t); sparks.forEach(function (s) { sparkle(ctx, s); });
      }
    };
  },
  // Work: you build your tower; the pings that rain down are caught and sorted into the week.
  work: function (S) {
    var R = rnd(11), P = person("#1f8a7a"), eg, cols, pings, sparks, tower, nextPing, nextBrick;
    function layout() {
      cols = []; for (var i = 0; i < 5; i++) cols.push({ x: S.W - 6 - (5 - i) * 9, fill: 0 });
      eg = { x: S.W * 0.55, y: 10, carry: null, face: false }; pings = []; sparks = []; tower = 1; nextPing = 0.6; nextBrick = 1.5;
    }
    layout();
    return {
      layout: layout,
      update: function (dt, t) {
        var gy = S.H - 7, deskX = Math.max(10, S.W * 0.1);
        nextPing -= dt; nextBrick -= dt;
        if (nextPing <= 0) { nextPing = 1.1 + R() * 0.9; pings.push({ x: deskX + 14 + R() * (S.W * 0.42), y: -5, vy: 7 + R() * 5, c: GROUP[Math.floor(R() * 9)] }); }
        if (nextBrick <= 0) { nextBrick = 1.4; tower++; if (tower > 7) { tower = 1; sparks.push({ x: deskX + 19, y: gy - 30, age: 0 }); } }
        pings.forEach(function (p) { if (!p.held) { p.y = Math.min(gy - 5, p.y + p.vy * dt); } });
        if (!eg.carry) {
          var target = null; pings.forEach(function (p) { if (!p.held && (!target || p.y > target.y)) target = p; });
          if (target) { if (toward(eg, target.x + 2, target.y - 4, 58, dt)) { target.held = true; eg.carry = target.c; eg.ping = target; } }
          else eagleHover(eg, S.W * 0.55, 9, t, dt);
        } else {
          var best = cols[0]; cols.forEach(function (c) { if (c.fill < best.fill) best = c; });
          if (toward(eg, best.x + 2, gy - 8 - best.fill * 4 - 6, 58, dt)) {
            best.fill++; eg.carry = null; pings.splice(pings.indexOf(eg.ping), 1);
            if (cols.every(function (c) { return c.fill >= 4; })) { cols.forEach(function (c) { c.fill = 0; sparks.push({ x: c.x + 2, y: gy - 12, age: 0 }); }); }
          }
        }
        sparks.forEach(function (s) { s.age += dt; }); sparks = sparks.filter(function (s) { return s.age < 0.8; });
      },
      draw: function (ctx, t) {
        var gy = ground(ctx, S.W, S.H, t), deskX = Math.round(Math.max(10, S.W * 0.1));
        // the desk and you at it, typing; your tower of real work on it
        ctx.fillStyle = PAL.woodD; ctx.fillRect(deskX + 8, gy - 8, 2, 8); ctx.fillRect(deskX + 26, gy - 8, 2, 8);
        ctx.fillStyle = PAL.wood; ctx.fillRect(deskX + 6, gy - 9, 24, 2);
        draw(ctx, P.sit[Math.floor(t * 5) % 2], deskX, gy - 9 - 0, false);
        for (var i = 0; i < tower; i++) draw(ctx, block("#5b8def"), deskX + 17, gy - 14 - i * 4);
        // the week, Mon to Fri
        cols.forEach(function (c, k) {
          ctx.fillStyle = "rgba(255,255,255,.35)"; ctx.fillRect(c.x, gy - 1, 7, 1);
          for (var j = 0; j < c.fill; j++) draw(ctx, block(GROUP[(k * 2 + j) % 9]), c.x + 1, gy - 5 - j * 4);
        });
        pings.forEach(function (p) { if (!p.held) { draw(ctx, block(p.c), p.x, p.y); ctx.fillStyle = PAL.ink; ctx.fillRect(p.x + 2, p.y + 1, 1, 2); } });
        eagleDraw(ctx, eg, t); sparks.forEach(function (s) { sparkle(ctx, s); });
      }
    };
  },
  // Privacy: what you keep goes into your phone and stays; something leaves only when you flip the switch.
  privacy: function (S) {
    var P = person("#3a6fd8"), F = person("#e07a3a"), me, eg, kept, sw, cycle, friend, sparks;
    function layout() { me = { x: -10, y: 0, state: "in", face: false }; eg = { x: 0, y: 0, carry: null, face: false, perch: true }; kept = 3; sw = 0; cycle = 0; friend = { jump: 0 }; sparks = []; }
    layout();
    return {
      layout: layout,
      update: function (dt, t) {
        var gy = S.H - 7, phX = Math.round(S.W * 0.34), doorX = phX + 6, perchX = phX + 9, perchY = gy - 34;
        if (me.state === "in" && toward(me, doorX - 3, 0, 14, dt)) { me.state = "inside"; me.t = t; }
        if (me.state === "inside" && t - me.t > 0.7) { kept = Math.min(8, kept + 1); me.state = "back"; cycle++; }
        if (me.state === "back" && toward(me, -10, 0, 16, dt)) { me.state = cycle % 3 === 0 ? "switch" : "in"; me.t = t; }
        if (me.state === "switch") { sw = 1; if (!eg.carry && eg.perch) { eg.perch = false; kept = Math.max(1, kept - 1); eg.carry = "#a8e6a1"; } }
        if (eg.carry) { if (toward(eg, S.W - 16, gy - 18, 44, dt)) { eg.carry = null; friend.jump = 0.8; sparks.push({ x: S.W - 14, y: gy - 22, age: 0 }); } }
        else if (!eg.perch) { if (toward(eg, perchX, perchY, 44, dt)) { eg.perch = true; eg.face = false; sw = 0; if (me.state === "switch") me.state = "in"; } }
        else { eg.x = perchX; eg.y = perchY + Math.round(Math.sin(t * 2) * 0.6); eg.face = Math.sin(t * 0.7) > 0.6; }
        friend.jump = Math.max(0, friend.jump - dt);
        sparks.forEach(function (s) { s.age += dt; }); sparks = sparks.filter(function (s) { return s.age < 0.8; });
      },
      draw: function (ctx, t) {
        var gy = ground(ctx, S.W, S.H, t), phX = Math.round(S.W * 0.34);
        // the phone: a little house for what you keep
        ctx.fillStyle = PAL.ink; ctx.fillRect(phX, gy - 30, 18, 30);
        ctx.fillStyle = PAL.screen; ctx.fillRect(phX + 2, gy - 28, 14, 22);
        for (var i = 0; i < kept; i++) draw(ctx, block(GROUP[i % 9]), phX + 3 + (i % 2) * 6, gy - 11 - Math.floor(i / 2) * 4 - 1);
        ctx.fillStyle = "#24476e"; ctx.fillRect(phX + 6, gy - 5, 6, 5);
        // the lock on its side, glowing while it holds
        var lk = 0.6 + 0.4 * Math.sin(t * 3);
        ctx.fillStyle = "rgba(255,210,127," + lk.toFixed(2) + ")"; ctx.fillRect(phX + 20, gy - 18, 5, 4); ctx.fillRect(phX + 21, gy - 21, 1, 3); ctx.fillRect(phX + 23, gy - 21, 1, 3); ctx.fillRect(phX + 21, gy - 22, 3, 1);
        // the switch: off until you say
        ctx.fillStyle = "rgba(255,255,255,.4)"; ctx.fillRect(phX + 20, gy - 9, 8, 4);
        ctx.fillStyle = sw ? PAL.glow : "#ffffff"; ctx.fillRect(sw ? phX + 24 : phX + 20, gy - 9, 4, 4);
        // a friend, far off, who gets something only when you share it
        draw(ctx, friend.jump > 0 ? F.cheer : F.walk[0], S.W - 18, gy - 12 - Math.round(Math.sin(friend.jump * 8) * friend.jump * 3), true);
        if (me.state !== "inside") { var walking = me.state === "in" || me.state === "back"; draw(ctx, me.state === "in" ? P.carry[walking ? Math.floor(t * 8) % 2 : 0] : P.walk[walking ? Math.floor(t * 8) % 2 : 0], me.x, gy - 12, me.state === "back"); if (me.state === "in") draw(ctx, block(GROUP[(kept + 2) % 9]), me.x + 1, gy - 17); }
        eagleDraw(ctx, eg, t); sparks.forEach(function (s) { sparkle(ctx, s); });
      }
    };
  },
  // Contact: you write, the eaglet carries it, and something comes back.
  contact: function (S) {
    var P = person("#3a6fd8"), eg, st, heart;
    function layout() { eg = { x: S.W * 0.5, y: 9, carry: null, face: false }; st = { phase: "write", t: 0 }; heart = null; }
    layout();
    return {
      layout: layout,
      update: function (dt, t) {
        var gy = S.H - 7, meX = Math.max(8, S.W * 0.14), boxX = S.W - 22;
        st.t += dt;
        if (st.phase === "write" && st.t > 1.4) { st.phase = "fetch"; }
        if (st.phase === "fetch") { if (toward(eg, meX + 10, gy - 14, 44, dt)) { eg.carry = "#fffaf2"; st.phase = "fly"; } }
        else if (st.phase === "fly") { if (toward(eg, boxX + 5, gy - 24, 44, dt)) { eg.carry = null; st.phase = "flag"; st.t = 0; heart = { x: boxX + 4, y: gy - 22 }; } }
        else if (st.phase === "flag") { if (heart) { toward(heart, meX + 4, gy - 22, 22, dt); if (heart.x <= meX + 5) heart = null; } if (!heart && st.t > 0.6) { st.phase = "write"; st.t = 0; } eagleHover(eg, S.W * 0.5, 9, t, dt); }
        else eagleHover(eg, S.W * 0.5, 9, t, dt);
      },
      draw: function (ctx, t) {
        var gy = ground(ctx, S.W, S.H, t), meX = Math.round(Math.max(8, S.W * 0.14)), boxX = Math.round(S.W - 22);
        draw(ctx, P.walk[0], meX, gy - 12, false);
        if (st.phase === "write") { ctx.fillStyle = PAL.white; ctx.fillRect(meX + 7, gy - 8, 5, 4); ctx.fillStyle = "#cfc7ba"; ctx.fillRect(meX + 7, gy - 8, 5, 1); ctx.fillRect(meX + 9, gy - 7, 1, 1); }
        // the mailbox, its flag up while a letter waits
        ctx.fillStyle = PAL.woodD; ctx.fillRect(boxX + 4, gy - 10, 2, 10);
        ctx.fillStyle = "#3b6fb6"; ctx.fillRect(boxX, gy - 17, 10, 7); ctx.fillStyle = "#2a5594"; ctx.fillRect(boxX, gy - 11, 10, 1);
        ctx.fillStyle = st.phase === "flag" ? "#ff6b5b" : "#a33"; ctx.fillRect(boxX + 10, st.phase === "flag" ? gy - 20 : gy - 15, 1, 4);
        if (heart) { var hx = Math.round(heart.x), hy = Math.round(heart.y); ctx.fillStyle = "#ff8a9a"; ctx.fillRect(hx, hy, 2, 1); ctx.fillRect(hx + 3, hy, 2, 1); ctx.fillRect(hx, hy + 1, 5, 1); ctx.fillRect(hx + 1, hy + 2, 3, 1); ctx.fillRect(hx + 2, hy + 3, 1, 1); }
        eagleDraw(ctx, eg, t);
      }
    };
  },
  // Not found: the eaglet looks for the lost thing, finds it, and takes it home.
  lost: function (S) {
    var R = rnd(5), eg, thing, st;
    function layout() { eg = { x: S.W * 0.2, y: 12, carry: null, face: false }; thing = { x: S.W * (0.3 + R() * 0.5) }; st = { t: 0, phase: "look" }; }
    layout();
    return {
      layout: layout,
      update: function (dt, t) {
        var gy = S.H - 7; st.t += dt;
        if (st.phase === "look") { eagleHover(eg, S.W * (0.5 + Math.sin(t * 0.6) * 0.38), 12, t, dt); if (st.t > 3.5) st.phase = "dive"; }
        else if (st.phase === "dive") { if (toward(eg, thing.x + 2, gy - 9, 44, dt)) { eg.carry = "#ffd27f"; st.phase = "home"; } }
        else if (st.phase === "home") { if (toward(eg, S.W + 14, 6, 50, dt)) { eg.x = -14; eg.carry = null; thing.x = S.W * (0.2 + R() * 0.6); st = { t: 0, phase: "look" }; } }
      },
      draw: function (ctx, t) {
        var gy = ground(ctx, S.W, S.H, t);
        if (!eg.carry) draw(ctx, block("#ffd27f"), thing.x, gy - 5);
        eagleDraw(ctx, eg, t);
        if (st.phase === "look") { var qx = Math.round(eg.x + 1), qy = Math.round(eg.y - 11); ctx.fillStyle = "#ffffff"; ctx.fillRect(qx, qy, 3, 1); ctx.fillRect(qx + 3, qy + 1, 1, 2); ctx.fillRect(qx + 1, qy + 3, 2, 1); ctx.fillRect(qx + 1, qy + 4, 1, 1); ctx.fillRect(qx + 1, qy + 6, 1, 1); }
      }
    };
  }
};

function PixelScene(canvas) {
  var name = canvas.getAttribute("data-pix"), make = SCENES[name]; if (!make) return null;
  var ctx = canvas.getContext("2d"), S = { W: 120, H: +(canvas.getAttribute("data-h") || 64) }, scene, t = 0, last = 0, acc = 0, raf = 0, on = false;
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  function size() {
    var w = canvas.clientWidth || canvas.parentNode.clientWidth || 360, scale = +(canvas.getAttribute("data-scale") || (w >= 900 ? 5 : 3));
    S.W = Math.max(64, Math.round(w / scale)); canvas.width = S.W; canvas.height = S.H; canvas.style.height = S.H * scale + "px";
    ctx.imageSmoothingEnabled = false;
    if (scene) scene.layout(); else scene = make(S);
  }
  function frame() {
    NIGHT = document.documentElement.getAttribute("data-light") === "night";
    skyFill(ctx, S.W, S.H, t); skyClouds(ctx, S.W, t); scene.draw(ctx, t);
  }
  function step(dt) { t += dt; scene.update(dt, t); }
  function loop(now) {
    raf = 0; if (!on) return;
    var dt = last ? Math.min(0.25, (now - last) / 1000) : 0; last = now; acc += dt;
    if (acc >= 1 / 15) { while (acc >= 1 / 15) { step(1 / 15); acc -= 1 / 15; } frame(); }
    raf = requestAnimationFrame(loop);
  }
  size();
  if (still) { for (var i = 0; i < 90; i++) step(1 / 15); frame(); }
  else frame();
  new ResizeObserver(function () { var w = S.W; size(); if (S.W !== w || still) frame(); }).observe(canvas);
  if (!still) new IntersectionObserver(function (es) { on = es[0].isIntersecting && !document.hidden; last = 0; if (on && !raf) raf = requestAnimationFrame(loop); }).observe(canvas);
  document.addEventListener("visibilitychange", function () { if (document.hidden) on = false; });
  return { canvas: canvas };
}

/** Bring every pixel chapter on the page to life: <canvas class="pix" data-pix="guide"> */
export function mountPixels(root) {
  Array.prototype.slice.call((root || document).querySelectorAll("canvas[data-pix]")).forEach(function (c) { if (!c._pix) c._pix = PixelScene(c); });
}
