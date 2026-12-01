// saekhi.com's home page behaviour (see src/cinema/cinema.css for what the page is).
// The libraries come from npm and are bundled; the page logic is the prototype's.
import gsap from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import Lenis from "lenis";
import "@fontsource-variable/inter-tight";
import "../cinema/cinema.css";
import { initDaylight } from "../cinema/daylight.js";
import { EVERYTHING_COUNT } from "../content/home";

window.gsap = gsap;
window.ScrollTrigger = ScrollTrigger;
window.Lenis = Lenis;
(function () {
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var root = document.documentElement;
  root.setAttribute("data-who", "general");

  /* The day's things on the blocks, one column a day (0 = Mon ... 4 = Fri). */
  var TAGS = {
    general: [["Stand-up 9:30", 0], ["Call Riya", 0], ["Reply to Arjun", 1], ["Review moved", 1], ["Invoice 4471", 2], ["Vendor review?", 2], ["Gym 7 am", 3], ["Numbers by EOD", 3], ["Dentist", 4], ["Form due Fri", 4], ["Deck at 6", 4], ["Read: Raft", 2]],
    student: [["Lab record", 0], ["Assignment 3", 0], ["Club meeting", 1], ["Call home", 1], ["Attendance 74%", 1], ["Placement drive", 2], ["Hostel fee", 2], ["Mid-sem", 3], ["Project review", 3], ["Viva", 4], ["Internship form", 4], ["Mess bill", 4]],
    engineer: [["Stand-up", 0], ["PR review", 0], ["Release plan", 1], ["On-call", 1], ["Reply to Dev", 1], ["Migration?", 2], ["1:1", 2], ["Design doc", 3], ["Incident review", 3], ["Read: Raft", 3], ["Ticket 2231", 4], ["Deploy", 4]],
    manager: [["Morning brief", 0], ["Hiring sync", 0], ["Budget review", 1], ["1:1 with Arjun", 1], ["Approve leave", 1], ["Vendor call", 2], ["Team offsite?", 2], ["Reply to Finance", 2], ["Follow-ups", 3], ["Board notes", 3], ["QBR deck", 4], ["Roadmap review", 4]]
  };
  /* What changes with the role: the problems label, the four problems, the blocks' labels and the close. */
  var PERSONAS = {
    general: {
      solveLabel: "The problems, and what Saekhi does",
      solve: [
        ["Things arrive in a dozen apps", "It catches.", "Share from any app, keep a screenshot, say it out loud. Dates, links and numbers are pulled out for you.", ["A notice photo in the class group", "A release plan screenshot", "A budget date in an email"]],
        ["A list isn't a day", "It plans.", "Today around your classes or your calendar's busy hours, with one thing to do next and the reason why.", ["Study around lectures and labs", "PR reviews between meetings", "The deck before the QBR"]],
        ["The day goes sideways", "It keeps up.", "Reminders ring when you said. While you're busy, the people you pick hear when you're free. What can wait, waits.", ["Five messages during lab", "Pinged mid-incident", "Three people waiting on a reply"]],
        ["No time to get better", "It grows you.", "Roadmaps for your field, and what you learn comes back just before you'd forget it.", ["SDE-1 and CAT Quant", "System design and Rust", "Product management and the Ledger"]]]
    },
    student: {
      solveLabel: "A college student's problems, and what Saekhi does",
      solve: [
        ["Notices arrive as photos in the class group", "Your semester, from a photo.", "A photo of the timetable or a notice becomes your classes, rooms and dates, each one tap from a reminder."],
        ["Attendance slips toward 75%", "Attendance, kept for you.", "After each class, I was there or Missed it in one tap. Ask “Can I miss Physics?” and Saekhi tells you what your attendance can take."],
        ["Mid-sems, assignments and placements in one month", "Study time that fits.", "Study blocks placed around classes and labs, and Study mode keeps the phone quiet until the block ends."],
        ["You learn it for the exam, and it's gone by placements", "It stays learned.", "What you learn comes back just before you'd forget it, on roadmaps for SDE-1, DSA patterns, CAT and more."]]
    },
    engineer: {
      solveLabel: "An engineer's problems, and what Saekhi does",
      solve: [
        ["Context switching, all day", "One place for what lands.", "Share anything from any app. Dates, links and numbers come out of screenshots and PDFs, one tap from a reminder."],
        ["Pinged while you're in a review", "It speaks for you.", "The people you pick hear when you're free, once. Afterwards: who wrote, and about what."],
        ["Another ticket, another yes", "See the cost first.", "“What if I take the migration?” Your week planned twice, before you agree."],
        ["A new stack every quarter", "Keep up without cramming.", "Roadmaps from system design to Rust, recall before you forget, and a browser extension to save what you read at your desk."]]
    },
    manager: {
      solveLabel: "A manager's problems, and what Saekhi does",
      solve: [
        ["Back-to-back from nine to six", "The day, in one look.", "A morning brief at the time you choose: what's due, what's waiting on you, and the one thing to do first."],
        ["Everyone needs an answer now", "Replies, handled.", "Busy replies while you're in a room, and a draft or an event from one line: “schedule coffee with Max at 4”."],
        ["More asks than hours", "Say yes on purpose.", "What if weighs every new commitment. What can wait says what can move, and never touches what's due today."],
        ["“Where did I note that?”", "Your notes, answered.", "Ask what you kept and see where each answer came from. A Sunday look back shows where the week went."]]
    }
  };

  var CLOSE = {
    general: ["Less on your mind.", "More in it."],
    student: ["Less chasing.", "More learning."],
    engineer: ["Less switching.", "More building."],
    manager: ["Fewer loose ends.", "More leading."]
  };

  /* Headline letters */
  function splitLetters(root) {
    root.querySelectorAll(".split").forEach(function (el) {
      el.innerHTML = el.textContent.split(" ").map(function (word) {
        return '<span class="wd">' + word.split("").map(function (c) { return '<span class="ch">' + c + "</span>"; }).join("") + "</span>";
      }).join(" ");
    });
  }
  var headline = document.getElementById("headline");
  splitLetters(headline);

  /* ---------- The world: the day's blocks lie in the grass, then rise into a cloud ---------- */
  function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
  // The 3D world arrives in its own file, after the words and buttons already work.
  var lastLift = 0, lastHour = null, stub = { setLift: function (p) { lastLift = p; }, setHour: function (h) { lastHour = h; }, scatter: function () {}, setTags: function () {}, sortWeek: function () {} };
  var land = stub, land2 = stub, lastTags = null;
  initDaylight(function (hour) { land.setHour(hour); land2.setHour(hour); });
  import("../cinema/world.js").then(function (m) {
    land = m.createWorld(document.getElementById("land"), { lift: lastLift, tagLayer: document.getElementById("tags1") });
    land2 = m.createWorld(document.getElementById("land2"), { lift: 1, fixed: true, cloudY: 1.55, lookSmall: 3.6, cloudYSmall: 2.2, tagLayer: document.getElementById("tags2") });
    if (lastHour != null) { land.setHour(lastHour); land2.setHour(lastHour); }
    if (lastTags) land.setTags(lastTags);
    land.setLift(lastLift);
  });

  // Three beats: the day in the grass and then in a storm; Saekhi sorts it into a week; Saekhi carries it.
  var skipBtn = document.getElementById("skip"), headA = document.getElementById("headA"), headM = document.getElementById("headM"), headB = document.getElementById("headB");
  var pinEl = document.querySelector(".storm .pin"), atEnd = false, factsEl = document.getElementById("facts");
  function beat(el, inAt, outAt, p) {
    var i = smooth(inAt, inAt + 0.08, p), o = outAt == null ? 0 : smooth(outAt, outAt + 0.08, p), v = i * (1 - o);
    el.style.opacity = String(v); el.style.transform = "translateY(" + ((1 - i) * 30 - o * 30) + "px)";
    return v;
  }
  function storyAt(p) {
    var lift = Math.min(1, p / 0.92);
    land.setLift(lift);
    var a = 1 - smooth(0.08, 0.16, lift);
    headA.style.opacity = String(a); headA.style.transform = "translateY(" + (-(1 - a) * 30) + "px)";
    factsEl.style.opacity = String(a); factsEl.style.pointerEvents = a > 0.5 ? "auto" : "none";
    headA.style.pointerEvents = a > 0.5 ? "auto" : "none";
    beat(headM, 0.26, 0.6, lift);
    var b = beat(headB, 0.76, null, lift);
    headB.style.pointerEvents = b > 0.5 ? "auto" : "none";
    skipBtn.style.visibility = p > 0.6 ? "hidden" : "visible";
    atEnd = lift > 0.97; pinEl.classList.toggle("tappable", atEnd);
  }
  // Tap the floating cloud: it scatters, and Saekhi puts it back together.
  pinEl.addEventListener("click", function (e) { if (atEnd && !e.target.closest("a,button")) land.scatter && land.scatter(); });
  document.getElementById("foot").addEventListener("click", function (e) { if (!e.target.closest("a,button,form")) land2.scatter && land2.scatter(); });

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
  /* Try it: the reader's own words, read by the core's intentionRead and laid
     into their next five days. A thing that names no day, or a later one,
     stays to one side - never placed on a guess. Nothing leaves the page. */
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
      land2.sortWeek && land2.sortWeek(list);
    }).catch(function () { dnote.textContent = "Saekhi's engine didn't load. Try again in a moment."; })
      .then(function () { btn.disabled = false; dweek.classList.remove("busy"); });
  }
  dform.addEventListener("submit", function (e) { e.preventDefault(); sortDemo(); });
  document.querySelectorAll("#dchips button").forEach(function (b) {
    b.addEventListener("click", function () { din.value = (din.value.trim() ? din.value.trim().replace(/,\s*$/, "") + ", " : "") + b.textContent; b.disabled = true; sortDemo(); });
  });
  // the sample runs by itself the first time the demo comes near the screen
  new IntersectionObserver(function (es, ob) { if (es[0].isIntersecting) { ob.disconnect(); sortDemo(); } }, { rootMargin: "300px 0px" }).observe(document.getElementById("try"));

  /* Apply a persona: the blocks' labels, the four problems, the close and the accent */
  var chip = document.getElementById("whoChip"), menu = document.getElementById("whoMenu"), toastEl = document.getElementById("toast"), toastTimer = 0;
  var NAMES = { general: "Everyone", student: "College student", engineer: "Engineer", manager: "Manager" };
  var TOLD = { general: "This page is about everyone again", student: "This page is now a college student's", engineer: "This page is now an engineer's", manager: "This page is now a manager's" };
  function toast(text) { toastEl.textContent = text; toastEl.classList.add("on"); clearTimeout(toastTimer); toastTimer = setTimeout(function () { toastEl.classList.remove("on"); }, 2400); }
  function setHTML(id, html) { document.getElementById(id).innerHTML = html; }
  function apply(key, fromTap) {
    var v = PERSONAS[key] || PERSONAS.general, close = CLOSE[key] || CLOSE.general;
    root.setAttribute("data-who", key);
    lastTags = TAGS[key] || TAGS.general; land.setTags(lastTags);
    setHTML("closeLine", close[0] + "<br><span>" + close[1] + "</span>");
    setHTML("solveLabel", v.solveLabel);
    setHTML("sgrid", v.solve.map(function (s) { return '<article class="scard"><span class="shine"></span><p class="prob">' + s[0] + "</p><h3>" + s[1] + '</h3><p class="ans">' + s[2] + "</p>" + (s[3] ? '<div class="ex">' + s[3].map(function (e) { return "<span>" + e + "</span>"; }).join("") + "</div>" : "") + "</article>"; }).join(""));
    bindCards();
    document.getElementById("whoName").textContent = NAMES[key] || NAMES.general;
    menu.querySelectorAll("button").forEach(function (b) { b.setAttribute("aria-pressed", b.dataset.who === key ? "true" : "false"); });
    if (fromTap) { try { localStorage.setItem("saekhi-who", key); } catch (e) {} }
    if (window.ScrollTrigger) ScrollTrigger.refresh();
  }
  function bindCards() {
    document.querySelectorAll(".scard").forEach(function (c) {
      c.addEventListener("pointermove", function (e) {
        var r = c.getBoundingClientRect(), x = (e.clientX - r.left) / r.width, y = (e.clientY - r.top) / r.height;
        c.style.transform = "rotateY(" + ((x - .5) * 8) + "deg) rotateX(" + ((.5 - y) * 8) + "deg)";
        c.style.setProperty("--mx", x * 100 + "%"); c.style.setProperty("--my", y * 100 + "%");
      });
      c.addEventListener("pointerleave", function () { c.style.transform = ""; });
    });
  }
  /* Switch whose page it is from anywhere, without losing your place. */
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
  var sheet = document.getElementById("sheet");
  function openSheet(e) {
    if (!sheet || typeof sheet.showModal !== "function") return;
    e.preventDefault(); e.stopImmediatePropagation();
    sheet.showModal(); if (window.lenisRef) window.lenisRef.stop();
    setTimeout(function () { sheet.querySelector('input[type="email"]').focus(); }, 60);
  }
  document.querySelectorAll('a[href="#join"]').forEach(function (a) { a.addEventListener("click", openSheet); });
  if (sheet) {
    document.getElementById("sheetClose").addEventListener("click", function () { sheet.close(); });
    sheet.addEventListener("click", function (e) { if (e.target === sheet) sheet.close(); });
    sheet.addEventListener("close", function () { if (window.lenisRef) window.lenisRef.start(); });
  }

  /* Skip the opening: straight to the moment Saekhi has carried it. */
  document.getElementById("skip").addEventListener("click", function () {
    var s = document.getElementById("storm"), y = s.offsetTop + 0.74 * (s.offsetHeight - innerHeight);
    if (window.lenisRef) window.lenisRef.scrollTo(y, { duration: 1.4 }); else scrollTo({ top: y, behavior: still ? "auto" : "smooth" });
  });
  var progEl = document.getElementById("prog");
  function progress() { var h = document.documentElement.scrollHeight - innerHeight; progEl.style.transform = "scaleX(" + (h > 0 ? Math.min(1, scrollY / h) : 0) + ")"; }
  addEventListener("scroll", progress, { passive: true }); progress();
  /* The visitor's own time, read from the browser's clock only. */
  function hm(d) { return d.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" }); }
  function tick() { var d = new Date(); document.getElementById("kicker").textContent = d.toLocaleDateString([], { weekday: "long" }) + ", " + hm(d); }
  tick(); setInterval(tick, 20000);
  /* The count of what works, from src/content/home.ts, the one inventory the guide reads too. */
  ["allCount", "factCount"].forEach(function (id) { var el = document.getElementById(id); if (el) el.textContent = EVERYTHING_COUNT; });

  var start = "general";
  try { var saved = localStorage.getItem("saekhi-who"); if (saved && PERSONAS[saved]) start = saved; } catch (e) {}
  apply(start, false);
  storyAt(0);

  if (!window.gsap || !window.ScrollTrigger) {
    addEventListener("scroll", function () { var r = document.getElementById("storm").getBoundingClientRect(); storyAt(Math.min(1, Math.max(0, -r.top / (r.height - innerHeight)))); }, { passive: true });
    return;
  }
  gsap.registerPlugin(ScrollTrigger);

  if (window.Lenis && !still) {
    var lenis = new Lenis({ lerp: 0.085 }); window.lenisRef = lenis;
    lenis.on("scroll", ScrollTrigger.update);
    gsap.ticker.add(function (time) { lenis.raf(time * 1000); });
    gsap.ticker.lagSmoothing(0);
    document.querySelectorAll('a[href^="#"]:not([href="#join"])').forEach(function (a) { a.addEventListener("click", function (e) { var id = a.getAttribute("href"); if (id.length > 1) { e.preventDefault(); lenis.scrollTo(id); } }); });
  }

  if (!still) gsap.from("#headline .ch", { yPercent: 100, opacity: 0, duration: 1.1, ease: "expo.out", stagger: 0.018, delay: 0.1 });
  ScrollTrigger.create({ trigger: "#storm", start: "top top", end: "bottom bottom", scrub: true, onUpdate: function (s) { storyAt(s.progress); } });

  /* The bar: over the sky at the top and the foot, a soft ground in between. */
  var barEl = document.querySelector(".bar");
  var stormEl = document.getElementById("storm"), footEl = document.getElementById("foot");
  function barOverSky() {
    var stormEnd = stormEl.getBoundingClientRect().bottom, footTop = footEl.getBoundingClientRect().top;
    var overSky = stormEnd > 60, atFoot = footTop < 60;
    barEl.classList.toggle("sky", overSky || atFoot);
    barEl.classList.toggle("atfoot", atFoot);
    barEl.classList.toggle("solid", !overSky && !atFoot);
  }
  addEventListener("scroll", barOverSky, { passive: true }); barOverSky();

  gsap.from("#sgrid", { y: 50, opacity: 0, duration: 1, ease: "expo.out", scrollTrigger: { trigger: "#sgrid", start: "top 85%" } });

  gsap.from(".close h2", { yPercent: 20, opacity: 0, duration: 1.2, ease: "expo.out", scrollTrigger: { trigger: ".close", start: "top 75%" } });
  var mg = document.getElementById("magnet");
  mg.addEventListener("pointermove", function (e) { var r = mg.getBoundingClientRect(); mg.style.transform = "translate(" + ((e.clientX - r.left - r.width / 2) * .2) + "px," + ((e.clientY - r.top - r.height / 2) * .3) + "px)"; });
  mg.addEventListener("pointerleave", function () { mg.style.transform = ""; });
  addEventListener("load", function () { ScrollTrigger.refresh(); });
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
