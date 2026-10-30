import { cn } from "@/lib/utils";

/**
 * Saekhi Horizon's mark: a sun coming up over the line where the road meets
 * the sky (the owner chose the name on 30 Oct 2026). The Path in the app
 * already changes character at its horizon (ADR-0039); Horizon is the part of
 * Saekhi that looks past it.
 */
export function HorizonMark({ className }: { className?: string }) {
  return (
    <svg
      viewBox="0 0 24 24"
      className={cn("h-4 w-4", className)}
      fill="none"
      stroke="currentColor"
      strokeWidth={1.8}
      strokeLinecap="round"
      aria-hidden="true"
    >
      <path d="M2.5 16.5h19" />
      <path d="M6.5 16.5a5.5 5.5 0 0 1 11 0" />
      <path d="M12 5.5v2M5.8 8.3l1.4 1.4M18.2 8.3l-1.4 1.4M6 20h12" opacity={0.55} />
    </svg>
  );
}
