import { Status } from "@/components/ui/badge";
import { SectionHead } from "@/components/site/Section";
import { BUILDING, COMING, EVERYTHING, EVERYTHING_COUNT } from "@/content/home";

/** A phone shows the first few of a group and folds the rest; a wider screen shows them all. */
const FIRST = 4;

/** A plain list, each line with a small square (.ticks in pages/guide.css): filled for what works, an outline for what does not yet. */
function Ticks({ items, className }: { items: readonly string[]; className?: string }) {
  return (
    <ul className={className ? `ticks ${className}` : "ticks"}>
      {items.map((t) => (
        <li key={t}>{t}</li>
      ))}
    </ul>
  );
}

/**
 * Everything the beta does today, counted, then what we are building now and
 * what is next. Since 10 Dec 2026 in Plates (dec-site-plates): the count is
 * just there in the headline; the groups sit in two columns, each under a
 * hairline as the home page's questions do (.qa) - its name in Bricolage, its
 * one line, then its items with a small mint-ink square, as the proof line
 * marks its facts. Building now and Next carry the Status and the matching
 * outline square.
 */
export function Everything() {
  return (
    <section id="everything" className="after" aria-labelledby="everything-title">
      <div className="container">
        <SectionHead
          id="everything-title"
          title={`${EVERYTHING_COUNT} things Saekhi does for you, today.`}
          lede="Every one of them works in the beta now. Below them: what we're building now, and what comes next."
        />

        <div className="groups">
          {EVERYTHING.map((g) => {
            const rest = g.items.slice(FIRST);
            return (
              <div key={g.id}>
                <h3>{g.title}</h3>
                <p>{g.what}</p>
                <Ticks items={g.items.slice(0, FIRST)} />
                {rest.length > 0 && (
                  <>
                    <div className="hidden md:block [&>ul]:mt-[9px]">
                      <Ticks items={rest} />
                    </div>
                    <details className="group md:hidden">
                      <summary>
                        <span className="group-open:hidden">{rest.length} more</span>
                        <span className="hidden group-open:inline">Fewer</span>
                      </summary>
                      <Ticks items={rest} />
                    </details>
                  </>
                )}
              </div>
            );
          })}
        </div>

        <div className="not-yet">
          <div>
            <h3>
              <Status state="building" />
            </h3>
            <Ticks items={BUILDING} className="building" />
          </div>
          <div>
            <h3>
              <Status state="next" />
            </h3>
            <Ticks items={COMING} className="next" />
          </div>
        </div>
      </div>
    </section>
  );
}
