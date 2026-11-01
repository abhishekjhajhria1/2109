import { Check, Minus } from "lucide-react";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { cn } from "@/lib/utils";

/*
 * The gap (the owner, 1 Nov 2026: "Make it like a website that is
 * representing a new product that resolves problem that people don't have
 * solution to"). What students use today, each fair to what it does well, and
 * the one thing none of them does: know your goal and your Thursday at the
 * same time. Every Saekhi tick works in the beta today. Never "no
 * competitors" (the positioning skill): the others are named by kind and
 * given their due. Since 1 Nov 2026 a quiet table on a frosted pane over
 * pooled sunrise light, with Saekhi's column lit from behind.
 */

type Cell = "yes" | "no" | string;
const TOOLS = ["Calendar", "Chatbot", "Course app", "Saekhi"] as const;
const ROWS: { what: string; cells: [Cell, Cell, Cell, Cell] }[] = [
  { what: "Knows your goal", cells: ["no", "if you tell it", "one subject", "yes"] },
  { what: "Knows your week", cells: ["if you type it", "no", "no", "yes"] },
  { what: "Catches things as they arrive", cells: ["no", "no", "no", "yes"] },
  { what: "Plans today without being asked", cells: ["no", "no", "no", "yes"] },
  { what: "Teaches the step, then tests you", cells: ["no", "if you ask", "yes", "yes"] },
  { what: "Brings back what you'd forget", cells: ["no", "no", "some", "yes"] },
];

function Mark({ c, ours }: { c: Cell; ours: boolean }) {
  if (c === "yes")
    return (
      <span className={cn("mx-auto grid h-6 w-6 place-items-center rounded-full", ours ? "bg-primary text-white" : "bg-foreground/[0.07] text-foreground/70")}>
        <Check className="h-3.5 w-3.5" strokeWidth={3} aria-hidden="true" />
        <span className="sr-only">yes</span>
      </span>
    );
  if (c === "no")
    return (
      <span className="mx-auto grid h-6 w-6 place-items-center text-muted-foreground/40">
        <Minus className="h-4 w-4" aria-hidden="true" />
        <span className="sr-only">no</span>
      </span>
    );
  return <span className="block text-center text-[0.72rem] leading-tight text-muted-foreground sm:text-[0.85rem]">{c}</span>;
}

export function Gap() {
  return (
    <section id="gap" className="lazy-section section overflow-x-clip" aria-labelledby="gap-title">
      <div className="container">
        <SectionHead
          center
          eyebrow="The gap"
          title={
            <span id="gap-title">
              Everything you use does one part. <span className="accent-word">Nothing joins them up.</span>
            </span>
          }
          lede="Your calendar doesn't know your goal. A chatbot doesn't know your week. A course app doesn't know you have a quiz on Thursday. Saekhi is the piece in between: it knows both, and keeps them moving together."
        />

        <div className="relative isolate mx-auto mt-14 max-w-5xl">
          <div aria-hidden="true" className="pool pool-sun -left-24 -top-16 h-80 w-80" />
          <div aria-hidden="true" className="pool -bottom-20 -right-24 h-96 w-[28rem]" />
        <Reveal className="frost overflow-hidden rounded-[1.75rem] px-3 pb-3 pt-6 sm:px-8 sm:pb-6 sm:pt-8">
          <table className="w-full table-fixed border-separate border-spacing-0 text-left text-[0.88rem] sm:text-base">
            <caption className="sr-only">What each kind of app does, and what Saekhi does</caption>
            <thead>
              <tr>
                <th scope="col" className="w-[30%] pb-4 sm:w-[34%]" />
                {TOOLS.map((t) => (
                  <th
                    key={t}
                    scope="col"
                    className={cn(
                      "pb-4 text-center text-[0.7rem] font-medium leading-tight sm:text-sm",
                      t === "Saekhi"
                        ? "rounded-t-2xl bg-[linear-gradient(180deg,hsl(var(--dawn)/0.45),hsl(var(--dawn)/0.2))] pt-4 font-display text-[1.05rem] text-indigo sm:text-xl"
                        : "text-muted-foreground",
                    )}
                  >
                    {t}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {ROWS.map((r, i) => (
                <tr key={r.what}>
                  <th scope="row" className="border-t py-3.5 pr-2 font-normal leading-snug sm:py-4 sm:pr-4">
                    {r.what}
                  </th>
                  {r.cells.map((c, k) => {
                    const ours = k === 3;
                    return (
                      <td
                        key={k}
                        className={cn(
                          "border-t px-1 py-3.5 sm:px-2 sm:py-4",
                          ours && "border-t-white/70 bg-[hsl(var(--dawn)/0.2)]",
                          ours && i === ROWS.length - 1 && "rounded-b-2xl",
                        )}
                      >
                        <Mark c={c} ours={ours} />
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </Reveal>
        </div>
        <p className="mt-5 text-center text-sm text-muted-foreground">Every Saekhi tick works in the beta today.</p>
      </div>
    </section>
  );
}
