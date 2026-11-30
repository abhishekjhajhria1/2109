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
