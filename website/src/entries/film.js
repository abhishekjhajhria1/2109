// saekhi.com's home page: the scroll film, whose day it follows, the waitlist.
// The film itself is src/film/player.js; the words are src/content/film.ts.
import "@fontsource-variable/geist";
import "@fontsource-variable/newsreader/opsz.css";
import "../film/film.css";
import Lenis from "lenis";
import { startFilm } from "../film/player.js";
import { startTomorrow } from "../film/tomorrow.js";
import { FILM, ILLUSTRATIONS } from "../content/film";
import { EVERYTHING_COUNT } from "../content/home";

const root = document.documentElement;
const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];

// ------------------------------------------------------------------ whose day
// The site picks for the visitor and leans to students (dec-site-no-chooser,
// 4 Dec 2026): a student's day, unless /api/story (story.js) sees a company's
// own network. Nothing is asked and nothing is stored.
let who = "student";

function words() { return FILM[who]; }
function apply() {
  const w = words();
  for (const el of $$("[data-w]")) {
    const path = el.getAttribute("data-w");
    const text = path === "illustrations" ? ILLUSTRATIONS : path.split(".").reduce((o, k) => (o ? o[k] : undefined), w);
    if (typeof text === "string" && el.textContent !== text) el.textContent = text;
  }
  film?.refresh();
}

fetch("/api/story", { cache: "no-store" })
  .then((r) => (r.ok ? r.json() : null))
  .then((b) => { if (b && b.who === "work" && who !== "work") { who = "work"; apply(); } })
  .catch(() => {});

// ------------------------------------------------------------------ the film
const bar = $("#bar"), filmEl = $("#film"), note = $("#noteIll"), cue = $("#cue"), rail = $("#rail");
let film = null;
if (root.classList.contains("film-on")) {
  film = startFilm({
    section: filmEl,
    canvas: $("#screen"),
    veil: $("#dip"),
    cardsLayer: $("#cards"),
    placesLayer: $("#places"),
    beats: Object.fromEntries($$(".film .beat").map((el) => [el.dataset.beat, el])),
    rail,
    hold: $("#hold"),
    without: $("#without"),
    words,
    places: () => words().places,
    onBeat(pos) {
      // the illustrations line stands beside the named cards, while they are on screen
      note.classList.toggle("on", ["a1", "c1", "f1", "l1"].includes(pos.part));
      cue.style.opacity = pos.p > 0.04 ? "0" : "1";
    },
  });
  // the visitor's own hour on the rail: the last chapter whose hour has come (their clock; nothing is sent)
  const HOURS = { m1: 0, a1: 485, c1: 760, f1: 795, l1: 900, n1: 1410 };
  const d = new Date(), m = d.getHours() * 60 + d.getMinutes();
  let here = "m1";
  for (const [part, at] of Object.entries(HOURS)) if (m >= at) here = part;
  const a = rail?.querySelector(`[data-part="${here}"]`);
  if (a) { const n = document.createElement("em"); n.className = "now"; n.textContent = "now"; a.appendChild(n); a.setAttribute("aria-label", `${a.textContent.replace("now", "").trim()}, your hour now`); }
  // a jump to any hour of the day
  for (const el of $$("[data-part]", rail)) {
    el.addEventListener("click", (e) => {
      e.preventDefault();
      const y = film.jump(el.dataset.part);
      if (lenis) lenis.scrollTo(y, { duration: 1.4 });
      else scrollTo({ top: y, behavior: "smooth" });
    });
  }
}
apply();
startTomorrow($("#tomorrow"));

// the header turns solid once the film is behind the visitor
function header() {
  const end = film ? filmEl.offsetTop + filmEl.offsetHeight - innerHeight : innerHeight * 0.85;
  bar.classList.toggle("solid", scrollY > end - 8);
}
addEventListener("scroll", header, { passive: true });
header();

// smooth wheel scrolling over the film on a desktop; touch keeps the phone's own scrolling
let lenis = null;
if (film && matchMedia("(pointer: fine)").matches) {
  lenis = new Lenis({ lerp: 0.1, smoothWheel: true });
  const loop = (t) => { lenis.raf(t); requestAnimationFrame(loop); };
  requestAnimationFrame(loop);
}
for (const a of $$('a[href^="#"]:not([data-part])')) {
  a.addEventListener("click", (e) => {
    const id = a.getAttribute("href").slice(1);
    const target = id === "top" ? document.body : document.getElementById(id);
    if (!target) return;
    e.preventDefault();
    if (lenis) lenis.scrollTo(id === "top" ? 0 : target, { offset: id === "top" ? 0 : -64, duration: 1.2 });
    else target.scrollIntoView({ behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
    if (id === "join") setTimeout(() => $("#wlEmail")?.focus({ preventScroll: true }), lenis ? 1250 : 600);
    history.replaceState(null, "", id === "top" ? location.pathname : `#${id}`);
  });
}

// ------------------------------------------------------------------ what the beta does, counted from EVERYTHING (home.ts)
const count = $("#count");
if (count) count.textContent = String(EVERYTHING_COUNT);

// ------------------------------------------------------------------ the waitlist
// The same contract as src/lib/waitlist.ts: only an email (ADR-0188). Without
// scripts the form posts as a plain form and the page comes back with ?waitlist=...
const form = $("#wl");
const say = (text, kind) => { const n = $(".note", form); n.textContent = text; n.className = "note" + (kind ? " " + kind : ""); };
const back = new URLSearchParams(location.search).get("waitlist");
if (back) {
  const n = Number(back);
  if (Number.isInteger(n) && n > 0) say(`You're on the list, #${n}. We'll write once, when Saekhi is out.`, "ok");
  else if (back === "email") say("That email doesn't look right. Try again?", "err");
  else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
}
form.addEventListener("submit", async (e) => {
  e.preventDefault();
  if (form.website.value) return;
  const btn = $("button", form);
  const email = form.email.value.trim();
  btn.disabled = true; say("Adding you…");
  try {
    const r = await fetch("/api/waitlist", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email }) });
    const b = await r.json().catch(() => null);
    if (b && b.ok) say(`${b.already ? "You're already on the list" : "You're on the list"}${b.position ? `, #${b.position}` : ""}. We'll write once, on the day Saekhi is in the Play Store and the App Store.`, "ok");
    else if (b && b.error === "email") say("That email doesn't look right. Try again?", "err");
    else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
  } catch {
    say("You seem to be offline. Try again in a moment.", "err");
  }
  btn.disabled = false;
});
