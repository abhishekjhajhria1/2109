import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/**
 * Where a thing stands, said plainly (the owner, 30 Oct 2026: "instead of
 * coming show what works now and on what we are working (the cloud ai)").
 * - live: works in the beta today.
 * - building: being built right now - the cloud AI. Its dot keeps working.
 * - next: planned and not started. Never a date for either of the last two.
 */
export type State = "live" | "building" | "next";

const LABEL: Record<State, string> = { live: "Works now", building: "Building now", next: "Next" };

export function Status({ state = "live", className }: { state?: State; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex shrink-0 items-center gap-1.5 whitespace-nowrap rounded-full border px-2 py-0.5 text-[0.7rem] font-semibold uppercase tracking-wider",
        state === "live" && "border-live/40 text-live",
        state === "building" && "border-coming/50 bg-coming/10 text-coming",
        state === "next" && "border-border text-muted-foreground",
        className,
      )}
    >
      <span aria-hidden="true" className="relative flex h-1.5 w-1.5">
        {state === "building" && (
          <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-coming opacity-70 motion-reduce:animate-none" />
        )}
        <span
          className={cn(
            "relative inline-flex h-1.5 w-1.5 rounded-full",
            state === "live" && "bg-live",
            state === "building" && "bg-coming",
            state === "next" && "ring-[1.5px] ring-muted-foreground",
          )}
        />
      </span>
      {LABEL[state]}
    </span>
  );
}

export function Pill({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-2 rounded-full border bg-surface/70 px-3 py-1 text-xs font-medium text-muted-foreground",
        className,
      )}
    >
      {children}
    </span>
  );
}
