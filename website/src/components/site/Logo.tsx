import { useId } from "react";
import { INK, NIB } from "./mark";
import { cn } from "@/lib/utils";

export function Mark({ className }: { className?: string }) {
  return (
    <svg viewBox="-50 -50 100 100" aria-hidden="true" className={className}>
      <path d={INK} fill="currentColor" />
    </svg>
  );
}

/**
 * The S, written by a pen: a mask follows the line the letter is drawn along
 * (NIB) and uncovers the ink behind it. Without scripts, or with reduced
 * motion, the letter is simply there.
 */
export function WrittenMark({ className }: { className?: string }) {
  const id = useId().replace(/:/g, "");
  return (
    <svg viewBox="-50 -50 100 100" aria-hidden="true" className={className}>
      <defs>
        <mask id={`pen${id}`} maskUnits="userSpaceOnUse" x="-50" y="-50" width="100" height="100">
          <path d={NIB} className="pen-nib" pathLength={1} fill="none" stroke="white" strokeWidth={16} strokeLinecap="round" />
        </mask>
      </defs>
      <path d={INK} fill="currentColor" mask={`url(#pen${id})`} />
    </svg>
  );
}

export function Logo({ className, write }: { className?: string; write?: boolean }) {
  return (
    <a href="/" className={cn("inline-flex items-center gap-2 font-display text-xl font-semibold tracking-tight", className)}>
      <span className="grid h-8 w-8 place-items-center rounded-[10px] bg-paper text-ink ring-1 ring-ink/10">
        {write ? <WrittenMark className="h-7 w-7" /> : <Mark className="h-7 w-7" />}
      </span>
      Saekhi
    </a>
  );
}
