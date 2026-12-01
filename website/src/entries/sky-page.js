// The pages around the home page (guide, work, privacy, contact, 404), in the
// home page's world: the hour's sky behind every word, the meadow and the
// cloud in the footer, the same bar and light switch. The pages are
// prerendered HTML (src/components/sky/Sky.tsx); this only brings them to life.
import Lenis from "lenis";
import "@fontsource-variable/instrument-sans/wdth.css";
import "../cinema/cinema.css";
import "../cinema/pages.css";
import { initDaylight, paintSky } from "../cinema/daylight.js";

export function skyPage() {
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var root = document.documentElement, canvas = document.getElementById("world"), veil = document.getElementById("veil");
  var foot = document.getElementById("foot"), bar = document.querySelector(".bar");
  var world = { ok: false }, hour = 12, ready = false, lift = 1;
  function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
  initDaylight(function (h) { hour = h; paintSky(h); if (world.ok) world.setHour(h); });
  // The 3D arrives after the words: the sky and its clouds behind the page, the meadow in the footer.
  function loadWorld() {
    if (loadWorld.done) return; loadWorld.done = true;
    import("../cinema/world.js").then(function (m) {
      world = m.createWorld(canvas);
      if (!world.ok) return;
      world.setView(1); world.setHour(hour); ready = true; place();
      requestAnimationFrame(function () { root.classList.add("world-on"); });
    });
  }
  function place() {
    var y = window.scrollY, vh = innerHeight, footTop = foot.offsetTop;
    lift = 1 - smooth(footTop - vh * 0.95, footTop - vh * 0.1, y);
    if (ready) {
      world.setAlt(y / Math.max(1, footTop - vh));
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
  (window.requestIdleCallback || function (f) { setTimeout(f, 400); })(loadWorld);
}
