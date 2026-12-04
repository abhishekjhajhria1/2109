import { INK } from "./mark";

/** The S (ADR-0144), in the colour of the words around it. */
export function Mark({ className }: { className?: string }) {
  return (
    <svg viewBox="-50 -50 100 100" aria-hidden="true" className={className}>
      <path d={INK} fill="currentColor" />
    </svg>
  );
}
