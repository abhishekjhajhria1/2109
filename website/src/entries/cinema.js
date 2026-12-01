// saekhi.com's home page (see src/cinema/cinema.css for what the page is).
// One world behind the whole page (src/cinema/world.js): the scroll lifts the
// camera from the meadow into the sky and brings it back down at the footer.
import Lenis from "lenis";
import "@fontsource-variable/instrument-sans/wdth.css";
import "../cinema/cinema.css";
import { initDaylight, paintSky } from "../cinema/daylight.js";
import { EVERYTHING, EVERYTHING_COUNT } from "../content/home";
import { HOME_STORY, HOME_CLOUDS } from "../cinema/story.js";
import { pixelSVG, GROUP_PIXEL } from "../content/pixels";

(function () {
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var root = document.documentElement;
  root.setAttribute("data-who", "general");
  function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }

  /* What changes with the role: the four scenes (scenes.js), the closing line and the accent. */
  var CLOSE = {
    general: ["Less on your mind.", "More in it."],
    student: ["Less chasing.", "More learning."],
    engineer: ["Less switching.", "More building."],
    manager: ["Fewer loose ends.", "More leading."]
  };

  /* ---------- The world ---------- */
  // Until the 3D arrives (or if it never does) the veil is the sky: a plain
  // gradient in the hour's colours. Under Reduce Motion the camera never
  // moves; the veil fades in over the meadow instead.
  var canvas = document.getElementById("world"), veil = document.getElementById("veil");
  var world = { ok: false }, hour = 12, worldReady = false;
  initDaylight(function (h) { hour = h; paintSky(h); if (world.ok) world.setHour(h); });
  import("../cinema/world.js").then(function (m) {
    world = m.createWorld(canvas, { story: HOME_STORY, props: { page: "home", clouds: HOME_CLOUDS }, phoneU: 0.66, phoneOy: 5.7 });
    if (!world.ok) return;
    world.setHour(hour); worldReady = true; place();
    requestAnimationFrame(function () { root.classList.add("world-on"); });
  });

  var hero = document.getElementById("top"), foot = document.getElementById("foot"), bar = document.querySelector(".bar"), lift = 0;
  // The story's clock: each chapter holds its formation while its words are on
  // screen, and the blocks fly to the next one in the gap between two chapters.
  var chapters = Array.prototype.slice.call(document.querySelectorAll("[data-chapter]")), centers = [], rail = Array.prototype.slice.call(document.querySelectorAll("#rail li")), tale = document.getElementById("what");
  function measure() { centers = chapters.map(function (c) { var r = c.getBoundingClientRect(); return r.top + scrollY + Math.min(r.height, innerHeight) / 2; }); }
  function storyAt(v) {
    if (!centers.length) return 0;
    if (v <= centers[0]) return 0;
    for (var i = 0; i < centers.length - 1; i++) {
      if (v < centers[i + 1]) { var fr = (v - centers[i]) / (centers[i + 1] - centers[i]); return i + smooth(0.3, 0.8, fr); }
    }
    return centers.length - 1;
  }
  addEventListener("load", measure); addEventListener("resize", measure);
  // Each chapter's words rise in as it arrives, a line after the line before.
  root.classList.add("reveal");
  var seen = new IntersectionObserver(function (es) { es.forEach(function (e) { e.target.classList.toggle("in", e.isIntersecting); }); }, { threshold: 0.3 });
  document.querySelectorAll(".chap").forEach(function (c) { seen.observe(c); });
  function place() {
    if (!centers.length) measure();
    var y = window.scrollY, vh = innerHeight, heroH = hero.offsetHeight, footTop = foot.offsetTop;
    var up = smooth(heroH * 0.04, heroH * 0.62, y), down = smooth(footTop - vh * 0.95, footTop - vh * 0.1, y);
    lift = up * (1 - down);
    var view = y > (heroH + footTop - vh) / 2 ? 1 : 0;
    if (worldReady) {
      world.setView(view);
      world.setStory(storyAt(y + vh * 0.5));
      if (still) { world.setLift(0); veil.style.opacity = String(lift); }
      else { world.setLift(lift); veil.style.opacity = "0"; }
    }
    var atFoot = y > footTop - vh * 0.35;
    bar.classList.toggle("over", y > 40 && !atFoot);
    bar.classList.toggle("atfoot", atFoot);
    // the rail: which chapter you are in, while you are in the story
    var tr = tale.getBoundingClientRect(), inTale = tr.top < vh * 0.5 && tr.bottom > vh * 0.5, st = Math.round(storyAt(y + vh * 0.5));
    rail[0] && rail[0].parentNode.classList.toggle("on", inTale);
    rail.forEach(function (d, i) { d.classList.toggle("on", i === st); });
  }
  addEventListener("scroll", place, { passive: true });
  addEventListener("resize", place);
  // Tap the cloud: it whirls apart and gathers itself again.
  document.addEventListener("click", function (e) {
    if (!world.ok || lift > 0.3 || e.target.closest("a,button,input,label,summary,details,form,dialog,.bar")) return;
    world.scatter();
  });

  /* ---------- Try it ---------- */
  /* Your own week, sorted by Saekhi's own reader (the core, compiled to run in
     the browser: public/brain/, the extension's build). Each thing goes to the
     day it names in the next five days; a thing that names no day, or a later
     one, waits beside the week and is never placed on a guess. Nothing typed
     leaves the page. */
  var brain = null;
  function loadBrain() {
    if (brain) return brain;
    var src = ["", "brain", "brain.js"].join("/");
    brain = import(/* @vite-ignore */ src).then(function (m) { return m.default({ module_or_path: "/brain/brain_bg.wasm" }).then(function () { return m; }); });
    return brain;
  }
  var dform = document.getElementById("dform"), din = document.getElementById("din"), dweek = document.getElementById("dweek"), dnote = document.getElementById("dnote");
  function esc2(x) { return String(x).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"/g, "&quot;"); }
  function sortDemo() {
    var parts = din.value.split(/[,\n;]+/).map(function (x) { return x.trim(); }).filter(Boolean).slice(0, 12);
    if (!parts.length) { dnote.textContent = "Type a few things, separated by commas."; return; }
    var btn = dform.querySelector("button"); btn.disabled = true; dweek.classList.add("busy");
    loadBrain().then(function (m) {
      var now = new Date(), start = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime(), off = -now.getTimezoneOffset();
      var days = [0, 1, 2, 3, 4].map(function (k) { var d = new Date(start + k * 86400000 + 3600000); return { name: k === 0 ? "Today" : k === 1 ? "Tomorrow" : d.toLocaleDateString([], { weekday: "long" }), date: d.toLocaleDateString([], { day: "numeric", month: "short" }), items: [] }; });
      var aside = [], list = [];
      parts.forEach(function (text) {
        var r = null; try { r = JSON.parse(m.intentionRead(text, now.getTime(), off)); } catch (err) { r = null; }
        var when = r && (r.planned_ms || r.due_ms), title = r && r.title ? r.title : text, k = -1;
        if (when) { k = Math.floor((when - start) / 86400000); if (k < 0 || k > 4) k = -1; }
        var it = { title: title, heard: r && r.said, when: when, allDay: r && r.all_day, due: r && r.deadline };
        if (k >= 0) days[k].items.push(it); else aside.push(it);
        list.push([title, k]);
      });
      days.forEach(function (d) { d.items.sort(function (x, y) { return (x.allDay ? 0 : x.when) - (y.allDay ? 0 : y.when); }); });
      var n = 0;
      function card(it) {
        var t = it.due ? '<span class="tag due">Due</span>' : it.allDay ? '<span class="tag">All day</span>' : '<span class="tm">' + new Date(it.when).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" }) + "</span>";
        return '<li style="--d:' + (n++ * 70) + 'ms">' + (it.when ? t : "") + '<b>' + esc2(it.title) + "</b>" + (it.heard ? '<small>heard \u201c' + esc2(it.heard) + "\u201d</small>" : "") + "</li>";
      }
      dweek.innerHTML = '<div class="dcols">' + days.map(function (d) {
        return '<div class="dcol' + (d.items.length ? "" : " empty") + '"><h4>' + d.name + "<span>" + d.date + "</span></h4><ul>" + d.items.map(card).join("") + "</ul></div>";
      }).join("") + "</div>" + (aside.length ? '<div class="daside"><h4>No day said</h4><ul>' + aside.map(card).join("") + "</ul></div>" : "");
      var placed = list.length - aside.length;
      dnote.textContent = placed + " of " + list.length + " placed in your next five days" + (aside.length ? "; " + aside.length + " kept to one side, because " + (aside.length > 1 ? "they name" : "it names") + " no day Saekhi can place." : ".");
    }).catch(function () { dnote.textContent = "Saekhi's engine didn't load. Try again in a moment."; })
      .then(function () { btn.disabled = false; dweek.classList.remove("busy"); });
  }
  dform.addEventListener("submit", function (e) { e.preventDefault(); sortDemo(); });
  document.querySelectorAll("#dchips button").forEach(function (b) {
    b.addEventListener("click", function () { din.value = (din.value.trim() ? din.value.trim().replace(/,\s*$/, "") + ", " : "") + b.textContent; b.disabled = true; sortDemo(); });
  });
  // the sample runs by itself the first time the demo comes near the screen
  new IntersectionObserver(function (es, ob) { if (es[0].isIntersecting) { ob.disconnect(); sortDemo(); } }, { rootMargin: "300px 0px" }).observe(document.getElementById("try"));

  /* ---------- Whose page it is ---------- */
  var chip = document.getElementById("whoChip"), menu = document.getElementById("whoMenu"), toastEl = document.getElementById("toast"), toastTimer = 0;
  var NAMES = { general: "Everyone", student: "College student", engineer: "Engineer", manager: "Manager" };
  var TOLD = { general: "This page is about everyone again", student: "This page is now a college student's", engineer: "This page is now an engineer's", manager: "This page is now a manager's" };
  function toast(text) { toastEl.textContent = text; toastEl.classList.add("on"); clearTimeout(toastTimer); toastTimer = setTimeout(function () { toastEl.classList.remove("on"); }, 2400); }
  function setHTML(id, html) { document.getElementById(id).innerHTML = html; }
  function apply(key, fromTap) {
    var close = CLOSE[key] || CLOSE.general;
    root.setAttribute("data-who", key);
    setHTML("closeLine", close[0] + "<br>" + close[1]);
    document.getElementById("whoName").textContent = NAMES[key] || NAMES.general;
    menu.querySelectorAll("button").forEach(function (b) { b.setAttribute("aria-pressed", b.dataset.who === key ? "true" : "false"); });
    if (fromTap) { try { localStorage.setItem("saekhi-who", key); } catch (e) {} }
    place();
  }
  function openMenu(open) {
    menu.hidden = !open; chip.setAttribute("aria-expanded", open ? "true" : "false");
    if (open) (menu.querySelector('[aria-pressed="true"]') || menu.querySelector("button")).focus();
  }
  chip.addEventListener("click", function (e) { e.stopPropagation(); openMenu(menu.hidden); });
  menu.querySelectorAll("button").forEach(function (b) {
    b.addEventListener("click", function () {
      var changed = root.getAttribute("data-who") !== b.dataset.who;
      apply(b.dataset.who, true); openMenu(false); chip.focus();
      if (changed) toast(TOLD[b.dataset.who]);
    });
  });
  document.addEventListener("click", function (e) { if (!menu.hidden && !menu.contains(e.target)) openMenu(false); });
  document.addEventListener("keydown", function (e) { if (e.key === "Escape" && !menu.hidden) { openMenu(false); chip.focus(); } });

  /* Every join button opens the form where you are; without a dialog, it is a link to the form at the end. */
  var sheet = document.getElementById("sheet"), lenis = null;
  function openSheet(e) {
    if (!sheet || typeof sheet.showModal !== "function") return;
    e.preventDefault(); e.stopImmediatePropagation();
    sheet.showModal(); if (lenis) lenis.stop();
    setTimeout(function () { sheet.querySelector('input[type="email"]').focus(); }, 60);
  }
  document.querySelectorAll('a[href="#join"]').forEach(function (a) { a.addEventListener("click", openSheet); });
  if (sheet) {
    document.getElementById("sheetClose").addEventListener("click", function () { sheet.close(); });
    sheet.addEventListener("click", function (e) { if (e.target === sheet) sheet.close(); });
    sheet.addEventListener("close", function () { if (lenis) lenis.start(); });
  }

  /* Everything that works, in its groups, from src/content/home.ts - the one inventory the guide reads too. */
  document.querySelectorAll("[data-px]").forEach(function (el) { el.innerHTML = pixelSVG(el.getAttribute("data-px")); });
  var allCount = document.getElementById("allCount"); if (allCount) allCount.textContent = EVERYTHING_COUNT;
  (function () {
    function esc(x) { return String(x).replace(/&/g, "&amp;").replace(/</g, "&lt;"); }
    var words = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"];
    document.getElementById("groupCount").textContent = words[EVERYTHING.length] || String(EVERYTHING.length);
    document.getElementById("groups").innerHTML = EVERYTHING.map(function (g) {
      return '<a class="grp" href="/guide#' + esc(g.id) + '"><span class="px">' + pixelSVG(GROUP_PIXEL[g.id] || "catch") + "</span><b>" + g.items.length + "</b><span>" + esc(g.title) + "</span><small>" + esc(g.what) + "</small></a>";
    }).join("");
  })();

  var start = "general";
  try { var saved = localStorage.getItem("saekhi-who"); if (saved && CLOSE[saved]) start = saved; } catch (e) {}
  apply(start, false);

  // Smooth scrolling, the same feel as before; in-page links glide.
  if (!still) {
    lenis = new Lenis({ lerp: 0.09 });
    lenis.on("scroll", place);
    (function raf(time) { lenis.raf(time); requestAnimationFrame(raf); })(performance.now());
    document.querySelectorAll('a[href^="#"]:not([href="#join"])').forEach(function (a) { a.addEventListener("click", function (e) { var id = a.getAttribute("href"); if (id.length > 1) { e.preventDefault(); lenis.scrollTo(id === "#top" ? 0 : id, { offset: -10 }); } }); });
  }
  place();
})();


/* The waitlist: the same contract as src/lib/waitlist.ts. Without scripts the
   form posts as a plain form and the page comes back with ?waitlist=... */
(function () {
  var store = { android: "the Play Store", iphone: "the App Store" };
  var main = document.getElementById("wl");
  function sayIn(form, text, kind) { var note = form.querySelector(".note"); note.textContent = text; note.className = "note" + (kind ? " " + kind : ""); }
  var say = function (text, kind) { if (main) sayIn(main, text, kind); };
  var back = new URLSearchParams(location.search).get("waitlist");
  if (back) {
    var n = Number(back);
    if (Number.isInteger(n) && n > 0) say("You're on the list, #" + n + ". We'll write once, when Saekhi is out.", "ok");
    else if (back === "email") say("That email doesn't look right. Try again?", "err");
    else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
  }
  document.querySelectorAll("form.wl").forEach(function (form) {
  var say = function (text, kind) { sayIn(form, text, kind); };
  form.addEventListener("submit", async function (e) {
    e.preventDefault();
    var btn = form.querySelector("button");
    var email = form.email.value.trim();
    var platform = form.querySelector('input[name="platform"]:checked').value;
    var beta = platform === "android" && form.beta.checked;
    if (form.website.value) return;
    btn.disabled = true; say("Adding you…");
    try {
      var r = await fetch("/api/waitlist", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email: email, platform: platform, beta: beta }) });
      var b = await r.json().catch(function () { return null; });
      if (b && b.ok) say((b.already ? "You're already on the list" : "You're on the list") + (b.position ? ", #" + b.position : "") + ". We'll write once, on the day Saekhi is in " + store[platform] + "." + (beta ? " Your beta invite comes sooner." : ""), "ok");
      else if (b && b.error === "email") say("That email doesn't look right. Try again?", "err");
      else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
    } catch (err) {
      say("You seem to be offline. Try again in a moment.", "err");
    }
    btn.disabled = false;
  });
  });
})();
