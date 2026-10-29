import { INK } from "./mark";
import { cn } from "@/lib/utils";

export function Mark({ className }: { className?: string }) {
  return (
    <svg viewBox="-50 -50 100 100" aria-hidden="true" className={className}>
      <path d={INK} fill="currentColor" />
    </svg>
  );
}

export function Logo({ className }: { className?: string }) {
  return (
    <a href="/" className={cn("inline-flex items-center gap-2 font-display text-lg font-bold tracking-tight", className)}>
      <span className="grid h-8 w-8 place-items-center rounded-[10px] bg-paper text-ink">
        <Mark className="h-7 w-7" />
      </span>
      Saekhi
    </a>
  );
}
