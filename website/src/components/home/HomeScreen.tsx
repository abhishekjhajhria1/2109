import { CalendarDays, Mic, PenLine, ScreenShare, Square, AudioLines } from "lucide-react";
import { Status } from "@/components/ui/badge";
import { Mark } from "@/components/site/Logo";
import { Phone } from "@/components/site/Phone";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";

/*
 * Saekhi on the home screen (the owner, 30 Oct 2026: "add that widgets part
 * too"). The three widgets are the app's own (Glance.kt: Widget, Sky, Say);
 * what each shows is what its picker description promises (strings.xml). The
 * Today widget carries the sentence the core wrote for today and the size of
 * the work, as the real Today screen does; the landscape is that screen's own
 * painting. A calendar widget is not built: it is the app's next step, and
 * says Next.
 */

const PIECES = [
  { title: "Today", body: "What is waiting today, and three keys to keep something: say it, record the room, or write it." },
  { title: "Your landscape", body: "A tree for everything on your paths, grown as you learn it, and the moon for how much you'd recall now." },
  { title: "Say it", body: "One key: say a thought, keep the words." },
  { title: "Shortcuts", body: "Hold Saekhi's icon for Say, Room and Write." },
  { title: "Quick Settings tiles", body: "Capture, and Keep the screen, one swipe down from anywhere." },
];

function Key({ icon: Icon, label }: { icon: typeof Mic; label: string }) {
  return (
    <span className="flex flex-1 flex-col items-center gap-1 rounded-xl bg-ink/5 py-1.5 text-[9px] font-semibold text-ink">
      <Icon className="h-3.5 w-3.5" aria-hidden="true" />
      {label}
    </span>
  );
}

function AppIcon({ tone }: { tone: string }) {
  return <span className="block aspect-square w-full rounded-[22%]" style={{ background: tone }} />;
}

function Home() {
  return (
    <div className="flex h-full flex-col bg-[radial-gradient(120%_80%_at_20%_0%,hsl(228_55%_42%),hsl(255_35%_22%)_55%,hsl(230_35%_10%))] px-3 pb-3 pt-9 text-white">
      <p className="text-center font-app text-[40px] font-medium leading-none tabular-nums">18:05</p>
      <p className="mt-1 text-center text-[10px] text-white/70">Wednesday 2 September</p>

      {/* Today */}
      <div className="mt-4 rounded-[20px] bg-paper p-3 text-ink shadow-lg">
        <div className="flex items-center gap-1.5 text-[9px] font-semibold uppercase tracking-[0.12em] text-ink-soft">
          <span className="grid h-3.5 w-3.5 place-items-center rounded-[4px] bg-ink text-paper">
            <Mark className="h-3 w-3" />
          </span>
          Today
        </div>
        <p className="mt-1.5 font-serif text-[14px] leading-snug">You keep missing Factors and multiples.</p>
        <p className="mt-0.5 text-[10px] text-ink-soft">10 cards · 5 min</p>
        <div className="mt-2 flex gap-1.5">
          <Key icon={Mic} label="Say" />
          <Key icon={AudioLines} label="Room" />
          <Key icon={PenLine} label="Write" />
        </div>
      </div>

      {/* The landscape: the Today screen's own painting */}
      <div className="mt-2.5 overflow-hidden rounded-[20px] shadow-lg">
        <img
          src="/assets/shots/today-light.webp"
          alt=""
          width={540}
          height={1199}
          loading="lazy"
          decoding="async"
          className="h-[92px] w-full object-cover object-top"
        />
      </div>

      <div className="mt-2.5 grid grid-cols-4 gap-2.5">
        <span className="grid aspect-square place-items-center rounded-[20px] bg-paper text-ink shadow-lg">
          <span className="flex flex-col items-center gap-0.5 text-[8px] font-semibold">
            <Mic className="h-4 w-4" aria-hidden="true" />
            Say it
          </span>
        </span>
        <span className="flex flex-col items-center gap-1">
          <span className="grid aspect-square w-full place-items-center rounded-[22%] bg-paper text-ink">
            <Mark className="h-6 w-6" />
          </span>
          <span className="text-[8px] text-white/80">Saekhi</span>
        </span>
        <span className="flex flex-col items-center gap-1">
          <AppIcon tone="hsl(150 40% 45%)" />
          <span className="text-[8px] text-white/80">Chat</span>
        </span>
        <span className="flex flex-col items-center gap-1">
          <AppIcon tone="hsl(12 70% 58%)" />
          <span className="text-[8px] text-white/80">Mail</span>
        </span>
      </div>

      <div className="mt-auto grid grid-cols-4 gap-2.5 rounded-[22px] bg-white/10 p-2">
        {["hsl(205 60% 55%)", "hsl(40 80% 60%)", "hsl(280 40% 60%)", "hsl(0 0% 85%)"].map((t) => (
          <AppIcon key={t} tone={t} />
        ))}
      </div>
    </div>
  );
}

export function HomeScreen() {
  return (
    <section id="widgets" className="lazy-section band-ink section overflow-x-clip border-y" aria-labelledby="widgets-title">
      <div className="container">
        <div className="grid items-center gap-14 lg:grid-cols-[minmax(0,1fr)_auto] lg:gap-20">
          <div>
            <SectionHead
              eyebrow="On your home screen"
              title={<span id="widgets-title">Saekhi, without opening Saekhi.</span>}
              lede="Widgets, shortcuts and tiles keep today, your landscape and a way to keep anything one touch away."
            />
            <ul className="mt-10 space-y-3">
              {PIECES.map((p, i) => (
                <Reveal as="li" key={p.title} delay={i * 60} className="flex items-start gap-4 rounded-2xl border bg-surface/60 p-4">
                  <span className="min-w-0 flex-1">
                    <span className="block font-semibold">{p.title}</span>
                    <span className="mt-0.5 block text-sm leading-relaxed text-muted-foreground">{p.body}</span>
                  </span>
                  <Status />
                </Reveal>
              ))}
              <Reveal as="li" delay={PIECES.length * 60} className="rounded-2xl border border-dashed p-4">
                <div className="flex items-start gap-4">
                  <CalendarDays className="mt-0.5 h-5 w-5 shrink-0 text-muted-foreground" aria-hidden="true" />
                  <span className="min-w-0 flex-1">
                    <span className="block font-semibold">A calendar widget</span>
                    <span className="mt-0.5 block text-sm leading-relaxed text-muted-foreground">
                      Your day's plan and the dates Saekhi found, on a calendar on your home screen. The app's next step.
                    </span>
                  </span>
                  <Status state="next" />
                </div>
              </Reveal>
            </ul>
          </div>

          <Reveal delay={120} className="relative mx-auto w-[280px] sm:w-[310px]">
            <div aria-hidden="true" className="absolute -inset-10 -z-10 bg-[radial-gradient(closest-side,hsl(228_70%_55%/0.35),transparent)]" />
            <Phone>
              <Home />
            </Phone>
            <div className="mx-auto mt-5 w-fit rounded-2xl bg-paper p-2 text-ink shadow-phone">
              <p className="px-2 pb-1 pt-0.5 text-[9px] font-semibold uppercase tracking-[0.12em] text-ink-soft">Quick Settings</p>
              <div className="flex gap-1.5">
                {[
                  [Square, "Capture"],
                  [ScreenShare, "Keep the screen"],
                ].map(([Icon, label]) => {
                  const I = Icon as typeof Square;
                  return (
                    <span key={label as string} className="flex items-center gap-1.5 rounded-full bg-primary px-3 py-1.5 text-[10px] font-semibold text-white">
                      <I className="h-3 w-3" aria-hidden="true" />
                      {label as string}
                    </span>
                  );
                })}
              </div>
            </div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
