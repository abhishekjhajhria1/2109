import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/** Live: works in the beta today. Coming: being built, never with a date. */
export function Status({ coming, className }: { coming?: boolean; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex shrink-0 items-center gap-1.5 rounded-full border px-2 py-0.5 text-[0.7rem] font-semibold uppercase tracking-wider",
        coming ? "border-coming/40 text-coming" : "border-live/40 text-live",
        className,
      )}
    >
      <span
        aria-hidden="true"
        className={cn("h-1.5 w-1.5 rounded-full", coming ? "ring-[1.5px] ring-coming" : "bg-live")}
      />
      {coming ? "Coming" : "Live"}
    </span>
  );
}

export function Pill({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-2 rounded-full border bg-surface/70 px-3 py-1 text-xs font-medium text-muted-foreground backdrop-blur",
        className,
      )}
    >
      {children}
    </span>
  );
}
