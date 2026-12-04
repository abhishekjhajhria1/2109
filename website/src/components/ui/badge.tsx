import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/**
 * Where a thing stands, said plainly (the owner, 30 Oct 2026: "instead of
 * coming show what works now and on what we are working (the cloud ai)").
 * - live: works in the beta today.
 * - building: being built right now - the cloud AI.
 * - next: planned and not started. Never a date for either of the last two.
 * Since 4 Dec 2026 in the film's marks, as small capitals: what works is done,
 * a gold dot; what is being built or comes next is not yet, a hollow ivory
 * ring (brighter for what is being built now).
 */
export type State = "live" | "building" | "next";

const LABEL: Record<State, string> = { live: "Works now", building: "Building now", next: "Next" };

export function Status({ state = "live", className }: { state?: State; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex shrink-0 items-center gap-2 whitespace-nowrap text-[10.5px] font-medium uppercase leading-none tracking-[0.2em]",
        state === "live" && "text-gold",
        state === "building" && "text-muted-foreground",
        state === "next" && "text-faint",
        className,
      )}
    >
      <span
        aria-hidden="true"
        className={cn(
          "h-[7px] w-[7px] rounded-full",
          state === "live" && "bg-gold shadow-[0_0_10px_2px_hsl(var(--gold)/0.6)]",
          state === "building" && "shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.8)]",
          state === "next" && "shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.45)]",
        )}
      />
      {LABEL[state]}
    </span>
  );
}

/** A short label in a hairline frame. */
export function Pill({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-2 rounded-[2px] px-3 py-1 text-xs font-medium text-muted-foreground shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.13)]",
        className,
      )}
    >
      {children}
    </span>
  );
}
