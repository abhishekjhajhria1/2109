import { Status } from "@/components/ui/badge";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { CountUp } from "@/components/site/CountUp";
import { BUILDING, COMING, EVERYTHING, EVERYTHING_COUNT } from "@/content/home";

/** A phone shows the first few of a group and folds the rest; a wider screen shows them all. */
const FIRST = 4;

/** A group's name, set as the home page's smaller headlines are (film.css .promises b): Newsreader 400 at its text size. */
const HEAD = "font-display font-normal tracking-normal [font-variation-settings:'opsz'_24]";

/** Something that works today: the film's mark for done, a gold dot. */
function Item({ text }: { text: string }) {
  return (
    <li className="grid grid-cols-[5px_1fr] gap-x-3 text-[15px] leading-snug text-muted-foreground">
      <span aria-hidden="true" className="mt-[8px] h-[5px] w-[5px] rounded-full bg-gold" />
      {text}
    </li>
  );
}

/** Something not built yet: the film's mark for not-yet, a hollow ivory ring (brighter for what is being built now). */
function NotYet({ text, now }: { text: string; now?: boolean }) {
  return (
    <li className={`grid grid-cols-[8px_1fr] gap-x-3.5 text-[15.5px] leading-relaxed ${now ? "text-foreground/90" : "text-muted-foreground"}`}>
      <span
        aria-hidden="true"
        className={`mt-[9px] h-2 w-2 rounded-full ${now ? "shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.8)]" : "shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.45)]"}`}
      />
      {text}
    </li>
  );
}

/**
 * Everything the beta does today, counted, then what we are building now and
 * what is next. Since 4 Dec 2026 in the film's page (film.css .verbs and
 * .promises): no boxes, each group under a hairline, a gold dot for what works
 * and a hollow ring for what does not yet.
 */
export function Everything() {
  return (
    <section id="everything" className="relative border-t py-[clamp(84px,14vh,160px)]" aria-labelledby="everything-title">
      <div className="container">
        <SectionHead
          eyebrow="What it does"
          title={
            <span id="everything-title">
              <span className="text-gold-hot">
                <CountUp to={EVERYTHING_COUNT} />
              </span>{" "}
              things Saekhi does for you, today.
            </span>
          }
          lede="Every one of them works in the beta now. Below them: what we're building now, and what comes next."
        />

        <ul className="mt-[clamp(48px,7vw,88px)] grid gap-x-[clamp(28px,4vw,64px)] sm:grid-cols-2 xl:grid-cols-3">
          {EVERYTHING.map((g, i) => {
            const rest = g.items.slice(FIRST);
            return (
              <Reveal as="li" key={g.id} delay={(i % 3) * 60} className="border-t pb-12 pt-6 md:pb-16">
                <div className="flex items-baseline justify-between gap-4">
                  <h3 className={`${HEAD} text-[clamp(23px,2vw,28px)] leading-[1.15]`}>{g.title}</h3>
                  <span className="text-[12px] font-medium tabular-nums tracking-[0.04em] text-faint">{g.items.length}</span>
                </div>
                <p className="mt-2 text-[15.5px] text-foreground/90">{g.what}</p>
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
                    <details className="group mt-1 sm:hidden [&_summary::-webkit-details-marker]:hidden">
                      <summary className="inline-flex min-h-[44px] cursor-pointer list-none items-center text-[15px] text-foreground underline decoration-gold/50 underline-offset-4 hover:decoration-gold">
                        <span className="group-open:hidden">{rest.length} more</span>
                        <span className="hidden group-open:inline">Fewer</span>
                      </summary>
                      <ul className="mt-1 space-y-2.5">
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

        <div className="mt-[clamp(24px,4vw,48px)] grid gap-x-[clamp(28px,4vw,64px)] gap-y-12 lg:grid-cols-[1fr_2fr]">
          <Reveal className="border-t pt-6">
            <Status state="building" />
            <ul className="mt-6 space-y-4">
              {BUILDING.map((t) => (
                <NotYet key={t} text={t} now />
              ))}
            </ul>
          </Reveal>
          <Reveal delay={80} className="border-t pt-6">
            <Status state="next" />
            <ul className="mt-6 grid gap-x-10 gap-y-4 md:grid-cols-2">
              {COMING.map((t) => (
                <NotYet key={t} text={t} />
              ))}
            </ul>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
