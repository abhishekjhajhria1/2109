import { Plus } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { FAQ, FAQ_HOME } from "@/content/home";

/** Native <details>: every answer is in the page, and it opens without JavaScript. */
export function Faq({ all }: { all?: boolean }) {
  const items = all ? FAQ : FAQ.filter((f) => FAQ_HOME.includes(f.q));
  return (
    <section id="faq" className="lazy-section section overflow-x-clip" aria-labelledby="faq-title">
      <div className="container grid gap-12 lg:grid-cols-[1fr_1.4fr]">
        <div>
          <SectionHead eyebrow="Questions" title={<span id="faq-title">Fair questions.</span>} />
          {!all && (
            <a href="/guide" className="mt-6 inline-block text-indigo underline decoration-1 underline-offset-[6px] hover:decoration-2">
              More answers in the guide &rarr;
            </a>
          )}
        </div>
        <Reveal className="frost relative isolate rounded-[1.75rem] px-6 md:px-8">
          <div aria-hidden="true" className="pool pool-dusk -right-20 -top-16 -z-10 h-72 w-80" />
          {items.map(({ q, a }) => (
            <details key={q} className="group border-b border-foreground/[0.07] last:border-b-0 [&_summary::-webkit-details-marker]:hidden">
              <summary className="flex cursor-pointer list-none items-center justify-between gap-6 py-6 text-[1.15rem] transition-colors hover:text-indigo">
                {q}
                <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full border bg-surface transition-[transform,background-color] duration-300 group-open:rotate-45 group-open:bg-surface-2">
                  <Plus className="h-4 w-4 text-muted-foreground" aria-hidden="true" />
                </span>
              </summary>
              <p className="-mt-1 max-w-2xl pb-7 leading-relaxed text-muted-foreground">{a}</p>
            </details>
          ))}
        </Reveal>
      </div>
    </section>
  );
}
