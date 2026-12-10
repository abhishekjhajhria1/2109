// The waitlist form, for the pages that are plain HTML with a little script:
// the home page (src/entries/home.ts) and the film on hold at /film
// (src/entries/film.js). One way to join, so the two cannot drift apart.
//
// The same contract as src/lib/waitlist.ts: only an email (ADR-0188), and a
// field named "website" that a person never sees and a bot fills in. Without
// scripts the form posts as a plain form and the page comes back with
// ?waitlist=<position>, ?waitlist=email or ?waitlist=<anything else>.

/**
 * Take over a waitlist <form>: it needs input[name=email], input[name=website], a button and a .note. When
 * the list says yes the form gets data-done, which ticks the home's "Join Saekhi's waitlist" row - only
 * then, never on the click.
 */
export function startWaitlist(form) {
  if (!form) return;
  const note = form.querySelector(".note");
  const say = (text, kind) => {
    note.textContent = text;
    note.className = "note" + (kind ? " " + kind : "");
  };
  const back = new URLSearchParams(location.search).get("waitlist");
  if (back) {
    const n = Number(back);
    if (Number.isInteger(n) && n > 0) {
      say(`You're on the list, #${n}. We'll write once, when Saekhi is out.`, "ok");
      form.dataset.done = "";
    }
    else if (back === "email") say("That email doesn't look right. Try again?", "err");
    else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
  }
  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    if (form.website.value) return;
    const btn = form.querySelector("button");
    const email = form.email.value.trim();
    btn.disabled = true;
    say("Adding you…");
    try {
      const r = await fetch("/api/waitlist", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email }) });
      const b = await r.json().catch(() => null);
      if (b && b.ok) {
        form.dataset.done = "";
        say(`${b.already ? "You're already on the list" : "You're on the list"}${b.position ? `, #${b.position}` : ""}. We'll write once, on the day Saekhi is in the Play Store and the App Store.`, "ok");
      } else if (b && b.error === "email") say("That email doesn't look right. Try again?", "err");
      else say("The list couldn't be reached. Write to hello@saekhi.com and we'll add you.", "err");
    } catch {
      say("You seem to be offline. Try again in a moment.", "err");
    }
    btn.disabled = false;
  });
}
