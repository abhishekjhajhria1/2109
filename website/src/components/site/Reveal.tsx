import type { CSSProperties, ElementType, ReactNode } from "react";

/**
 * Rises in once it scrolls into view. The observer lives in `entries/boot.ts`;
 * this only marks the element, so the HTML is complete without JavaScript.
 */
export function Reveal({
  as: Tag = "div",
  delay = 0,
  className,
  children,
}: {
  as?: ElementType;
  delay?: number;
  className?: string;
  children: ReactNode;
}) {
  return (
    <Tag data-reveal="" className={className} style={{ "--delay": `${delay}ms` } as CSSProperties}>
      {children}
    </Tag>
  );
}
