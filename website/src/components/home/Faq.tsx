import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { FAQ, FAQ_HOME } from "@/content/home";

/**
 * Native <details>: every answer is in the page, and it opens without
 * JavaScript. Since 4 Dec 2026 set as the home page's questions (film.css
 * .qs): each question in Newsreader between hairlines, and a thin cross that
 * turns to an x when it is open. No panel round them.
 */
export function Faq({ all }: { all?: boolean }) {
  const items = all ? FAQ : FAQ.filter((f) => FAQ_HOME.includes(f.q));
  return (
    <section id="faq" className="lazy-section relative overflow-x-clip border-t py-[clamp(84px,14vh,160px)]" aria-labelledby="faq-title">
      <div className="container grid gap-12 lg:grid-cols-[1fr_1.4fr]">
        <div>
          <SectionHead eyebrow="Questions" title={<span id="faq-title">Fair questions.</span>} />
          {!all && (
            <a
              href="/guide"
              className="mt-6 inline-block text-foreground underline decoration-gold/50 decoration-1 underline-offset-[6px] transition-colors hover:decoration-gold"
            >
              More answers in the guide &rarr;
            </a>
          )}
        </div>
        <Reveal className="max-w-[52rem]">
          {items.map(({ q, a }) => (
            <details key={q} className="group border-t last:border-b [&_summary::-webkit-details-marker]:hidden">
              <summary className="relative cursor-pointer list-none py-[22px] pr-10 font-display text-[clamp(20px,1.9vw,25px)] font-normal leading-[1.25] tracking-normal [font-variation-settings:'opsz'_24]">
                {q}
                <span
                  aria-hidden="true"
                  className="absolute right-1.5 top-1/2 -mt-1.5 h-3 w-3 transition-transform duration-300 ease-[cubic-bezier(0.2,0.7,0.1,1)] group-open:rotate-45"
                >
                  <span className="absolute left-0 top-1/2 h-px w-3 bg-foreground" />
                  <span className="absolute left-1/2 top-0 h-3 w-px bg-foreground" />
                </span>
              </summary>
              <p className="max-w-[44rem] pb-6 text-muted-foreground">{a}</p>
            </details>
          ))}
        </Reveal>
      </div>
    </section>
  );
}
