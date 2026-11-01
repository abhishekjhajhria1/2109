import { BookMarked, Camera, FileText, Image, Link2, Mail, MessageCircle, Mic, Power, ScanLine, type LucideIcon } from "lucide-react";
import { Playground } from "@/components/site/Playground";

/**
 * Try it: right under the headline, the app's own moments to play with
 * (Playground.tsx), then everything that can be handed to Saekhi from another
 * app. Its own small file, loaded after the first screen like the sections
 * below it, so the headline never waits for it.
 */
export function Try() {
  return (
    <section id="try" className="lazy-section relative isolate overflow-x-clip pb-6 scroll-mt-24" aria-label="Try Saekhi here">
      <div aria-hidden="true" className="pool -left-24 top-24 h-[28rem] w-[28rem]" />
      <div aria-hidden="true" className="pool pool-dusk -right-24 top-40 h-[30rem] w-[30rem]" />
      <div className="container text-center">
        <Playground />
      </div>
      <WaysIn />
    </section>
  );
}

/** Everything that can be handed to Saekhi from another app - each works in the beta today. */
const WAYS: { icon: LucideIcon; label: string }[] = [
  { icon: MessageCircle, label: "Messages" },
  { icon: Image, label: "Screenshots" },
  { icon: Camera, label: "Photos of notices" },
  { icon: FileText, label: "PDFs" },
  { icon: Link2, label: "Links" },
  { icon: Mic, label: "Things you say" },
  { icon: ScanLine, label: "Scanned pages" },
  { icon: Mail, label: "Emails" },
  { icon: BookMarked, label: "Bookmarks" },
  { icon: Power, label: "The screen, from the power button" },
];

function WaysIn() {
  const row = (hidden?: boolean) => (
    <ul className="flex shrink-0 gap-3 pr-3" aria-hidden={hidden || undefined}>
      {WAYS.map(({ icon: I, label }) => (
        <li key={label} className="liquid flex items-center gap-2 whitespace-nowrap rounded-full px-4 py-2 text-sm text-foreground/80">
          <I className="h-4 w-4 text-primary" aria-hidden="true" />
          {label}
        </li>
      ))}
    </ul>
  );
  return (
    <div className="enter relative mt-20 md:mt-24" style={{ ["--i" as string]: 14 }}>
      <p className="text-center text-[0.72rem] font-medium uppercase tracking-[0.2em] text-muted-foreground">
        Hand Saekhi anything, from any app
      </p>
      <div className="fade-x mt-6 overflow-hidden py-2">
        <div className="marquee flex w-max">
          {row()}
          {row(true)}
        </div>
      </div>
    </div>
  );
}
