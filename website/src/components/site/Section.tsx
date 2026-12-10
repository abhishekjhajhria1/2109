import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/**
 * A section's headline and the one line under it (.sec-head in index.css),
 * as the home page's sections open. The label above the headline went with
 * the film's look on 10 Dec 2026: the headline says it. Nothing hides it
 * until a script runs.
 */
export function SectionHead({
  title,
  lede,
  id,
  className,
  eyebrow,
}: {
  title: ReactNode;
  lede?: ReactNode;
  id?: string;
  className?: string;
  /** @deprecated Until each page is redrawn (10 Dec 2026): the headline says it. */
  eyebrow?: string;
}) {
  return (
    <header className={cn("sec-head", className)}>
      {eyebrow && <p className="kick mb-4">{eyebrow}</p>}
      <h2 id={id} className="h-section">
        {title}
      </h2>
      {lede && <p className="lede">{lede}</p>}
    </header>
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
