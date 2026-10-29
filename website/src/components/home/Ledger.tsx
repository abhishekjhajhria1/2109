import { Check, CircleDashed } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { CountUp } from "@/components/site/CountUp";
import { COMING, LIVE } from "@/content/home";

export function Ledger() {
  return (
    <section className="section border-t bg-surface/30" aria-labelledby="ledger-title">
      <div className="container">
        <div className="grid gap-10 lg:grid-cols-[1fr_auto] lg:items-end">
          <SectionHead
            eyebrow="Where it stands"
            title={<span id="ledger-title">What works today. What's next.</span>}
            lede="Saekhi is in a private Android beta. Everything on this page is in it, or marked Coming."
          />
          <Reveal className="lg:text-right">
            <p className="font-display text-7xl font-extrabold tracking-tight text-gradient md:text-8xl">
              <CountUp to={15} />
            </p>
            <p className="text-muted-foreground">students use Saekhi every day</p>
          </Reveal>
        </div>

        <div className="mt-14 grid gap-4 md:grid-cols-2">
          <Reveal className="card p-7 md:p-9">
            <p className="flex items-center gap-2 font-semibold text-live">
              <span className="h-2 w-2 rounded-full bg-live" aria-hidden="true" /> Live in the beta
            </p>
            <ul className="mt-6 space-y-3.5">
              {LIVE.map((t) => (
                <li key={t} className="flex gap-3 leading-relaxed">
                  <Check className="mt-1 h-4 w-4 shrink-0 text-live" aria-hidden="true" />
                  {t}
                </li>
              ))}
            </ul>
          </Reveal>
          <Reveal delay={100} className="card p-7 md:p-9">
            <p className="flex items-center gap-2 font-semibold text-coming">
              <span className="h-2 w-2 rounded-full ring-[1.5px] ring-coming" aria-hidden="true" /> Coming
            </p>
            <ul className="mt-6 space-y-3.5">
              {COMING.map((t) => (
                <li key={t} className="flex gap-3 leading-relaxed text-muted-foreground">
                  <CircleDashed className="mt-1 h-4 w-4 shrink-0 text-coming" aria-hidden="true" />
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
