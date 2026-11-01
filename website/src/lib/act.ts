/**
 * Tells the student who lives on the page (Student.tsx) that something
 * happened, so it can act it out: a new problem line in the hero, a chip
 * landing in Today, a tab picked, the reader joining the list. A window
 * event, so the sections that send it never load the student's code, and
 * nothing happens when the student is not there. The last of each kind is
 * kept, so a student that arrives late still knows the page's state.
 */
export type Act =
  | { kind: "pain"; i: number }
  | { kind: "caught"; label: string }
  | { kind: "tab"; id: string }
  | { kind: "joined" };

export const ACT = "saekhi:act";
export const lastAct: { [K in Act["kind"]]?: Extract<Act, { kind: K }> } = {};

export function act(a: Act) {
  if (typeof window === "undefined") return;
  (lastAct as Record<string, Act>)[a.kind] = a;
  window.dispatchEvent(new CustomEvent<Act>(ACT, { detail: a }));
}
