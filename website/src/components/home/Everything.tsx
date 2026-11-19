import { BellRing, Brain, CalendarClock, Check, CircleDashed, Inbox, Leaf, RefreshCw, ScanText, ShieldCheck, Sprout } from "lucide-react";
import { Status } from "@/components/ui/badge";
import { HorizonMark } from "@/components/site/HorizonMark";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { CountUp } from "@/components/site/CountUp";
import { BUILDING, COMING, EVERYTHING, EVERYTHING_COUNT } from "@/content/home";

const ICONS = {
  catch: Inbox,
  read: ScanText,
  plan: CalendarClock,
  remind: BellRing,
  keep: RefreshCw,
  remember: Brain,
  grow: Sprout,
  life: Leaf,
  yours: ShieldCheck,
} as const;

/** A phone shows the first few of a group and folds the rest; a wider screen shows them all. */
const FIRST = 4;

function Item({ text }: { text: string }) {
  return (
    <li className="flex gap-2.5 text-sm leading-snug">
      <Check className="mt-0.5 h-4 w-4 shrink-0 text-live" aria-hidden="true" />
      {text}
    </li>
  );
}

/** Everything the beta does today, counted, then what we are building now and what is next. */
export function Everything() {
  return (
    <section id="everything" className="section" aria-labelledby="everything-title">
      <div className="container">
        <SectionHead
          eyebrow="What it does"
          title={
            <span id="everything-title">
              <span className="text-primary">
                <CountUp to={EVERYTHING_COUNT} />
              </span>{" "}
              things Saekhi does for you, today.
            </span>
          }
          lede="Every one of them works in the beta now. Below them: what we're building now, and what comes next."
        />

        <ul className="mt-14 grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
          {EVERYTHING.map((g, i) => {
            const Icon = ICONS[g.id as keyof typeof ICONS];
            const rest = g.items.slice(FIRST);
            return (
              <Reveal as="li" key={g.id} delay={(i % 3) * 60} className="card flex flex-col p-6">
                <div className="flex items-center justify-between gap-3">
                  <span className="grid h-10 w-10 place-items-center rounded-xl bg-primary/10 text-primary">
                    <Icon className="h-5 w-5" aria-hidden="true" />
                  </span>
                  <span className="rounded-full border px-2.5 py-0.5 text-xs font-semibold tabular-nums text-muted-foreground">
                    {g.items.length}
                  </span>
                </div>
                <h3 className="mt-4 text-xl font-semibold">{g.title}</h3>
                <p className="mt-1 text-sm text-muted-foreground">{g.what}</p>
                <ul className="mt-5 space-y-2.5">
                  {g.items.slice(0, FIRST).map((t) => (
                    <Item key={t} text={t} />
                  ))}
                </ul>
                {rest.length > 0 && (
                  <>
                    <ul className="mt-2.5 hidden space-y-2.5 sm:block">
                      {rest.map((t) => (
                        <Item key={t} text={t} />
                      ))}
                    </ul>
                    <details className="group mt-2.5 sm:hidden [&_summary::-webkit-details-marker]:hidden">
                      <summary className="cursor-pointer list-none text-sm font-semibold text-primary">
                        <span className="group-open:hidden">{rest.length} more</span>
                        <span className="hidden group-open:inline">Fewer</span>
                      </summary>
                      <ul className="mt-2.5 space-y-2.5">
                        {rest.map((t) => (
                          <Item key={t} text={t} />
                        ))}
                      </ul>
                    </details>
                  </>
                )}
              </Reveal>
            );
          })}
        </ul>

        <div className="mt-4 grid gap-4 lg:grid-cols-[1fr_2fr]">
          <Reveal className="card border-coming/40 p-7 md:p-9">
            <Status state="building" />
            <ul className="mt-6 space-y-3.5">
              {BUILDING.map((t) => (
                <li key={t} className="flex gap-3 text-sm leading-relaxed">
                  <HorizonMark className="mt-0.5 h-4 w-4 shrink-0 text-coming" />
                  {t}
                </li>
              ))}
            </ul>
          </Reveal>
          <Reveal delay={80} className="card p-7 md:p-9">
            <Status state="next" />
            <ul className="mt-6 grid gap-x-8 gap-y-3.5 md:grid-cols-2">
              {COMING.map((t) => (
                <li key={t} className="flex gap-3 text-sm leading-relaxed text-muted-foreground">
                  <CircleDashed className="mt-0.5 h-4 w-4 shrink-0" aria-hidden="true" />
                  {t}
                </li>
              ))}
            </ul>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
