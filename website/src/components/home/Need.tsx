import { Check } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { Ref, SectionHead } from "@/components/site/Section";
import { CountUp } from "@/components/site/CountUp";
import { LoadScene } from "@/components/site/Scenes";
import { HELPS, LOAD } from "@/content/home";

/**
 * Why students need this, from the research rather than from us: what they
 * are up against, then what is known to help - each one a thing Saekhi does.
 * Every number is sourced at the foot of the page (`positioning` skill).
 */
export function Need() {
  return (
    <section id="need" className="section border-t bg-surface/30" aria-labelledby="need-title">
      <div className="container">
        <div className="grid gap-10 lg:grid-cols-[1.4fr_1fr] lg:items-end">
          <SectionHead
            eyebrow="Why it matters"
            title={<span id="need-title">It isn't you. It's the load.</span>}
            lede="Forgetting, putting things off, losing track: these aren't character flaws. They are what any mind does when too much arrives at once, and the research says so."
          />
          <LoadScene className="mx-auto w-full max-w-[250px]" />
        </div>

        <ul className="mt-14 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {LOAD.map((l, i) => (
            <Reveal as="li" key={l.ref} delay={i * 70} className="card p-6">
              <p className="whitespace-nowrap font-display text-5xl font-bold tracking-tight text-gradient">
                {typeof l.value === "number" ? <CountUp to={l.value} prefix={l.prefix} suffix={l.suffix} /> : l.value}
              </p>
              <p className="mt-3 text-sm leading-relaxed text-muted-foreground">
                {l.label}
                <Ref n={l.ref} />
              </p>
            </Reveal>
          ))}
        </ul>

        <Reveal className="mt-16">
          <p className="eyebrow">What helps</p>
        </Reveal>
        <div className="mt-5 grid gap-4 md:grid-cols-2">
          {HELPS.map((h, i) => (
            <Reveal key={h.title} delay={i * 80} className="card p-7">
              <span className="grid h-10 w-10 place-items-center rounded-full bg-live/15 text-live">
                <Check className="h-5 w-5" strokeWidth={2.6} aria-hidden="true" />
              </span>
              <h3 className="mt-5 text-2xl font-bold">{h.title}</h3>
              <p className="mt-2 leading-relaxed text-muted-foreground">
                {h.body}
                <Ref n={h.ref} />
              </p>
              <p className="mt-4 font-semibold text-primary-bright">{h.saekhi}</p>
            </Reveal>
          ))}
        </div>

        <Reveal className="mx-auto mt-24 max-w-4xl text-center">
          <p className="font-display text-3xl font-bold leading-tight tracking-tight md:text-5xl">
            Planners wait to be filled in. Chatbots wait to be asked.{" "}
            <span className="text-gradient">Nobody does the organizing for you.</span>
          </p>
        </Reveal>
      </div>
    </section>
  );
}
