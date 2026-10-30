import { Cpu, Feather, FlaskConical, Hand, History, MessageSquareText, Smartphone, ToggleLeft } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { PROMISES } from "@/content/home";
import { cn } from "@/lib/utils";

const ICONS = [Hand, ToggleLeft, Smartphone, Feather, MessageSquareText];

/** How the promises are kept: true of the code today (WHAT-WE-ARE-BUILDING.md Parts 2 and 4). */
const HOOD = [
  {
    icon: Cpu,
    title: "One engine, on your phone",
    body: "Saekhi's thinking is one engine, written in Rust, that runs on the phone itself. It works offline and gives the same answer every time.",
  },
  {
    icon: History,
    title: "A record nothing overwrites",
    body: "What you do is written down and never rewritten, so undo, history and a backup you hold all come from the same record.",
  },
  {
    icon: FlaskConical,
    title: "Checked on every change",
    body: "More than a thousand automated tests run on every change to the engine, before it reaches your phone.",
  },
];

/** What a share looks like before it is kept: shown, never saved until the tap. */
function KeepSheet() {
  return (
    <div aria-hidden="true" className="mt-auto pt-10">
      <div className="rounded-2xl bg-paper p-4 font-app text-ink shadow-card">
        <p className="text-[11px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Shared from Gmail</p>
        <p className="mt-1.5 text-[15px] font-medium leading-snug">Day 1 shortlist: report to SAC by 11 am</p>
        <p className="mt-1 text-[12px] text-ink-soft">Found: today, 11:00 &middot; SAC</p>
        <div className="mt-4 flex justify-end gap-2 text-[13px] font-semibold">
          <span className="rounded-full px-4 py-2 text-ink-soft">Not now</span>
          <span className="rounded-full bg-primary px-5 py-2 text-white">Keep</span>
        </div>
      </div>
    </div>
  );
}

export function Promises() {
  return (
    <section id="promises" className="lazy-section section border-t bg-surface/30" aria-labelledby="promises-title">
      <div className="container">
        <SectionHead
          eyebrow="Five promises"
          title={<span id="promises-title">Yours, and only yours.</span>}
          lede="An assistant this close to your day has to be trusted. These are built into how Saekhi works, not added on."
        />
        <ul className="mt-14 grid gap-4 md:grid-cols-2 lg:grid-cols-3">
          {PROMISES.map((p, i) => {
            const Icon = ICONS[i];
            const big = i === 0;
            return (
              <Reveal
                as="li"
                key={p.title}
                delay={i * 60}
                className={cn(
                  "card group relative overflow-hidden p-7 transition-colors duration-300 hover:border-primary-bright/40",
                  big && "flex flex-col md:col-span-2 lg:col-span-1 lg:row-span-2 lg:p-9",
                )}
              >
                {big && <div aria-hidden="true" className="absolute -right-24 -top-24 h-72 w-72 bg-[radial-gradient(closest-side,hsl(var(--primary)/0.22),transparent)]" />}
                <span
                  className={cn(
                    "grid place-items-center rounded-2xl border bg-surface-2 text-primary-bright",
                    big ? "h-14 w-14" : "h-11 w-11",
                  )}
                >
                  <Icon className={big ? "h-7 w-7" : "h-5 w-5"} aria-hidden="true" />
                </span>
                <h3 className={cn("mt-6 font-bold", big ? "text-3xl md:text-4xl" : "text-xl")}>{p.title}</h3>
                <p className={cn("mt-3 leading-relaxed text-muted-foreground", big && "max-w-md text-lg")}>{p.body}</p>
                {big && <KeepSheet />}
              </Reveal>
            );
          })}
        </ul>

        <Reveal className="mt-16">
          <p className="eyebrow">Under the hood</p>
        </Reveal>
        <ul className="mt-5 grid gap-4 md:grid-cols-3">
          {HOOD.map((h, i) => (
            <Reveal as="li" key={h.title} delay={i * 70} className="flex gap-4 rounded-2xl border bg-surface/60 p-6">
              <h.icon className="mt-0.5 h-5 w-5 shrink-0 text-primary-bright" aria-hidden="true" />
              <span>
                <span className="block font-semibold">{h.title}</span>
                <span className="mt-1 block text-sm leading-relaxed text-muted-foreground">{h.body}</span>
              </span>
            </Reveal>
          ))}
        </ul>
      </div>
    </section>
  );
}
