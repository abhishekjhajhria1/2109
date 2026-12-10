import { SectionHead } from "@/components/site/Section";
import { FAQ, FAQ_HOME } from "@/content/home";

/**
 * Native <details>: every answer is in the page, and it opens without
 * JavaScript. Since 10 Dec 2026 the home page's questions (.qs in index.css):
 * each question in Plex 500 between hairlines, and a plus that turns to an x
 * when it is open.
 */
export function Faq({ all }: { all?: boolean }) {
  const items = all ? FAQ : FAQ.filter((f) => FAQ_HOME.includes(f.q));
  return (
    <section id="faq" className="lazy-section after" aria-labelledby="faq-title">
      <div className="container grid gap-8 lg:grid-cols-[minmax(0,5fr)_minmax(0,7fr)] lg:gap-[clamp(48px,6vw,96px)]">
        <div>
          <SectionHead id="faq-title" title="Fair questions." />
          {!all && (
            <a
              href="/guide"
              className="mt-6 inline-block font-medium underline decoration-foreground/40 decoration-1 underline-offset-[6px] hover:decoration-foreground"
            >
              More answers in the guide &rarr;
            </a>
          )}
        </div>
        <div className="qs">
          {items.map(({ q, a }) => (
            <details key={q}>
              <summary>
                {q}
                <span className="plus" aria-hidden="true" />
              </summary>
              <p>{a}</p>
            </details>
          ))}
        </div>
      </div>
    </section>
  );
}
