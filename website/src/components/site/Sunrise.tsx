import { useId } from "react";
import { cn } from "@/lib/utils";

/**
 * The sunrise behind a page's first screen, from the light page (1 Nov-3 Dec
 * 2026). No page draws it since 4 Dec 2026, when every page took the home
 * page's film look (a still from the film under each page's headline, Page.tsx)
 * and its CSS went from index.css; only the old home sections nothing renders
 * (Hero.tsx, Join.tsx) still import it.
 */
export function Sunrise({ className, rings = true }: { className?: string; rings?: boolean }) {
  const id = useId().replace(/:/g, "");
  return (
    <div aria-hidden="true" className={cn("sunrise", className)}>
      <div className="sunrise-sky" />
      {rings && (
        <svg className="absolute inset-x-0 top-0 h-full w-full" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMin slice">
          <defs>
            <radialGradient id={`ring${id}`} cx="800" cy="0" r="1100" gradientUnits="userSpaceOnUse">
              <stop offset="0.15" stopColor="#fff" stopOpacity="0.9" />
              <stop offset="0.75" stopColor="#fff" stopOpacity="0.25" />
              <stop offset="1" stopColor="#fff" stopOpacity="0" />
            </radialGradient>
          </defs>
          <g fill="none" stroke={`url(#ring${id})`} strokeWidth="1">
            {[180, 300, 440, 600, 780, 980].map((r) => (
              <circle key={r} cx="800" cy="-60" r={r} />
            ))}
          </g>
        </svg>
      )}
      <div className="sunrise-fade" />
    </div>
  );
}

/** The sun over the line, drawn small and fine above a headline, with the horizon running out either side. */
export function Ornament({ className }: { className?: string }) {
  const id = useId().replace(/:/g, "");
  return (
    <svg viewBox="0 0 240 40" aria-hidden="true" className={cn("h-8 w-48", className)} fill="none" stroke="currentColor" strokeLinecap="round">
      <defs>
        <linearGradient id={`l${id}`} x1="0" x2="1">
          <stop offset="0" stopColor="currentColor" stopOpacity="0" />
          <stop offset="1" stopColor="currentColor" stopOpacity="1" />
        </linearGradient>
        <linearGradient id={`r${id}`} x1="1" x2="0">
          <stop offset="0" stopColor="currentColor" stopOpacity="0" />
          <stop offset="1" stopColor="currentColor" stopOpacity="1" />
        </linearGradient>
      </defs>
      <path d="M8 30 H96" stroke={`url(#l${id})`} strokeWidth="1.4" />
      <path d="M144 30 H232" stroke={`url(#r${id})`} strokeWidth="1.4" />
      <path d="M100 30 H140" strokeWidth="1.6" />
      <path d="M106 30 a14 14 0 0 1 28 0" strokeWidth="1.8" />
      <path d="M113 30 a7 7 0 0 1 14 0" strokeWidth="1.4" opacity="0.7" />
      <path d="M120 8 v5 M104 14 l3.2 3.2 M136 14 l-3.2 3.2 M96 24 h4 M140 24 h4" strokeWidth="1.6" opacity="0.85" />
      <path d="M110 36 H130" strokeWidth="1.2" opacity="0.6" />
    </svg>
  );
}
