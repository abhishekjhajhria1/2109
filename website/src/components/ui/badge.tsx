import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/**
 * Where a thing stands, said plainly (the owner, 30 Oct 2026: "instead of
 * coming show what works now and on what we are working (the cloud ai)").
 * - live: works in the beta today.
 * - building: being built right now - the cloud AI. Its dot keeps working.
 * - next: planned and not started. Never a date for either of the last two.
 * Since 1 Nov 2026 a small chip with a dot, as on sarvam.ai.
 */
export type State = "live" | "building" | "next";

const LABEL: Record<State, string> = { live: "Works now", building: "Building now", next: "Next" };

export function Status({ state = "live", className }: { state?: State; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex shrink-0 items-center gap-1.5 whitespace-nowrap rounded-full border px-2.5 py-1 text-[0.72rem] font-medium leading-none",
        state === "live" && "border-live/25 bg-live/[0.07] text-live",
        state === "building" && "border-coming/30 bg-coming/[0.08] text-coming",
        state === "next" && "border-border bg-surface-2/60 text-muted-foreground",
        className,
      )}
    >
      {state === "building" ? (
        <span aria-hidden="true" className="relative flex h-1.5 w-1.5">
          <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-coming opacity-70 motion-reduce:animate-none" />
          <span className="relative inline-flex h-1.5 w-1.5 rounded-full bg-coming" />
        </span>
      ) : (
        <span aria-hidden="true" className={cn("h-1.5 w-1.5 rounded-full", state === "live" ? "bg-live" : "border border-muted-foreground")} />
      )}
      {LABEL[state]}
    </span>
  );
}

export function Pill({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <span className={cn("liquid inline-flex items-center gap-2 rounded-full px-3 py-1 text-xs font-medium text-muted-foreground", className)}>
      {children}
    </span>
  );
}
