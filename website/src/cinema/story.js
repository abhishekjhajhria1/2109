// The story the cloud's blocks act out as you scroll (1 Dec 2026, the owner:
// "where is high quality 3d animation that moves as website is scrolled and
// explain everything"). Each chapter is a formation: where every one of the
// cloud's blocks goes, what colour it turns, how big it is. The world
// (world.js) flies the blocks from one formation to the next as the page
// scrolls, each block on its own slightly later path, so a change reads as a
// crowd moving, not a slide changing. Blocks a shape does not need gather as
// a small cloud beside it: Saekhi is in every chapter.
//
// Units: one block. x right, y up, z toward you. Every behaviour a formation
// shows is in the beta.

var C = {
  white: "#fffaf2", ice: "#cfe0ff", sky: "#9fd3ff", gold: "#ffd27f", green: "#a8e6a1", peach: "#ffb38a",
  mint: "#8fe3d1", butter: "#f6e27f", lime: "#c4e86b", pink: "#ff9fae", meet: "#86a9d6", ink: "#2a4a78", warm: "#ffb08a", blue: "#7cc0ff"
};
var GROUPS = [C.gold, C.sky, C.green, C.peach, C.mint, C.butter, C.lime, C.pink, C.ice];

function rng(seed) { return function () { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }
function rgb(hex) { var n = parseInt(hex.slice(1), 16); return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255]; }
function box(w, h, d, x0, y0, z0, out, col) { for (var y = 0; y < h; y++) for (var z = 0; z < d; z++) for (var x = 0; x < w; x++) out.push({ p: [x0 + x, y0 + y, z0 + z], c: typeof col === "function" ? col(x, y, z) : col }); return out; }
function bitmap(rows, x0, y0, z0, map, out, depth) {
  rows.forEach(function (r, y) { for (var x = 0; x < r.length; x++) { var ch = r[x]; if (ch === "." || !map[ch]) continue; for (var z = 0; z < (depth || 1); z++) out.push({ p: [x0 + x, y0 + rows.length - 1 - y, z0 + z], c: map[ch] }); } });
  return out;
}

// Turn a list of voxels into the arrays the world reads; leftover blocks make the small cloud.
function pack(list, N, cells, opt) {
  opt = opt || {};
  var pos = new Float32Array(N * 3), col = new Float32Array(N * 3), scl = new Float32Array(N), spin = new Float32Array(N);
  var cx = opt.cx || 0, cy = opt.cy || 0, cz = opt.cz || 0;
  var c0 = opt.cloudAt || [6, 4.6, -1], cs = opt.cloudScale == null ? 0.42 : opt.cloudScale, k = 0;
  for (var i = 0; i < N; i++) {
    if (i < list.length) {
      var v = list[i], c = rgb(v.c || C.white);
      pos[i * 3] = v.p[0] - cx; pos[i * 3 + 1] = v.p[1] - cy; pos[i * 3 + 2] = v.p[2] - cz;
      col.set(c, i * 3); scl[i] = v.s == null ? 0.94 : v.s; spin[i] = v.r || 0;
    } else {
      // the small cloud: the cloud's own shape, a few blocks of it, as Saekhi watching
      var cell = cells[(k * 7) % cells.length]; k++;
      pos[i * 3] = c0[0] + cell.x / 0.47 * cs; pos[i * 3 + 1] = c0[1] + cell.y / 0.47 * cs; pos[i * 3 + 2] = c0[2] + cell.z / 0.47 * cs;
      col.set(rgb(C.white), i * 3); scl[i] = cs * 0.95; spin[i] = 0;
    }
  }
  return { pos: pos, col: col, scl: scl, spin: spin, dyn: opt.dyn || null, used: list.length };
}

// ---------- the home page's chapters ----------
var F = {
  // Your day, in pieces: every block loose, turning, a few of them coloured like the things they are.
  storm: function (N, cells) {
    var R = rng(31), list = [];
    for (var i = 0; i < N; i++) {
      var a = R() * Math.PI * 2, b = Math.acos(2 * R() - 1), r = 3 + Math.pow(R(), 0.6) * 6.5;
      list.push({ p: [1.5 + Math.cos(a) * Math.sin(b) * r * 0.82, Math.cos(b) * r * 0.82, Math.sin(a) * Math.sin(b) * r * 0.6], c: R() < 0.45 ? GROUPS[Math.floor(R() * 9)] : C.white, s: 0.6 + R() * 0.5, r: 1 });
    }
    return pack(list, N, cells, { dyn: function (i, t, o) { o[0] += Math.sin(t * 0.5 + i) * 0.35; o[1] += Math.cos(t * 0.4 + i * 1.7) * 0.35; } });
  },
  // It catches: three streams from three apps pour into one tray.
  catch: function (N, cells) {
    var list = [];
    box(8, 2, 3, -4, -5, -1, list, function (x, y) { return y === 1 ? C.gold : C.white; });
    box(8, 1, 1, -4, -3, 1, list, C.white);
    var streamStart = list.length, perStream = Math.max(10, Math.floor((N - streamStart - 30) / 3));
    var paths = [[[-13, 6, 0], [-6, 6, 1], [-1, 1, 0]], [[-14, 0, 1], [-7, 1, 2], [-1, -1, 0]], [[-13, -6, 0], [-7, -5, 1], [-1, -2, 0]]];
    for (var s = 0; s < 3; s++) for (var j = 0; j < perStream; j++) list.push({ p: paths[s][0].slice(), c: GROUPS[(s * 3 + j) % 9], s: 0.62, path: s, ph: j / perStream });
    function bez(P, u, o) { var a = (1 - u) * (1 - u), b = 2 * (1 - u) * u, c = u * u; o[0] = a * P[0][0] + b * P[1][0] + c * P[2][0]; o[1] = a * P[0][1] + b * P[1][1] + c * P[2][1]; o[2] = a * P[0][2] + b * P[1][2] + c * P[2][2]; }
    var f = pack(list, N, cells, { cx: 0, cy: 0, cloudAt: [5.5, 4.8, -1] });
    var meta = list.map(function (v) { return v.path == null ? null : [v.path, v.ph]; });
    f.dyn = function (i, t, o) { var m = meta[i]; if (!m) return; var u = (m[1] + t * 0.12) % 1; bez(paths[m[0]], u, o); o[1] -= u > 0.9 ? (u - 0.9) * 12 : 0; };
    // the stream's start positions for the flight in, mid-path
    meta.forEach(function (m, i) { if (m) { var o = [0, 0, 0]; bez(paths[m[0]], m[1], o); f.pos[i * 3] = o[0]; f.pos[i * 3 + 1] = o[1]; f.pos[i * 3 + 2] = o[2]; } });
    return f;
  },
  // It plans: a week, five days, eight hours; meetings fixed, tasks placed in the gaps.
  plan: function (N, cells) { return week(N, cells, false); },
  // It keeps up: the 2 pm runs late, the rest moves, one thing goes to tomorrow.
  keep: function (N, cells) { return week(N, cells, true); },
  // It reads it for you: a screenshot, its lines, and the facts lifted out of it.
  read: function (N, cells) {
    var list = [];
    box(7, 9, 1, -7, -4, 0, list, C.white);
    [[1, 6, 5, C.ice], [1, 4, 3, C.gold], [1, 2, 5, C.ice], [1, 0, 2, C.gold]].forEach(function (l) { box(l[2], 1, 1, -7 + l[0], -4 + l[1], 1, list, l[3]); });
    [[2, 2.5, C.gold], [2, 0, C.sky], [2, -2.5, C.green]].forEach(function (f, i) { box(3, 1, 1, f[0] + (i % 2), f[1], 2, list, f[2]); });
    return pack(list, N, cells, { cloudAt: [5.5, 4.8, -1] });
  },
  // It speaks up: three notifications at their times, and a bell.
  speak: function (N, cells) {
    var list = [];
    [[4, -1], [0, 1], [-4, 0]].forEach(function (n, i) { box(8, 2, 1, -5 + n[1], n[0] - 1, 0, list, C.white); box(2, 2, 1, -5 + n[1], n[0] - 1, 1, list, [C.gold, C.peach, C.mint][i]); });
    bitmap(["..g..", ".ggg.", ".ggg.", "ggggg", "..g.."], 4, 4, 0, { g: C.gold }, list);
    return pack(list, N, cells, { cloudAt: [6, -5, -1] });
  },
  // It answers from what you kept: a question, and its answer with where it came from.
  answer: function (N, cells) {
    var list = [];
    bitmap(["wwwwwwwww", "wwwwwwwww", "wwwwwwwww", "wwwwwwwww", ".ww......", ".w......."], -8, 1, 0, { w: C.white }, list);
    box(1, 1, 1, -6, 3, 1, list, C.sky); box(1, 1, 1, -4, 3, 1, list, C.gold); box(1, 1, 1, -2, 3, 1, list, C.mint);
    bitmap(["iiiiiii", "iiiiiii", "iiiiiii", "......i"], -1, -5, 0, { i: C.ice }, list);
    box(4, 1, 1, 0, -3, 1, list, C.gold);
    return pack(list, N, cells, { cloudAt: [6, 4.8, -1] });
  },
  // It helps you improve: a staircase you climb, a step at a time, the top lit.
  improve: function (N, cells) {
    var list = [];
    for (var s = 0; s < 7; s++) box(1, s + 1, 2, -6 + s * 1.15, -5, 0, list, function (x, y) { return y === s ? (s === 6 ? C.gold : C.green) : C.white; });
    box(1, 2, 1, 2.2, 3, 0.5, list, C.gold);
    return pack(list, N, cells, { cloudAt: [-3, 4.8, -1] });
  },
  // It looks after the rest: what you spent, the water you drank, the workout your watch saw.
  life: function (N, cells) {
    var list = [];
    for (var i = 0; i < 6; i++) list.push({ p: [-6 + (i % 2) * 0.2, -5 + i, 0], c: C.gold });
    box(2, 7, 2, -2, -5, 0, list, function (x, y) { return y < 5 ? C.blue : C.ice; });
    for (var k = 0; k < 10; k++) { var a = k / 10 * Math.PI * 2; list.push({ p: [4 + Math.cos(a) * 2.6, -1 + Math.sin(a) * 2.6, 0], c: k < 8 ? C.green : C.white }); }
    return pack(list, N, cells, { cloudAt: [6, 4.8, -1] });
  },
  // It stays yours: a phone, what you keep inside it, and the lock in front.
  yours: function (N, cells) {
    var list = [];
    box(7, 12, 1, -6, -6, 0, list, function (x, y) { return x === 0 || x === 6 || y === 0 || y === 11 ? C.ink : (y > 7 ? C.ice : (y % 2 ? C.white : GROUPS[(x + y) % 9])); });
    bitmap([".ggg.", "g...g", "g...g", "ggggg", "gg.gg", "ggggg"], 1, -4, 2, { g: C.gold }, list);
    return pack(list, N, cells, { cloudAt: [6, 4.8, -1] });
  },
  // Saekhi at rest, beside what you read next.
  rest: function (N, cells) {
    var list = [];
    for (var i = 0; i < N; i++) { var c = cells[i]; list.push({ p: [c.x / 0.47 * 0.62, c.y / 0.47 * 0.62, c.z / 0.47 * 0.62], c: C.white, s: 0.6 }); }
    return pack(list, N, cells, { cx: -6.5, cy: 3.5 });
  },
  // Away: up and out of the frame, while a page's long read goes by.
  away: function (N, cells) {
    var list = [];
    for (var i = 0; i < N; i++) { var c = cells[i]; list.push({ p: [c.x / 0.47 * 0.6 + 4, c.y / 0.47 * 0.6 + 36, c.z / 0.47 * 0.6], c: C.white, s: 0.6 }); }
    return pack(list, N, cells);
  }
};

function week(N, cells, moved) {
  var list = [], meet = { "0,1": 1, "1,1": 1, "2,5": 1, "3,2": 1, "4,1": 1, "1,5": 1, "4,6": 1 }, task = { "0,3": C.gold, "1,3": C.green, "2,2": C.peach, "2,6": C.gold, "3,4": C.mint, "4,3": C.green, "0,6": C.sky, "3,6": C.peach, "2,7": C.butter };
  for (var d = 0; d < 5; d++) for (var h = 0; h < 8; h++) {
    var k = d + "," + h, x = -6 + d * 1.3, y = 3.5 - h, c = meet[k] ? C.meet : task[k] || null;
    var item = { p: [x, y, c ? 0.4 : 0], c: c || C.white, s: c ? 0.94 : 0.6 };
    if (moved) {
      if (k === "2,5") { item.c = C.warm; }                   // the 2 pm runs late...
      if (k === "2,6") { item.p = [x, y - 1, 0.4]; }          // ...so what came after it moves down
      if (k === "2,7") { item.p = [x + 5 * 1.3 + 0.6, 3.5, 0.4]; item.c = C.butter; } // ...and what can wait goes to tomorrow
    }
    list.push(item);
  }
  if (moved) list.push({ p: [-6 + 2 * 1.3, 3.5 - 6, 0.4], c: C.warm });   // the overrun, a block longer
  for (var r = 0; r < 8; r++) list.push({ p: [-6 + 5 * 1.3 + 0.6, 3.5 - r, -0.2], c: C.ice, s: 0.32 }); // tomorrow's column, faint
  return pack(list, N, cells, { cloudAt: [5.8, 4.8, -1] });
}

// ---------- the other pages' emblems ----------
// The guide: everything, sorted - nine stacks, one a group, each its own colour.
F.sorted = function (N, cells) {
  var list = [], h = [5, 3, 6, 4, 2, 4, 3, 5, 2];
  for (var g = 0; g < 9; g++) box(2, h[g], 2, -7 + (g % 3) * 3.2 + Math.floor(g / 3) * 1.2, -5 + Math.floor(g / 3) * 0.2, -Math.floor(g / 3) * 3.2, list, function (x, y) { return y === h[g] - 1 ? GROUPS[g] : shadeHex(GROUPS[g]); });
  return pack(list, N, cells, { cloudAt: [6, 4.8, -1] });
};
// Work: your tower of real work, and the week beside it with everything else sorted in.
F.tower = function (N, cells) {
  var list = [];
  box(2, 10, 2, -7, -5, 0, list, function (x, y) { return y % 3 === 2 ? C.sky : C.white; });
  for (var d = 0; d < 5; d++) box(1, 2 + (d * 2) % 4, 1, -2 + d * 1.5, -5, 0, list, function (x, y) { return GROUPS[(d * 2 + y) % 9]; });
  return pack(list, N, cells, { cloudAt: [5, 4.8, -1] });
};
// Contact: a letter, sealed, on its way.
F.letter = function (N, cells) {
  var list = [];
  bitmap(["wwwwwwwwwww", "wiwwwwwwwiw", "wwiwwwwwiww", "wwwiwwwiwww", "wwwwigiwwww", "wwwwwgwwwww", "wwwwwwwwwww"], -5, 1, 0, { w: C.white, i: C.ice, g: C.gold }, list, 2);
  return pack(list, N, cells, { cloudAt: [5, 4.8, -1] });
};
// Not found: a question, asked in blocks.
F.question = function (N, cells) {
  var list = [];
  bitmap([".gggg.", "gg..gg", "....gg", "...gg.", "..gg..", "..gg..", "......", "..gg.."], -3, -4, 0, { g: C.gold }, list, 2);
  return pack(list, N, cells, { cloudAt: [5, 4.8, -1] });
};
function shadeHex(hex) { var n = parseInt(hex.slice(1), 16), f = function (v) { return Math.round(v * 0.82 + 255 * 0.18 * 0); }; return "#" + ((1 << 24) | (f(n >> 16 & 255) << 16) | (f(n >> 8 & 255) << 8) | f(n & 255)).toString(16).slice(1); }

// The nine groups' icons (src/content/pixels.ts), each built from the blocks, for the guide.
export function iconFormation(rows) {
  return function (N, cells) {
    var list = [];
    bitmap(rows, -6, -6, 0, { w: C.white, s: C.ice, g: C.gold }, list, 2);
    return pack(list, N, cells, { cloudAt: [6.5, 4.8, -1] });
  };
}

export var HOME_STORY = ["storm", "catch", "plan", "keep", "read", "speak", "answer", "improve", "life", "yours", "away"].map(function (k) { return F[k]; });
export var FORMS = F;

// Each page's storyboard: in from above, the page's emblem, (the guide: one icon a group), away.
export function pageStory(page, wide, icons) {
  var em = { guide: F.sorted, work: F.tower, privacy: F.yours, contact: F.letter, lost: F.question }[page] || F.sorted;
  var list = [F.away, em];
  if (page === "guide" && wide && icons) icons.forEach(function (rows) { list.push(iconFormation(rows)); });
  list.push(F.away);
  return list;
}
