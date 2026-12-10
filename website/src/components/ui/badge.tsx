/**
 * Where a thing stands, said plainly (the owner, 30 Oct 2026: "instead of
 * coming show what works now and on what we are working (the cloud ai)").
 * - live: works in the beta today.
 * - building: being built right now - the cloud AI.
 * - next: planned and not started. Never a date for either of the last two,
 *   and never the word "Coming" (positioning).
 * Since 10 Dec 2026 the words with a small square beside them (.st in
 * index.css): a filled mint-ink square for what works, a butter-ink outline
 * for what is being built, a rule-coloured outline for what comes next. The
 * words say it; the square only repeats them. `end` adds the full stop, for a
 * status that closes a label's sentence.
 */
export type State = "live" | "building" | "next";

export const LABEL: Record<State, string> = { live: "Works now", building: "Building now", next: "Next" };

/** A status from its words, as content files write it ("Works now", "Building now", "Next"). */
export function stateOf(words: string): State {
  if (words === "Works now") return "live";
  if (words === "Building now") return "building";
  if (words === "Next") return "next";
  throw new Error(`not a status: ${words}`);
}

export function Status({ state = "live", end, className }: { state?: State; end?: boolean; className?: string }) {
  return (
    <span className={className ? `st ${className}` : "st"} data-s={state === "live" ? "now" : state}>
      {LABEL[state]}
      {end && "."}
    </span>
  );
}
