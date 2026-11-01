import { Reveal } from "@/components/site/Reveal";
import { Hand } from "@/components/site/Notebook";
import { cn } from "@/lib/utils";

/*
 * The gap, right under the first screen (the owner, 1 Nov 2026: "Make it like
 * a website that is representing a new product that resolves problem that
 * people don't have solution to"). What students use today, each fair to what
 * it does well, and the one thing none of them does: know your goal and your
 * Thursday at the same time. Every Saekhi tick works in the beta today.
 * Never "no competitors" (the positioning skill): the others are named by kind
 * and given their due.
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
      <svg viewBox="0 0 24 24" className={cn("mx-auto h-6 w-6", ours ? "text-primary-bright" : "text-live")} fill="none" stroke="currentColor" strokeWidth={3} strokeLinecap="round" strokeLinejoin="round" aria-label="yes">
        <path d="M4 13.5 9.5 19 21 4.5" />
      </svg>
    );
  if (c === "no")
    return (
      <span className="block text-center text-xl leading-none text-muted-foreground/50" aria-label="no">
        –
      </span>
    );
  return <span className="block text-center font-hand text-[0.78rem] leading-tight text-muted-foreground sm:text-[0.95rem]">{c}</span>;
}

export function Gap() {
  return (
    <section id="gap" className="section pt-4 md:pt-8" aria-labelledby="gap-title">
      <div className="container">
        <Reveal className="max-w-3xl">
          <p className="eyebrow">the gap</p>
          <h2 id="gap-title" className="h-section mt-3">
            Everything you use does one part. <span className="accent-word">Nothing joins them up.</span>
          </h2>
          <p className="lede mt-5">
            Your calendar doesn't know your goal. A chatbot doesn't know your week. A course app doesn't know you have a
            quiz on Thursday. Saekhi is the piece in between: it knows both, and keeps them moving together.
          </p>
        </Reveal>

        <Reveal className="mt-12">
          <table className="w-full table-fixed border-separate border-spacing-0 text-left text-[0.9rem] sm:text-base">
            <caption className="sr-only">What each kind of app does, and what Saekhi does</caption>
            <thead>
              <tr>
                <th scope="col" className="w-[30%] pb-4 sm:w-[34%]" />
                {TOOLS.map((t) => (
                  <th
                    key={t}
                    scope="col"
                    className={cn(
                      "pb-4 text-center text-[0.72rem] font-semibold leading-tight sm:text-sm",
                      t === "Saekhi" ? "rounded-t-lg border-x-2 border-t-2 border-foreground bg-surface pt-4 font-display text-base text-primary-bright sm:text-lg" : "text-muted-foreground",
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
                  <th scope="row" className="border-t border-dashed py-3 pr-2 font-medium leading-snug sm:py-3.5 sm:pr-4">
                    {r.what}
                  </th>
                  {r.cells.map((c, k) => {
                    const ours = k === 3;
                    return (
                      <td
                        key={k}
                        className={cn(
                          "border-t border-dashed px-1 py-3 sm:px-2 sm:py-3.5",
                          ours && "border-x-2 border-x-foreground bg-surface",
                          ours && i === ROWS.length - 1 && "rounded-b-lg border-b-2 border-b-foreground",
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
        <Hand tone="pencil" className="mt-3 block text-base">
          every Saekhi tick works in the beta today
        </Hand>
      </div>
    </section>
  );
}
