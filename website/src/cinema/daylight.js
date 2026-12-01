// Day or night on saekhi.com (30 Nov 2026, the owner: "both dark n light
// theme changing automatically according to time from morning to evening and
// then night also give user option to switch").
//
// Auto follows the visitor's own clock, read from the browser only: the page
// is light from 6:00 to 18:59 and dark otherwise, and the landscape's sun
// moves with the actual minute. Day or Night, once chosen in the bar, is kept
// on this device until the visitor picks Auto again. The same rule runs
// before first paint in index.html's head, so the page never flashes the
// wrong light.

// The light at each hour. Colours are sRGB [r, g, b].
export var KEYS = [
  { h: 0, top: [4, 10, 24], hi: [8, 20, 40], mid: [12, 30, 52], hor: [26, 48, 74], sun: [170, 190, 220], lit: [40, 62, 56], dark: [6, 12, 14], amb: [30, 46, 70], sunI: 0.9, stars: 1, exp: 1.05 },
  { h: 4.8, top: [5, 12, 28], hi: [9, 22, 44], mid: [14, 34, 58], hor: [32, 56, 82], sun: [170, 190, 220], lit: [40, 62, 56], dark: [6, 12, 14], amb: [30, 46, 70], sunI: 0.9, stars: 1, exp: 1.05 },
  { h: 6.2, top: [50, 98, 160], hi: [96, 144, 188], mid: [184, 190, 186], hor: [250, 204, 146], sun: [255, 184, 112], lit: [122, 142, 62], dark: [28, 40, 20], amb: [110, 120, 140], sunI: 2.4, stars: 0.1, exp: 0.95 },
  { h: 8.2, top: [54, 110, 182], hi: [88, 144, 204], mid: [138, 184, 222], hor: [214, 230, 236], sun: [255, 222, 176], lit: [150, 182, 78], dark: [34, 58, 26], amb: [130, 160, 196], sunI: 3.0, stars: 0, exp: 0.9 },
  { h: 12, top: [50, 104, 178], hi: [76, 134, 200], mid: [120, 172, 222], hor: [200, 224, 240], sun: [255, 238, 210], lit: [134, 180, 70], dark: [36, 70, 30], amb: [140, 172, 210], sunI: 3.3, stars: 0, exp: 0.85 },
  { h: 16, top: [54, 108, 180], hi: [86, 142, 204], mid: [132, 178, 220], hor: [228, 224, 206], sun: [255, 224, 164], lit: [124, 168, 62], dark: [30, 54, 24], amb: [130, 156, 188], sunI: 3.0, stars: 0, exp: 0.9 },
  { h: 18.25, top: [36, 90, 160], hi: [92, 142, 186], mid: [196, 188, 170], hor: [250, 196, 128], sun: [255, 192, 112], lit: [92, 138, 56], dark: [22, 40, 18], amb: [120, 110, 120], sunI: 2.6, stars: 0.03, exp: 0.95 },
  { h: 19.3, top: [12, 26, 52], hi: [24, 46, 78], mid: [36, 64, 100], hor: [78, 100, 128], sun: [170, 190, 220], lit: [46, 66, 58], dark: [8, 14, 16], amb: [40, 56, 80], sunI: 0.4, stars: 0.6, exp: 1.0 },
  { h: 24, top: [4, 10, 24], hi: [8, 20, 40], mid: [12, 30, 52], hor: [26, 48, 74], sun: [170, 190, 220], lit: [40, 62, 56], dark: [6, 12, 14], amb: [30, 46, 70], sunI: 0.9, stars: 1, exp: 1.05 }
];
export var SUNRISE = 6.0, SUNSET = 18.6;
var COLS = ["top", "hi", "mid", "hor", "sun", "lit", "dark", "amb"];

function lerp(a, b, k) { return a + (b - a) * k; }
function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }

export function lightAt(h) {
  h = ((h % 24) + 24) % 24;
  for (var i = 0; i < KEYS.length - 1; i++) {
    var a = KEYS[i], b = KEYS[i + 1];
    if (h >= a.h && h <= b.h) {
      var k = smooth(0, 1, (h - a.h) / (b.h - a.h)), o = { h: h };
      COLS.forEach(function (n) { o[n] = [lerp(a[n][0], b[n][0], k), lerp(a[n][1], b[n][1], k), lerp(a[n][2], b[n][2], k)]; });
      o.sunI = lerp(a.sunI, b.sunI, k); o.stars = lerp(a.stars, b.stars, k); o.exp = lerp(a.exp, b.exp, k);
      return o;
    }
  }
  return lightAt(0);
}

// The page is the same sky: its colours come from the same table as the 3D
// scene, so the sky behind the words matches the sky over the meadow.
function hex(c) { return "rgb(" + Math.round(c[0]) + "," + Math.round(c[1]) + "," + Math.round(c[2]) + ")"; }
export function paintSky(h) {
  var L = lightAt(h), s = document.documentElement.style;
  s.setProperty("--sky-top", hex(L.top)); s.setProperty("--sky-hi", hex(L.hi));
  s.setProperty("--sky-mid", hex(L.mid)); s.setProperty("--sky-hor", hex(L.hor)); s.setProperty("--sun", hex(L.sun));
}

var KEY = "saekhi-light";
var DAY_FROM = 6, NIGHT_FROM = 19;

export function nowHour(d) { d = d || new Date(); return d.getHours() + d.getMinutes() / 60; }
function isNightHour(h) { return h < DAY_FROM || h >= NIGHT_FROM; }

export function getChoice() {
  try { var v = localStorage.getItem(KEY); if (v === "day" || v === "night") return v; } catch (e) {}
  return "auto";
}
function setChoice(v) { try { if (v === "auto") localStorage.removeItem(KEY); else localStorage.setItem(KEY, v); } catch (e) {} }

// The hour the landscape shows: the real one when it agrees with the choice,
// otherwise a fair stand-in (mid-morning for Day, late evening for Night).
export function sceneHour(choice) {
  var h = nowHour();
  if (choice === "day") return isNightHour(h) ? 10.5 : h;
  if (choice === "night") return isNightHour(h) ? h : 22;
  return h;
}
export function pageLight(choice) { return choice === "auto" ? (isNightHour(nowHour()) ? "night" : "day") : choice; }

var THEME = { day: "#4c86c6", night: "#07111f" };

export function initDaylight(onChange) {
  var root = document.documentElement, choice = getChoice();
  var meta = document.querySelector('meta[name="theme-color"]');
  var buttons = Array.prototype.slice.call(document.querySelectorAll("[data-light-pick]"));
  function apply() {
    var light = pageLight(choice);
    root.setAttribute("data-light", light);
    root.setAttribute("data-light-choice", choice);
    if (meta) meta.setAttribute("content", THEME[light]);
    buttons.forEach(function (b) { b.setAttribute("aria-pressed", b.getAttribute("data-light-pick") === choice ? "true" : "false"); });
    onChange(sceneHour(choice), light, choice);
  }
  buttons.forEach(function (b) {
    b.addEventListener("click", function () { choice = b.getAttribute("data-light-pick"); setChoice(choice); apply(); });
  });
  apply();
  // the sun keeps moving while the page is open
  setInterval(apply, 60000);
  document.addEventListener("visibilitychange", function () { if (!document.hidden) apply(); });
  return { choice: function () { return choice; } };
}
