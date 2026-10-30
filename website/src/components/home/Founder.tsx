import { Reveal } from "@/components/site/Reveal";
import { Ref } from "@/components/site/Section";

/** The owner's own note, word for word (28 Oct 2026). Change it only with them. */
export function Founder() {
  return (
    <section id="why" className="lazy-section section" aria-labelledby="why-title">
      <div className="container">
        <Reveal className="card relative overflow-hidden p-7 md:p-14">
          <div aria-hidden="true" className="absolute -left-32 -top-32 h-96 w-96 bg-[radial-gradient(closest-side,hsl(var(--primary)/0.18),transparent)]" />
          <div aria-hidden="true" className="absolute -bottom-40 -right-24 h-96 w-96 bg-[radial-gradient(closest-side,hsl(var(--coral)/0.12),transparent)]" />

          <div className="relative grid gap-10 lg:grid-cols-[280px_1fr] lg:gap-16">
            <div>
              <p className="eyebrow">Why I'm building this</p>
              <h2 id="why-title" className="h-section mt-4">
                Hi, I'm <span className="accent-word">Abhishek.</span>
              </h2>
              <div className="mt-8 flex items-center gap-4">
                <span className="grid h-16 w-16 place-items-center rounded-full bg-gradient-to-br from-primary-bright via-primary to-chaos-coral p-[2px]">
                  <span className="grid h-full w-full place-items-center rounded-full bg-surface font-display text-xl font-bold">
                    AJ
                  </span>
                </span>
                <div>
                  <p className="font-semibold">Abhishek Jhajhria</p>
                  <p className="text-sm text-muted-foreground">Founder, Saekhi</p>
                </div>
              </div>
            </div>

            <div className="max-w-2xl space-y-5 text-lg leading-relaxed text-foreground/85 md:text-xl md:leading-relaxed">
              <p className="font-display text-2xl font-semibold leading-snug tracking-tight text-foreground md:text-3xl">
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
              <p className="pt-4 font-serif text-3xl italic text-foreground">Abhishek</p>
            </div>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
