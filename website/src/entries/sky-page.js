// The pages around the home page (guide, work, privacy, contact, 404), in the
// home page's world: the hour's sky behind every word, the cloud's blocks
// building the page's emblem beside its title (and, on the guide, each group's
// icon beside the group), the meadow and the cloud in the footer, the same bar
// and light switch. The pages are
// prerendered HTML (src/components/sky/Sky.tsx); this only brings them to life.
import Lenis from "lenis";
import "@fontsource-variable/instrument-sans/wdth.css";
import "../cinema/cinema.css";
import "../cinema/pages.css";
import { initDaylight, paintSky } from "../cinema/daylight.js";
import { pageStory } from "../cinema/story.js";
import { PIXELS, GROUP_PIXEL } from "../content/pixels";
import { EVERYTHING } from "../content/home";

export function skyPage() {
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var root = document.documentElement, canvas = document.getElementById("world"), veil = document.getElementById("veil");
  var foot = document.getElementById("foot"), bar = document.querySelector(".bar");
  var world = { ok: false }, hour = 12, ready = false, lift = 1;
  function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
  initDaylight(function (h) { hour = h; paintSky(h); if (world.ok) world.setHour(h); });
  // The page's story: the blocks drop in from above to build its emblem, leave
  // as the long read starts, and come back as the cloud in the footer.
  var page = (document.querySelector("main[data-page]") || { dataset: {} }).dataset.page || "guide";
  var wide = innerWidth >= 1000 && innerHeight >= 560;
  var icons = EVERYTHING.map(function (g) { return PIXELS[GROUP_PIXEL[g.id] || "catch"][0]; });
  var chapters = Array.prototype.slice.call(document.querySelectorAll("[data-chapter]")), marks = [];
  if (!wide) chapters = chapters.filter(function (c) { return !c.hasAttribute("data-wide"); });
  function measure() { marks = chapters.map(function (c) { var r = c.getBoundingClientRect(); return [r.top + scrollY + Math.min(r.height, innerHeight) / 2, +c.getAttribute("data-chapter")]; }); }
  function storyAt(v) {
    if (!marks.length) return 1;
    if (v <= marks[0][0]) return marks[0][1];
    for (var i = 0; i < marks.length - 1; i++) if (v < marks[i + 1][0]) { var fr = (v - marks[i][0]) / (marks[i + 1][0] - marks[i][0]); return marks[i][1] + (marks[i + 1][1] - marks[i][1]) * smooth(0.3, 0.8, fr); }
    return marks[marks.length - 1][1];
  }
  var enter = still ? 1 : 0;
  function loadWorld() {
    if (loadWorld.done) return; loadWorld.done = true;
    import("../cinema/world.js").then(function (m) {
      world = m.createWorld(canvas, { story: pageStory(page, wide, icons), phoneU: 0.2, phoneOx: 16.5, phoneOy: 34, deskOx: 8.2 });
      if (!world.ok) return;
      world.setView(1); world.setHour(hour); ready = true; measure(); place();
      requestAnimationFrame(function () { root.classList.add("world-on"); });
      if (!still) { var t0 = performance.now(); (function grow(now) { enter = Math.min(1, (now - t0) / 1600); place(); if (enter < 1) requestAnimationFrame(grow); })(t0); }
    });
  }
  addEventListener("load", measure); addEventListener("resize", measure);
  function place() {
    var y = window.scrollY, vh = innerHeight, footTop = foot.offsetTop;
    lift = 1 - smooth(footTop - vh * 0.95, footTop - vh * 0.1, y);
    if (ready) {
      var st = storyAt(y + vh * 0.5); world.setStory(enter < 1 ? enter * Math.min(1, st) : st);
      if (still) { world.setLift(1); veil.style.opacity = "1"; if (lift < 0.5) { world.setLift(0); veil.style.opacity = String(lift); } }
      else { world.setLift(lift); veil.style.opacity = "0"; }
    }
    var atFoot = y > footTop - vh * 0.35;
    bar.classList.toggle("over", y > 40 && !atFoot);
    bar.classList.toggle("atfoot", atFoot);
  }
  addEventListener("scroll", place, { passive: true });
  addEventListener("resize", place);
  document.addEventListener("click", function (e) {
    if (!world.ok || lift > 0.3 || e.target.closest("a,button,input,label,summary,details,form,.bar")) return;
    world.scatter();
  });
  if (!still) {
    var lenis = new Lenis({ lerp: 0.09 });
    lenis.on("scroll", place);
    (function raf(t) { lenis.raf(t); requestAnimationFrame(raf); })(performance.now());
    document.querySelectorAll('a[href^="#"]').forEach(function (a) { a.addEventListener("click", function (e) { var id = a.getAttribute("href"); if (id.length > 1 && document.querySelector(id)) { e.preventDefault(); lenis.scrollTo(id, { offset: -90 }); history.replaceState(null, "", id); } }); });
  }
  place();
  (window.requestIdleCallback || function (f) { setTimeout(f, 300); })(loadWorld);
}
