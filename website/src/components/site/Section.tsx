import type { ReactNode } from "react";
import { Reveal } from "./Reveal";
import { cn } from "@/lib/utils";

/** A section's label, headline and one line under it. */
export function SectionHead({
  eyebrow,
  title,
  lede,
  center,
  className,
}: {
  eyebrow: string;
  title: ReactNode;
  lede?: ReactNode;
  center?: boolean;
  className?: string;
}) {
  return (
    <Reveal className={cn("max-w-3xl", center && "mx-auto text-center", className)}>
      <p className="eyebrow">{eyebrow}</p>
      <h2 className="h-section mt-4">{title}</h2>
      {lede && <p className="lede mt-5">{lede}</p>}
    </Reveal>
  );
}

/** A numbered link to a source at the foot of the page. */
export function Ref({ n }: { n: number }) {
  return (
    <sup>
      <a href={`#s${n}`} className="ref" aria-label={`Source ${n}`}>
        {n}
      </a>
    </sup>
  );
}
