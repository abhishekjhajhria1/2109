import { Reveal } from "@/components/site/Reveal";
import { Ref } from "@/components/site/Section";

/**
 * The owner's own note, word for word (28 Oct 2026). Change it only with them.
 * Since 1 Nov 2026 set as sarvam.ai sets a customer's words: one big quiet
 * panel, the opening in the headline face, the name and role under it.
 */
export function Founder() {
  return (
    <section id="why" className="lazy-section section overflow-x-clip" aria-labelledby="why-title">
      <div className="container">
        <div className="relative isolate">
        <div aria-hidden="true" className="pool pool-sun -right-16 -top-20 h-96 w-96" />
        <div aria-hidden="true" className="pool -bottom-24 -left-20 h-96 w-[30rem]" />
        <Reveal className="frost overflow-hidden rounded-[2rem] p-7 md:p-14">
          <div className="relative grid gap-10 lg:grid-cols-[260px_1fr] lg:gap-16">
            <div>
              <p className="eyebrow">Why I'm building this</p>
              <h2 id="why-title" className="h-section mt-4">
                Hi, I'm <span className="accent-word">Abhishek.</span>
              </h2>
              <div className="mt-8 flex items-center gap-4">
                <span className="grid h-14 w-14 place-items-center rounded-full bg-[linear-gradient(150deg,hsl(var(--sun-soft)),hsl(var(--sun))_45%,hsl(var(--primary)))] text-lg font-semibold text-white shadow-[0_10px_24px_-12px_hsl(var(--sun))]">
                  AJ
                </span>
                <div>
                  <p className="font-medium">Abhishek Jhajhria</p>
                  <p className="text-sm text-muted-foreground">Founder, Saekhi</p>
                </div>
              </div>
            </div>

            <div className="max-w-2xl space-y-5 text-lg leading-relaxed text-foreground/80">
              <p className="font-display text-[1.6rem] leading-snug tracking-[-0.015em] text-foreground md:text-[2.1rem]">
                I graduated recently. College, for me, was mostly juggling: classes, deadlines and exam prep all at once, plans
                that kept changing, and what I needed to know scattered everywhere. Now there's a 9-to-7 job on top.
              </p>
              <p>
                That's most students' week. <b className="text-foreground">Plans change under you.</b> In placement week at IIT
                Bombay, the evening interview slot officially ends at 1 a.m., and one student was still waiting for an update at
                2 a.m. with a report time of 8.
                <Ref n={1} /> <b className="text-foreground">What you need to know is everywhere:</b> class WhatsApp groups,
                emails, the college portal, a photo of a notice board.{" "}
                <b className="text-foreground">And there's more on the plate than anyone can digest:</b> a mind holds about four
                things at once,
                <Ref n={2} /> and 40% of Gen Z say they feel stressed or anxious all or most of the time.
                <Ref n={3} />
              </p>
              <p>
                The tools we have don't fix that. Planners assume you already have your life together: you type everything in,
                plan ahead and keep it up to date, and by Wednesday it's wrong. Chat apps can answer anything, but they wait to be
                asked, and they don't know your week.
              </p>
              <p>
                So I'm building Saekhi, an assistant that does the organizing for you, so there's room left for what you actually
                want to learn and do.
              </p>
            </div>
          </div>
        </Reveal>
        </div>
      </div>
    </section>
  );
}
