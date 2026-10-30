import type { ReactNode } from "react";
import { Phone, Shot } from "@/components/site/Phone";
import { Reveal } from "@/components/site/Reveal";
import { CountUp } from "@/components/site/CountUp";

/*
 * Path and the Atlas, inside "It helps you do your best" (the owner, 30 Oct
 * 2026: "for paths section in our app we help user with daily tasks and then
 * help user follow the roadmap we also have atlas that too track and evolve
 * with user"). Both phones are the app's real screens; every sentence in
 * quotes is one the core writes (ADR-0029, 0036, 0055, 0056, 0094).
 */

const PATH_FACTS: { title: string; body: ReactNode }[] = [
  {
    title: "Follow several at once",
    body: "An exam, a role and a skill side by side. What they share, you learn once.",
  },
  {
    title: "It says which one leads today, and why",
    body: <q>Mostly GRE Quant today: its exam is 38 days out, and GMAT Focus has no date.</q>,
  },
  {
    title: "Paced to your own memory",
    body: (
      <>
        Once it knows you: <q>No new concepts today. You took in 12 this week, and past about 10 your recall starts to pay for it.</q>
      </>
    ),
  },
  {
    title: "What you'd still know on the day",
    body: <q>If you stopped today: 12 of the 26 things you know will have faded by then.</q>,
  },
];

/* A concept's temperature, drawn as the landscape draws it (ADR-0094). The
   colours are the app's own temperatures, in its dark theme. */
const STAGES: { label: string; color: string; tree: ReactNode }[] = [
  {
    label: "Not met yet",
    color: "hsl(38 9% 60%)",
    tree: (
      <>
        <path d="M14 70 Q30 60 46 70" />
        <circle cx="30" cy="64" r="3" fill="currentColor" />
      </>
    ),
  },
  {
    label: "Seen",
    color: "hsl(22 52% 62%)",
    tree: (
      <>
        <path d="M14 70 Q30 64 46 70 M30 66 V50" />
        <path d="M30 56 q-9 -2 -10 -10 q9 1 10 10 M30 52 q8 -3 9 -11 q-8 2 -9 11" fill="currentColor" fillOpacity="0.35" />
      </>
    ),
  },
  {
    label: "Learned once",
    color: "hsl(41 66% 61%)",
    tree: (
      <>
        <path d="M14 70 H46 M30 70 V62" />
        <path d="M30 34 L42 62 H18 Z" fill="currentColor" fillOpacity="0.35" />
      </>
    ),
  },
  {
    label: "Held",
    color: "hsl(141 50% 65%)",
    tree: (
      <>
        <path d="M14 70 H46 M30 70 V64" />
        <path d="M30 14 L40 32 H34 L44 48 H37 L48 64 H12 L23 48 H16 L26 32 H20 Z" fill="currentColor" fillOpacity="0.4" />
      </>
    ),
  },
  {
    label: "Slipping",
    color: "hsl(331 44% 68%)",
    tree: (
      <>
        <path d="M14 70 H46 M30 70 V26 M30 50 L20 40 M30 42 L40 32 M30 34 L23 27" />
        <path d="M44 46 q3 2 1 5 q-3 -1 -1 -5 M16 56 q3 2 1 5 q-3 -1 -1 -5 M40 60 q3 1 2 4 q-3 0 -2 -4" fill="currentColor" />
      </>
    ),
  },
];

export function PathBlock() {
  return (
    <div className="mt-24 grid items-center gap-12 lg:mt-32 lg:grid-cols-[auto_minmax(0,1fr)] lg:gap-20">
      <Reveal className="order-2 mx-auto w-[260px] sm:w-[290px] lg:order-1">
        <Phone>
          <Shot name="path" alt="Saekhi's Path toward GMAT Focus: 1 of 41 held, 15 ready now, a numbered road from Integers and Factors and multiples onwards, each saying how many it opens." />
        </Phone>
      </Reveal>
      <div className="order-1 lg:order-2">
        <Reveal>
          <p className="eyebrow">Your path</p>
          <h3 className="mt-4 max-w-xl font-display text-3xl font-bold leading-tight md:text-5xl">A road for every goal, walked a day at a time.</h3>
          <p className="lede mt-5 max-w-xl">
            Pick what you're working toward and Saekhi lays the road in the order each step builds on the last, then puts
            today's piece of it into today's plan.
          </p>
        </Reveal>
        <Reveal delay={80} className="mt-8 flex items-baseline gap-3">
          <span className="font-display text-6xl font-extrabold tracking-tight text-gradient">
            <CountUp to={83} />
          </span>
          <span className="text-muted-foreground">roadmaps: exams, careers, interview roles and skills</span>
        </Reveal>
        <ul className="mt-8 grid gap-4 sm:grid-cols-2">
          {PATH_FACTS.map((f, i) => (
            <Reveal as="li" key={f.title} delay={i * 70} className="card p-5">
              <p className="font-semibold">{f.title}</p>
              <p className="mt-1.5 text-sm leading-relaxed text-muted-foreground [&_q]:text-foreground/90">{f.body}</p>
            </Reveal>
          ))}
        </ul>
      </div>
    </div>
  );
}

export function AtlasBlock() {
  return (
    <div className="band-ink mt-24 grid items-center gap-12 rounded-[2rem] border px-6 py-12 md:px-12 lg:mt-32 lg:grid-cols-[minmax(0,1fr)_auto] lg:gap-20 lg:py-16">
      <div>
        <Reveal>
          <p className="eyebrow">The Atlas</p>
          <h3 className="mt-4 max-w-xl font-display text-3xl font-bold leading-tight md:text-5xl">A map of what you know, that grows as you do.</h3>
          <p className="lede mt-5 max-w-xl">
            Every topic on your paths has a place: the foundations in the middle, harder work at the edge, each beside what it
            stands on. As you learn, the map changes with you.
          </p>
        </Reveal>
        <Reveal delay={80} className="mt-10">
          <ol className="grid grid-cols-5 gap-2" aria-label="How a topic grows on the map">
            {STAGES.map((s) => (
              <li key={s.label} className="flex flex-col items-center gap-2 text-center">
                <svg viewBox="0 0 60 76" className="h-20 w-auto" style={{ color: s.color }} aria-hidden="true">
                  <g fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round">
                    {s.tree}
                  </g>
                </svg>
                <span className="text-xs font-semibold leading-tight">{s.label}</span>
              </li>
            ))}
          </ol>
          <p className="mt-4 text-sm text-muted-foreground">Forgetting sheds leaves. One review brings them back. Nothing ever dies.</p>
        </Reveal>
        <Reveal delay={120} className="card mt-8 p-6">
          <p className="eyebrow">Why am I stuck?</p>
          <p className="mt-3 font-display text-2xl font-bold leading-snug">“You keep missing Factors and multiples.”</p>
          <p className="mt-2 text-muted-foreground">
            “It stands on something you have not learned yet.” Saekhi traces a topic back to what it rests on, and starts you
            there.
          </p>
        </Reveal>
      </div>
      <Reveal delay={100} className="mx-auto w-[260px] sm:w-[290px]">
        <Phone>
          <Shot name="atlas" alt="Saekhi's Atlas: CAT Quant as a district on a map, with Fractions, Factors and multiples and Integers marked, and other districts around it." />
        </Phone>
      </Reveal>
    </div>
  );
}
