// What the cloud's blocks do as you scroll (1 Dec 2026). The cloud is Saekhi;
// the things it takes care of are real objects (props.js). So the blocks
// open the story as your day in pieces - every block loose and turning among
// the messages and deadlines - then gather into a small cloud beside each
// chapter's objects (the cards fly out of it and back into it), circle the
// phone in "It stays yours", and rise away before the long read.
//
// Each formation is where every block goes, its colour and size; the world
// (world.js) flies the blocks between formations as the page scrolls, each
// on its own slightly later path, so a change reads as a crowd moving.
// Units: one block. x right, y up, z toward you.

var C = { white: "#fffaf2", gold: "#ffd27f", sky: "#9fd3ff", green: "#a8e6a1", peach: "#ffb38a", mint: "#8fe3d1", butter: "#f6e27f", lime: "#c4e86b", pink: "#ff9fae", ice: "#cfe0ff" };
var GROUPS = [C.gold, C.sky, C.green, C.peach, C.mint, C.butter, C.lime, C.pink, C.ice];

function rng(seed) { return function () { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }
function rgb(hex) { var n = parseInt(hex.slice(1), 16); return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255]; }
function arrays(N) { return { pos: new Float32Array(N * 3), col: new Float32Array(N * 3), scl: new Float32Array(N), spin: new Float32Array(N), dyn: null }; }

// Saekhi, small: the cloud's own shape, every block in its own place, beside the chapter.
function mini(at, cs) {
  cs = cs || 0.3;
  return function (N, cells) {
    var f = arrays(N), w = rgb(C.white);
    for (var i = 0; i < N; i++) {
      var c = cells[i];
      f.pos[i * 3] = at[0] + c.x / 0.47 * cs; f.pos[i * 3 + 1] = at[1] + c.y / 0.47 * cs; f.pos[i * 3 + 2] = at[2] + c.z / 0.47 * cs;
      f.col.set(w, i * 3); f.scl[i] = cs * 0.95;
    }
    f.dyn = function (i, t, o) { o[1] += Math.sin(t * 0.8) * 0.12; o[0] += Math.sin(t * 0.37) * 0.08; };
    return f;
  };
}
// Your day, in pieces: every block loose, turning, some coloured like the things they are.
function storm(N) {
  var f = arrays(N), R = rng(31);
  for (var i = 0; i < N; i++) {
    var a = R() * Math.PI * 2, b = Math.acos(2 * R() - 1), r = 3 + Math.pow(R(), 0.6) * 6.5;
    f.pos[i * 3] = 1.5 + Math.cos(a) * Math.sin(b) * r * 0.82; f.pos[i * 3 + 1] = Math.cos(b) * r * 0.8; f.pos[i * 3 + 2] = Math.sin(a) * Math.sin(b) * r * 0.6 - 2.6;
    f.col.set(rgb(R() < 0.4 ? GROUPS[Math.floor(R() * 9)] : C.white), i * 3); f.scl[i] = 0.32 + R() * 0.38; f.spin[i] = 1;
  }
  f.dyn = function (i, t, o) { o[0] += Math.sin(t * 0.5 + i) * 0.35; o[1] += Math.cos(t * 0.4 + i * 1.7) * 0.35; };
  return f;
}
// It stays yours: the blocks circle the phone, behind it, as a guard does.
function aura(at, rx, ry) {
  return function (N) {
    var f = arrays(N), R = rng(13), meta = [];
    for (var i = 0; i < N; i++) {
      var layer = i % 3, a0 = i / N * Math.PI * 2 * 3 + layer * 0.7, rr = 1 + layer * 0.09 + (R() - 0.5) * 0.06;
      meta.push([a0, rr, layer]);
      f.col.set(rgb(R() < 0.12 ? C.gold : C.white), i * 3); f.scl[i] = 0.22 + R() * 0.1;
    }
    function put(i, t, o) { var m = meta[i], a = m[0] + t * (m[2] === 1 ? -0.16 : 0.2); o[0] = at[0] + Math.cos(a) * rx * m[1]; o[1] = at[1] + Math.sin(a) * ry * m[1]; o[2] = at[2] - m[2] * 0.35 + Math.sin(a * 3) * 0.25; }
    for (var j = 0; j < N; j++) { var o = [0, 0, 0]; put(j, 0, o); f.pos.set(o, j * 3); }
    f.dyn = function (i, t, o) { put(i, t, o); };
    return f;
  };
}
// Away: up and out of the frame, while a page's long read goes by.
function away(N, cells) {
  var f = arrays(N), w = rgb(C.white);
  for (var i = 0; i < N; i++) { var c = cells[i]; f.pos[i * 3] = c.x / 0.47 * 0.6 + 4; f.pos[i * 3 + 1] = c.y / 0.47 * 0.6 + 36; f.pos[i * 3 + 2] = c.z / 0.47 * 0.6; f.col.set(w, i * 3); f.scl[i] = 0.6; }
  return f;
}

// Where Saekhi waits in each of the home page's chapters; props.js flies the
// chapter's cards out of the same place.
export var HOME_CLOUDS = [null, [2.0, 5.2, -1.5], [3.2, 5.4, -2], [3.2, 5.4, -2], [-5.6, 4.8, -1.5], [3.0, 5.2, -2], [-5.0, 4.8, -1.5], [4.6, 4.9, -1.5], [0.4, 4.6, -1.5], null];
export var HOME_STORY = [storm].concat(HOME_CLOUDS.slice(1, 9).map(function (at) { return mini(at); }), [aura([-1.3, -0.3, -1.4], 3.6, 5.7), away]);

export var PAGE_CLOUD = [0.8, 5.5, -2];
// Each page's storyboard: in from above, Saekhi beside the page's object
// (the guide: beside each group's tile too), away.
export function pageStory(page, wide, groups) {
  var list = [away], n = page === "guide" && wide ? 1 + groups : 1;
  for (var i = 0; i < n; i++) list.push(mini(PAGE_CLOUD));
  list.push(away);
  return list;
}
