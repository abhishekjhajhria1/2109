// "Tomorrow": the real Saekhi core, in the page (dec-site-model-film, 4 Dec 2026; the home's hero since
// dec-site-mix, 10 Dec 2026).
//
// One box asks what is on the visitor's mind tomorrow. Each line they type is read by the same reader the
// app ships - the core compiled to WebAssembly (public/brain/, the extension's build),
// `intentionRead(text, now_ms, utc_offset_minutes)` - and laid in the day at the time it found. A line that
// names no time sits at the end, unplaced: Saekhi never places a thing on a guess.
//
// The list may arrive with lines already in it (li[data-at], the home's three examples, each what the reader
// made of its data-said): they are taken in as tomorrow at that hour, typed lines sort in among them, and
// they are the first to go when the list is full.
//
// The core (about 2 MB) loads only when the field is first focused. Nothing typed leaves the page and nothing
// is stored: no request is made except for the wasm file itself.

const MAX = 5;
let brain = null;
function load() {
  if (brain) return brain;
  // built from parts so the bundler leaves the public file alone (it is served as is, not bundled). The dev
  // server refuses to serve a public file as a module, so in dev it is fetched and imported from a blob.
  const src = ["", "brain", "brain.js"].join("/");
  const mod = import.meta.env.DEV
    ? fetch(src).then((r) => r.text()).then((code) => import(/* @vite-ignore */ URL.createObjectURL(new Blob([code], { type: "text/javascript" }))))
    : import(/* @vite-ignore */ src);
  brain = mod
    .then((m) => m.default({ module_or_path: "/brain/brain_bg.wasm" }).then(() => m))
    .catch((e) => { brain = null; throw e; });
  return brain;
}

const fmtTime = (d) => d.toLocaleTimeString("en-IN", { hour: "numeric", minute: "2-digit", hour12: true }).replace(/\s?([ap])\.?m\.?/i, " $1m").toLowerCase();
// "Tomorrow · 9:00 pm"; a thing for a whole day says only the day, and "due" when it is a deadline
function when(x, now) {
  const d = new Date(x.ms);
  const day0 = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  const days = Math.floor((x.ms - day0) / 86400000);
  const day = days === 0 ? "Today" : days === 1 ? "Tomorrow" : days > 1 && days < 7
    ? d.toLocaleDateString("en-IN", { weekday: "long" }) : d.toLocaleDateString("en-IN", { day: "numeric", month: "short" });
  if (x.allDay) return x.deadline ? `Due ${day.toLowerCase() === "today" || day === "Tomorrow" ? day.toLowerCase() : day}` : day;
  return `${day} · ${fmtTime(d)}`;
}

export function startTomorrow(root) {
  if (!root) return;
  const form = root.querySelector("form");
  const input = root.querySelector("input");
  const list = root.querySelector(".day");
  const live = root.querySelector("[aria-live]");
  const items = []; // {title, ms|null, text, example?}

  const tomorrowAt = (hhmm) => {
    const [h, m] = hhmm.split(":").map(Number);
    const d = new Date();
    d.setDate(d.getDate() + 1);
    d.setHours(h, m, 0, 0);
    return d.getTime();
  };
  for (const li of list.querySelectorAll("li[data-at]")) {
    const b = li.querySelector("b");
    items.push({ title: b ? b.textContent : "", ms: tomorrowAt(li.dataset.at), text: li.dataset.said || "", example: true });
  }

  input.addEventListener("focus", () => { load().catch(() => {}); }, { once: true });
  for (const b of root.querySelectorAll("[data-try]")) {
    b.addEventListener("click", () => { input.value = b.dataset.try; add(); });
  }

  function render() {
    list.textContent = "";
    const placed = items.filter((x) => x.ms != null).sort((a, b) => a.ms - b.ms);
    const open = items.filter((x) => x.ms == null);
    const now = new Date();
    for (const x of [...placed, ...open]) {
      const li = document.createElement("li");
      if (x.ms == null) li.className = "open";
      const dot = document.createElement("i"); dot.setAttribute("aria-hidden", "true");
      const w = document.createElement(x.ms == null ? "span" : "time");
      w.className = "when";
      if (x.ms != null) { w.dateTime = new Date(x.ms).toISOString(); w.textContent = when(x, now); }
      else w.textContent = "No time said";
      const b = document.createElement("b"); b.textContent = x.title;
      li.append(dot, w, b);
      list.appendChild(li);
    }
  }

  async function add() {
    const text = input.value.trim();
    if (!text) return;
    if (items.length >= MAX && !items.some((x) => x.example)) { live.textContent = `That's ${MAX} - enough for one evening.`; return; }
    live.textContent = "Reading…";
    let m;
    try { m = await load(); } catch { live.textContent = "Saekhi's reader didn't load. Try again in a moment."; return; }
    const now = new Date();
    let r = null;
    try { r = JSON.parse(m.intentionRead(text, now.getTime(), -now.getTimezoneOffset())); } catch { r = null; }
    const ms = r && (r.planned_ms || r.due_ms) ? Number(r.planned_ms || r.due_ms) : null;
    const x = { title: (r && r.title) || text, ms, text, allDay: !!(r && r.all_day), deadline: !!(r && r.deadline) };
    if (items.length >= MAX) items.splice(items.findIndex((y) => y.example), 1);
    items.push(x);
    input.value = "";
    render();
    live.textContent = ms != null ? `${x.title}: ${when(x, now)}.` : `${x.title}: no time said, kept at the end.`;
  }

  form.addEventListener("submit", (e) => { e.preventDefault(); add(); });
}
