import { AudioLines, Mic, PenLine, ScreenShare, Square } from "lucide-react";
import { Status } from "@/components/ui/badge";
import { Mark } from "@/components/site/Logo";
import { Phone } from "@/components/site/Phone";
import { Plate } from "@/components/site/Plate";
import { SectionHead } from "@/components/site/Section";

/*
 * Saekhi on the home screen (the owner, 30 Oct 2026: "add that widgets part
 * too"). The four widgets are the app's own (Glance.kt: Widget, Sky, Say;
 * CalendarGlance.kt, ADR-0146, declared in AndroidManifest.xml with the
 * others); what each shows is what its picker description promises
 * (strings.xml). The Today widget carries the sentence the core wrote for
 * today and the size of the work, as the real Today screen does. The
 * calendar widget, "Your days", draws today's plan from now on, then what is
 * dated in the week ahead, as plain lines: the time quiet, a class or the gym
 * in bold (CalendarGlance.drawCalendar). Until 10 Dec 2026 this page said the
 * calendar widget was Next; it has been in the build since ADR-0146.
 *
 * Since 10 Dec 2026 in Plates (dec-site-plates): the pieces are rows between
 * hairlines, each with its status; the phone hangs on rose (catching's fill
 * on the home page), its wallpaper the day's bands (.dayfield) and its
 * widgets sheets with a hairline. The app icons wear the five fills. The
 * landscape (the Sky widget) is listed and not drawn: its picture is painted
 * by the app (design/sky.dart) and no plate of it is cut yet.
 */

const PIECES = [
  { title: "Today", body: "What is waiting today, and three keys to keep something: say it, record the room, or write it." },
  { title: "Your landscape", body: "A tree for everything on your paths, grown as you learn it, and the moon for how much you'd recall now." },
  { title: "A calendar widget", body: "Today's plan, classes and gym, then what's due in the week ahead." },
  { title: "Say it", body: "One key: say a thought, keep the words." },
  { title: "Shortcuts", body: "Hold Saekhi's icon for Say it, Record and Write." },
  { title: "Quick Settings tiles", body: "Capture, and Keep the screen, one swipe down from anywhere." },
];

/** The wallpaper: a day from waking to late, each kind's fill as tall as its hours, bare where the day is free (as the home's hero field). */
const FIELD: [string, number][] = [
  ["peach", 1],
  ["", 0.6],
  ["sky", 2],
  ["butter", 0.5],
  ["", 1.2],
  ["mint", 2],
  ["", 0.5],
  ["rose", 1],
  ["butter", 0.7],
  ["mint", 1.2],
  ["", 0.8],
];

function Key({ icon: Icon, label }: { icon: typeof Mic; label: string }) {
  return (
    <span className="flex flex-1 flex-col items-center gap-1 rounded-xl bg-surface-2 py-1.5 text-[9px] font-semibold">
      <Icon className="h-3.5 w-3.5" aria-hidden="true" />
      {label}
    </span>
  );
}

/** Another app's icon, in one of the five fills, with its name under it. */
function AppIcon({ on, name }: { on: string; name: string }) {
  return (
    <span className="flex flex-col items-center gap-1">
      <span className="block aspect-square w-full rounded-[22%] border" style={{ background: `hsl(var(--${on}))` }} />
      <span className="text-[8px] font-medium">{name}</span>
    </span>
  );
}

/** The calendar widget's lines: today from now on, then the week ahead. */
const DAYS: { time: string; title: string; bold?: boolean }[] = [
  { time: "18:30", title: "Gym", bold: true },
  { time: "20:00", title: "Lab record" },
];
const AHEAD: [string, string][] = [
  ["Fri", "Quiz"],
  ["Mon", "Essay due"],
];

function Home() {
  return (
    <div className="home-screen relative isolate flex h-full flex-col px-3 pb-3 pt-9">
      <div className="dayfield" aria-hidden="true">
        {FIELD.map(([f, w], n) => (
          <i key={n} style={{ ["--f" as string]: f ? `var(--${f})` : "var(--background)", flexGrow: w }} />
        ))}
      </div>
      <div className="text-center text-[40px] font-medium leading-none tabular-nums">18:05</div>
      <div className="mt-1 text-center text-[10px] font-medium text-muted-foreground">Wednesday 2 September</div>

      {/* Today */}
      <div className="mt-4 rounded-[20px] border bg-surface p-3">
        <div className="flex items-center gap-1.5 text-[9.5px] font-semibold text-muted-foreground">
          <span className="grid h-3.5 w-3.5 place-items-center rounded-[4px] bg-foreground text-background">
            <Mark className="h-3 w-3" />
          </span>
          Today
        </div>
        <div className="mt-1.5 font-display text-[15px] leading-[1.1]">You keep missing Factors and multiples.</div>
        <div className="mt-1 text-[10px] text-muted-foreground">10 cards &middot; 5 min</div>
        <div className="mt-2 flex gap-1.5">
          <Key icon={Mic} label="Say" />
          <Key icon={AudioLines} label="Room" />
          <Key icon={PenLine} label="Write" />
        </div>
      </div>

      {/* Your days: the calendar widget */}
      <div className="mt-2.5 rounded-[20px] border bg-surface px-3 py-2.5 text-[10px] leading-[1.5]">
        <div className="font-semibold">Wednesday 2 September</div>
        {DAYS.map((r) => (
          <div key={r.title}>
            <span className="text-muted-foreground">{r.time}</span>&ensp;<span className={r.bold ? "font-semibold" : undefined}>{r.title}</span>
          </div>
        ))}
        <div className="mt-1 text-[9px] font-semibold text-muted-foreground">Coming up</div>
        {AHEAD.map(([when, title]) => (
          <div key={title}>
            <span className="text-muted-foreground">{when}</span>&ensp;{title}
          </div>
        ))}
      </div>

      <div className="mt-2.5 grid grid-cols-4 gap-2.5">
        <span className="grid aspect-square place-items-center rounded-[20px] border bg-surface">
          <span className="flex flex-col items-center gap-0.5 text-[8px] font-semibold">
            <Mic className="h-4 w-4" aria-hidden="true" />
            Say it
          </span>
        </span>
        <span className="flex flex-col items-center gap-1">
          <span className="grid aspect-square w-full place-items-center rounded-[22%] border bg-surface">
            <Mark className="h-6 w-6" />
          </span>
          <span className="text-[8px] font-medium">Saekhi</span>
        </span>
        <AppIcon on="mint" name="Chat" />
        <AppIcon on="rose" name="Mail" />
      </div>

      <div className="mt-auto grid grid-cols-4 gap-2.5 rounded-[22px] border bg-surface p-2">
        {["sky", "butter", "peach", "mint"].map((f) => (
          <span key={f} className="block aspect-square w-full rounded-[22%]" style={{ background: `hsl(var(--${f}))` }} />
        ))}
      </div>
    </div>
  );
}

/** The two Quick Settings tiles, as the shade shows them. */
function Tiles() {
  return (
    <div className="w-fit rounded-2xl border bg-surface p-2">
      <div className="px-2 pb-1.5 pt-0.5 text-[10px] font-semibold text-muted-foreground">Quick Settings</div>
      <div className="flex gap-1.5">
        {(
          [
            [Square, "Capture"],
            [ScreenShare, "Keep the screen"],
          ] as const
        ).map(([Icon, label]) => (
          <span key={label} className="flex items-center gap-1.5 rounded-full bg-foreground px-3 py-1.5 text-[10.5px] font-semibold text-background">
            <Icon className="h-3 w-3" aria-hidden="true" />
            {label}
          </span>
        ))}
      </div>
    </div>
  );
}

export function HomeScreen() {
  return (
    <section id="widgets" className="lazy-section after overflow-x-clip" aria-labelledby="widgets-title">
      <div className="container">
        <div className="grid items-center gap-12 lg:grid-cols-[minmax(0,6fr)_minmax(0,5fr)] lg:gap-[clamp(48px,6vw,96px)]">
          <div>
            <SectionHead
              id="widgets-title"
              title="Saekhi, without opening Saekhi."
              lede="Widgets, shortcuts and tiles keep today, your landscape and a way to keep anything one touch away."
            />
            <ul className="ledger !mt-[clamp(36px,5vw,56px)]">
              {PIECES.map((p) => (
                <li key={p.title}>
                  <span>
                    {p.title}
                    <Status />
                  </span>
                  <span>{p.body}</span>
                </li>
              ))}
            </ul>
          </div>

          <Plate
            on="rose"
            className="drawn"
            drawn={
              <div className="on-mat" aria-label="Saekhi's widgets on an Android home screen, drawn" role="img">
                <Phone className="w-full">
                  <Home />
                </Phone>
                <Tiles />
              </div>
            }
          />
        </div>
      </div>
    </section>
  );
}
