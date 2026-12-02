import { useEffect, useRef, useState, type FormEvent } from "react";
import { ArrowRight, Check, Loader2, Mail } from "lucide-react";
import { cn } from "@/lib/utils";
import { act } from "@/lib/act";
import { SHOW_FROM, announce, formatCount, join, joinByMail, useWaitlistCount } from "@/lib/waitlist";

type Shown =
  | { kind: "idle" }
  | { kind: "sending" }
  | { kind: "joined"; position: number; already: boolean }
  | { kind: "bad-email" }
  | { kind: "unreachable" };

/**
 * The waitlist form (the owner, 1 Nov 2026). An email and nothing else since
 * 2 Dec 2026 (the owner: "don't ask user for there device they have just ask
 * for email", ADR-0188). It posts to /api/waitlist
 * (website/waitlist.js); without scripts the same form posts as a plain form
 * and the page comes back with ?waitlist=... to say how it went. If the list
 * cannot be reached, nothing typed is lost: the same details go by email.
 */
export function WaitlistForm({ className }: { className?: string }) {
  const [email, setEmail] = useState("");
  const [shown, setShown] = useState<Shown>({ kind: "idle" });
  const result = useRef<HTMLDivElement>(null);
  const count = useWaitlistCount();

  // Back from a form posted without scripts.
  useEffect(() => {
    const v = new URLSearchParams(location.search).get("waitlist");
    if (!v) return;
    const n = Number(v);
    if (Number.isInteger(n) && n > 0) setShown({ kind: "joined", position: n, already: false });
    else if (v === "email") setShown({ kind: "bad-email" });
    else setShown({ kind: "unreachable" });
  }, []);

  useEffect(() => {
    if (shown.kind === "joined") result.current?.focus();
  }, [shown.kind]);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (shown.kind === "sending") return;
    setShown({ kind: "sending" });
    const r = await join(email);
    if (r.ok) {
      if (r.count) announce(r.count);
      act({ kind: "joined" });
      setShown({ kind: "joined", position: r.position, already: r.already });
    } else if (r.error === "email") setShown({ kind: "bad-email" });
    else setShown({ kind: "unreachable" });
  };

  if (shown.kind === "joined")
    return (
      <div ref={result} tabIndex={-1} className={cn("liquid mx-auto max-w-xl rounded-[1.75rem] p-7 text-center outline-none sm:p-9", className)} aria-live="polite">
        <span className="mx-auto grid h-12 w-12 place-items-center rounded-full bg-primary text-white shadow-[0_10px_24px_-10px_hsl(var(--primary))]">
          <Check className="h-6 w-6" strokeWidth={2.6} aria-hidden="true" />
        </span>
        <p className="mt-5 font-display text-[2rem] leading-tight">
          {shown.already ? "You're already on the list" : "You're on the list"}
          {shown.position > 0 && (
            <>
              , <span className="accent-word tabular-nums">#{formatCount(shown.position)}</span>
            </>
          )}
          .
        </p>
        <p className="mx-auto mt-3 max-w-md leading-relaxed text-muted-foreground">
          We'll write once, on the day Saekhi is in the Play Store and the App Store.
        </p>
      </div>
    );

  return (
    <form
      action="/api/waitlist"
      method="post"
      onSubmit={submit}
      className={cn("liquid glint mx-auto max-w-xl rounded-[1.75rem] p-3 text-left sm:p-4", className)}
      noValidate={false}
    >
      {/* No person sees this field; anything that fills it in is kept nowhere. */}
      <div aria-hidden="true" className="absolute -left-[9999px] h-px w-px overflow-hidden">
        <label>
          Website
          <input type="text" name="website" tabIndex={-1} autoComplete="off" defaultValue="" />
        </label>
      </div>

      <div className="flex flex-col gap-2 sm:flex-row">
        <label className="sr-only" htmlFor="waitlist-email">
          Your email
        </label>
        <input
          id="waitlist-email"
          type="email"
          name="email"
          required
          autoComplete="email"
          inputMode="email"
          placeholder="you@email.com"
          value={email}
          onChange={(e) => {
            setEmail(e.target.value);
            if (shown.kind === "bad-email") setShown({ kind: "idle" });
          }}
          aria-invalid={shown.kind === "bad-email" || undefined}
          aria-describedby="waitlist-note"
          className="min-h-12 w-full flex-1 rounded-full border border-white/80 bg-white/90 px-5 text-base text-foreground shadow-[inset_0_1px_2px_rgb(20_24_60/0.06)] outline-none transition-shadow placeholder:text-muted-foreground/70 focus:border-primary/40 focus:shadow-[0_0_0_4px_hsl(var(--primary)/0.14)]"
        />
        <button
          type="submit"
          disabled={shown.kind === "sending"}
          className="inline-flex min-h-12 items-center justify-center gap-2 whitespace-nowrap rounded-full bg-navy px-6 font-medium text-white shadow-[inset_0_1px_0_rgb(255_255_255/0.16),0_10px_24px_-12px_hsl(var(--navy)/0.7)] transition-[background-color,transform] hover:bg-[hsl(233_32%_22%)] active:scale-[0.98] disabled:opacity-70"
        >
          {shown.kind === "sending" ? <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" /> : null}
          Join the waitlist
          {shown.kind !== "sending" && <ArrowRight className="h-4 w-4" aria-hidden="true" />}
        </button>
      </div>

      <div aria-live="polite">
        {shown.kind === "bad-email" && <p className="mt-3 px-2 text-sm text-[hsl(4_70%_42%)]">That doesn't look like an email address. Check it and try again.</p>}
        {shown.kind === "unreachable" && (
          <div className="mt-3 rounded-2xl bg-white/80 px-4 py-3 text-sm leading-relaxed text-foreground/85">
            Couldn't reach the list just now. What you typed is still here: send it to us by email instead, and you're on it.
            <a href={joinByMail(email)} className="mt-2 flex w-fit items-center gap-2 font-medium text-indigo underline underline-offset-4">
              <Mail className="h-4 w-4" aria-hidden="true" /> Send it by email
            </a>
          </div>
        )}
      </div>

      <p id="waitlist-note" className="mt-3 px-2 pb-1 text-[0.8rem] leading-relaxed text-muted-foreground">
        Only your email. Never shared, never sold.{" "}
        {count !== null && count >= SHOW_FROM && <>{formatCount(count)} are already waiting. </>}
        <a href="/privacy#waitlist" className="underline underline-offset-2 hover:text-foreground">
          How it's kept
        </a>
      </p>
    </form>
  );
}
