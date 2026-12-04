import { useEffect, useState } from "react";

/*
 * The waitlist, from the page's side (the worker's side is website/waitlist.js).
 * The count is only ever the real one, read from the list itself. Below
 * SHOW_FROM it is not shown at all - "4 people are waiting" says less than
 * nothing - and the page says what joining gets you instead. Change the
 * number here; it is the only place it lives.
 *
 * 100 since 4 Dec 2026, when the investor note's count of daily users gave way
 * to this one (the owner: "Show it From 100+ and it'll grow if we'll have more
 * waitlist"). The note is the only page that shows it; below 100 it shows no
 * number at all, never "100+".
 */
export const SHOW_FROM = 100;

export type Joined = { ok: true; position: number; count: number; already: boolean };
export type Failed = { ok: false; error: "email" | "not-ready" | "offline" | "failed" | string };

/** When the list cannot be reached, the same thing goes by email instead. */
export function joinByMail(email: string) {
  const body = `Please add me to the Saekhi waitlist.\n\nEmail: ${email}\n`;
  return `mailto:hello@saekhi.com?subject=${encodeURIComponent("Saekhi waitlist")}&body=${encodeURIComponent(body)}`;
}

/** Join with an email alone (since 2 Dec 2026, ADR-0188: the owner, "just ask for email"). */
export async function join(email: string): Promise<Joined | Failed> {
  try {
    const r = await fetch("/api/waitlist", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ email }),
    });
    const body = await r.json().catch(() => null);
    if (body && typeof body === "object" && "ok" in body) return body as Joined | Failed;
    return { ok: false, error: r.status === 404 || r.status === 405 ? "not-ready" : "failed" };
  } catch {
    return { ok: false, error: "offline" };
  }
}

// One read per page, shared by every place that shows the count.
let pending: Promise<number | null> | null = null;
const listeners = new Set<(n: number | null) => void>();
let known: number | null | undefined;

function read(): Promise<number | null> {
  pending ??= fetch("/api/waitlist")
    .then((r) => (r.ok ? r.json() : null))
    .then((b) => (b && b.ok && typeof b.count === "number" ? b.count : null))
    .catch(() => null);
  return pending;
}

/** Tell every count on the page about a number just learned (after a join). */
export function announce(n: number) {
  known = n;
  listeners.forEach((f) => f(n));
}

/** How many are on the list, or null while unknown or unreachable. */
export function useWaitlistCount() {
  const [n, setN] = useState<number | null>(known ?? null);
  useEffect(() => {
    listeners.add(setN);
    if (known === undefined)
      read().then((v) => {
        if (known === undefined) {
          known = v;
          listeners.forEach((f) => f(v));
        }
      });
    return () => {
      listeners.delete(setN);
    };
  }, []);
  return n;
}

export const formatCount = (n: number) => new Intl.NumberFormat("en-IN").format(n);
