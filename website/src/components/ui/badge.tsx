import { cn } from "@/lib/utils";

/**
 * Where a thing stands, said plainly (the owner, 30 Oct 2026: "instead of
 * coming show what works now and on what we are working (the cloud ai)").
 * - live: works in the beta today.
 * - building: being built right now - the cloud AI.
 * - next: planned and not started. Never a date for either of the last two.
 * Since 10 Dec 2026 a small pastel pill with an ink outline (.pill in
 * index.css): mint with a check for what works, butter with a half-filled
 * dot for what is being built, and a plain white pill with an open ring for
 * what comes next. The words say it; the mark only repeats them.
 */
export type State = "live" | "building" | "next";

const LABEL: Record<State, string> = { live: "Works now", building: "Building now", next: "Next" };

export function Status({ state = "live", className }: { state?: State; className?: string }) {
  return (
    <span
      className={cn(
        "pill shrink-0",
        state === "live" && "bg-pastel-mint",
        state === "building" && "bg-pastel-butter",
        state === "next" && "bg-surface",
        className,
      )}
    >
      <svg aria-hidden="true" viewBox="0 0 12 12" className="h-[11px] w-[11px]" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
        {state === "live" && <path d="M2.5 6.2l2.3 2.3 4.7-5" />}
        {state === "building" && (
          <>
            <circle cx="6" cy="6" r="4.2" />
            <path d="M6 1.8a4.2 4.2 0 0 1 0 8.4Z" fill="currentColor" stroke="none" />
          </>
        )}
        {state === "next" && <circle cx="6" cy="6" r="4.2" />}
      </svg>
      {LABEL[state]}
    </span>
  );
}
