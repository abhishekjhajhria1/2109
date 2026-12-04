// saekhi.com's home page: the scroll film, whose day it follows, the waitlist.
// The film itself is src/film/player.js; the words are src/content/film.ts.
import "@fontsource-variable/geist";
import "../film/film.css";
import Lenis from "lenis";
import { startFilm } from "../film/player.js";
import { FILM, ILLUSTRATIONS } from "../content/film";
import { EVERYTHING_COUNT } from "../content/home";

const root = document.documentElement;
const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];

// ------------------------------------------------------------------ whose day
// The visitor's own choice is kept in their browser; without one, /api/story
// guesses from the kind of network (story.js) and the guess is not kept.
const KEY = "saekhi-story-who";
const NAME = { student: "For students", work: "For work", everyone: "For everyone" };
let who = root.getAttribute("data-who");
let chose = !!who;
if (!NAME[who]) who = "everyone";

function words() { return FILM[who]; }
function apply() {
  const w = words();
  for (const el of $$("[data-w]")) {
    const path = el.getAttribute("data-w");
    const text = path === "illustrations" ? ILLUSTRATIONS : path.split(".").reduce((o, k) => (o ? o[k] : undefined), w);
    if (typeof text === "string" && el.textContent !== text) el.textContent = text;
  }
  $("#whoName").textContent = NAME[who];
  for (const b of $$("#whoMenu [data-who]")) b.setAttribute("aria-pressed", String(b.dataset.who === who));
  film?.refresh();
}

const chip = $("#whoChip"), menu = $("#whoMenu");
function openMenu(open) {
  menu.hidden = !open;
  chip.setAttribute("aria-expanded", String(open));
  if (open) $("[aria-pressed='true']", menu)?.focus();
}
chip.addEventListener("click", () => openMenu(menu.hidden));
menu.addEventListener("click", (e) => {
  const b = e.target.closest("[data-who]");
  if (!b) return;
  who = b.dataset.who; chose = true;
  try { localStorage.setItem(KEY, who); } catch {}
  apply();
  openMenu(false);
  chip.focus();
});
addEventListener("keydown", (e) => { if (e.key === "Escape" && !menu.hidden) { openMenu(false); chip.focus(); } });
addEventListener("pointerdown", (e) => { if (!menu.hidden && !e.target.closest(".who")) openMenu(false); });

if (!chose) {
  fetch("/api/story", { cache: "no-store" })
    .then((r) => (r.ok ? r.json() : null))
    .then((b) => { if (!chose && b && NAME[b.who] && b.who !== who) { who = b.who; apply(); } })
    .catch(() => {});
}

// ------------------------------------------------------------------ the film
const bar = $("#bar"), filmEl = $("#film"), note = $("#noteIll"), cue = $("#cue");
let film = null;
if (root.classList.contains("film-on")) {
  film = startFilm({
    section: filmEl,
    canvas: $("#screen"),
    white: $("#white"),
    cardsLayer: $("#cards"),
    beats: Object.fromEntries($$(".film .beat").map((el) => [el.dataset.beat, el])),
    words,
    onBeat(pos) {
      // the illustrations line stands beside the named cards, while they are on screen
      note.classList.toggle("on", pos.part === "s1" || pos.part === "s3" || pos.part === "s4");
      cue.style.opacity = pos.p > 0.04 ? "0" : "1";
    },
  });
}
apply();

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
for (const a of $$('a[href^="#"]')) {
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
