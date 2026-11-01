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
  // Written in the margin, like a note to self: a tick, a pencil dot still
  // moving, an arrow - never a pill badge.
  return (
    <span
      className={cn(
        "inline-flex shrink-0 items-center gap-1.5 whitespace-nowrap font-hand text-[1.05rem] font-bold leading-none",
        state === "live" && "text-live",
        state === "building" && "text-coming",
        state === "next" && "text-pencil",
        className,
      )}
    >
      {state === "live" && (
        <svg viewBox="0 0 24 24" className="h-4 w-4" fill="none" stroke="currentColor" strokeWidth={3} strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <path d="M4 13.5 9.5 19 20 5.5" />
        </svg>
      )}
      {state === "building" && (
        <span aria-hidden="true" className="relative flex h-2 w-2">
          <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-coming opacity-70 motion-reduce:animate-none" />
          <span className="relative inline-flex h-2 w-2 rounded-full bg-coming" />
        </span>
      )}
      {state === "next" && <span aria-hidden="true">&rarr;</span>}
      {LABEL[state].toLowerCase()}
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
