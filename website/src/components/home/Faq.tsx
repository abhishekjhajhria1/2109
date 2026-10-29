import { Plus } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { FAQ } from "@/content/home";

/** Native <details>: every answer is in the page, and it opens without JavaScript. */
export function Faq() {
  return (
    <section id="faq" className="section" aria-labelledby="faq-title">
      <div className="container grid gap-12 lg:grid-cols-[1fr_1.4fr]">
        <SectionHead eyebrow="Questions" title={<span id="faq-title">Fair questions.</span>} />
        <Reveal className="divide-y rounded-2xl border bg-surface">
          {FAQ.map(({ q, a }) => (
            <details key={q} className="group px-6 [&_summary::-webkit-details-marker]:hidden">
              <summary className="flex cursor-pointer list-none items-center justify-between gap-6 py-5 text-lg font-semibold">
                {q}
                <Plus
                  className="h-5 w-5 shrink-0 text-muted-foreground transition-transform duration-300 group-open:rotate-45"
                  aria-hidden="true"
                />
              </summary>
              <p className="-mt-1 pb-6 leading-relaxed text-muted-foreground">{a}</p>
            </details>
          ))}
        </Reveal>
      </div>
    </section>
  );
}
