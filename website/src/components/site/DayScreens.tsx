import type { ReactNode } from "react";
import { ArrowRight, Calendar, Check, MessageCircle, Moon } from "lucide-react";
import type { Screen } from "@/content/home";
import { Notice } from "./Screens";
import { Shot, StatusBar } from "./Phone";
import { cn } from "@/lib/utils";

/*
 * The phone's screen at each moment of the day (DayStory.tsx). Two are real
 * screenshots of the app; the rest are drawn in its own type and colours,
 * because a notification, a lock screen and a share do not screenshot from
 * inside the app. Each is what the beta shows, except "moved" (re-planning,
 * Coming), which is marked so.
 */

/** A lock screen: the clock, the date, and what Saekhi said. */
function Lock({ time, children }: { time: string; children: ReactNode }) {
  return (
    <div className="flex h-full flex-col bg-[linear-gradient(180deg,hsl(230_30%_22%),hsl(230_35%_9%))] text-white">
      <div className="[&>div>span:first-child]:invisible [&_*]:text-white [&_.bg-ink]:bg-white [&_.border-ink\/70]:border-white/70">
        <StatusBar />
      </div>
      <p className="mt-8 text-center font-app text-[44px] font-medium leading-none tracking-tight tabular-nums">{time}</p>
      <p className="mt-1 text-center text-[11px] text-white/70">Thursday 29 October</p>
      <div className="mt-7 space-y-2 px-3 text-ink">{children}</div>
    </div>
  );
}

/** An app screen on paper, with a small heading. */
function App({ kicker, title, children }: { kicker: string; title: string; children: ReactNode }) {
  return (
    <div className="flex h-full flex-col bg-paper">
      <StatusBar />
      <div className="px-5 pt-6">
        <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">{kicker}</p>
        <p className="mt-1 font-serif text-[24px] leading-none tracking-tight">{title}</p>
      </div>
      <div className="mt-4 flex-1 px-4">{children}</div>
    </div>
  );
}

function Chip({ children, strong }: { children: ReactNode; strong?: boolean }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1 rounded-full px-2.5 py-1 text-[11px] font-semibold",
        strong ? "bg-primary text-white" : "border border-ink/15 bg-white text-ink",
      )}
    >
      {children}
    </span>
  );
}

function Row({ when, title, sub, dim, moved }: { when: string; title: string; sub: string; dim?: boolean; moved?: string }) {
  return (
    <li className={cn("flex gap-3 rounded-xl px-3 py-2.5", moved ? "bg-primary/10" : "bg-white", dim && "opacity-50")}>
      <span className="w-10 shrink-0 text-[12px] font-semibold tabular-nums text-primary">
        {moved && <span className="block text-[10px] text-ink-soft line-through">{moved}</span>}
        {when}
      </span>
      <span className="min-w-0">
        <span className="block text-[13px] font-semibold leading-snug">{title}</span>
        <span className="block text-[11px] leading-snug text-ink-soft">{sub}</span>
      </span>
    </li>
  );
}

export function DayScreen({ kind }: { kind: Screen }) {
  switch (kind) {
    case "brief":
      return (
        <Lock time="07:30">
          <Notice title="Good morning" body="Review, about 10 minutes. The lab record is due at 5." time="07:30" />
        </Lock>
      );
    case "catch":
      return (
        <App kicker="Shared from WhatsApp" title="Kept">
          <div className="rounded-2xl bg-white p-3 shadow-[0_6px_18px_-12px_rgb(0_0_0/0.4)]">
            <p className="flex items-center gap-1.5 text-[10px] font-semibold text-chaos-mint">
              <MessageCircle className="h-3 w-3" aria-hidden="true" /> CSE ’27
            </p>
            <p className="mt-1 text-[13px] leading-snug">
              CN quiz shifted to <mark className="rounded bg-scrap px-0.5 text-ink">Thursday 9 am</mark>,{" "}
              <mark className="rounded bg-scrap px-0.5 text-ink">LT-1</mark>
            </p>
          </div>
          <p className="mt-5 text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Found in it</p>
          <div className="mt-2 flex flex-wrap gap-1.5">
            <Chip>
              <Calendar className="h-3 w-3" aria-hidden="true" /> Thu, 09:00
            </Chip>
            <Chip>LT-1</Chip>
          </div>
          <div className="mt-5 flex flex-wrap gap-2">
            <Chip strong>Remind me</Chip>
            <Chip>Add to calendar</Chip>
          </div>
          <p className="mt-6 text-[11px] leading-snug text-ink-soft">Read on this phone. Nothing else in the chat was opened.</p>
        </App>
      );
    case "shot":
      return (
        <App kicker="Your screenshot" title="Kept">
          <div className="overflow-hidden rounded-2xl border border-ink/10 bg-white">
            <div className="bg-chat px-3 py-2 text-[10px] font-semibold text-ink-soft">Placement cell · 10:18</div>
            <p className="px-3 py-3 text-[13px] leading-snug">
              Day 1 shortlist is out. Shortlisted students{" "}
              <mark className="rounded bg-scrap px-0.5 text-ink">report to SAC by 11 am</mark>.
            </p>
          </div>
          <p className="mt-5 text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Found in it</p>
          <div className="mt-2 flex flex-wrap gap-1.5">
            <Chip>
              <Calendar className="h-3 w-3" aria-hidden="true" /> Today, 11:00
            </Chip>
            <Chip>SAC</Chip>
          </div>
          <div className="mt-5">
            <Chip strong>Remind me at 10:45</Chip>
          </div>
          <p className="mt-6 text-[11px] leading-snug text-ink-soft">The words were read on this phone.</p>
        </App>
      );
    case "today":
      return (
        <Shot
          name="today"
          alt="Saekhi's Today: You keep missing Factors and multiples. It stands on something you have not learned yet. Begin review, 10 cards, 5 minutes."
        />
      );
    case "ring":
      return (
        <Lock time="13:00">
          <Notice title="Lab record, due at 5" body="Hand it in at the lab." time="13:00" actions={["Done", "Later"]} />
        </Lock>
      );
    case "moved":
      return (
        <App kicker="Thursday" title="Today">
          <div className="rounded-xl bg-ink px-3 py-2.5 text-[12px] leading-snug text-white">
            Your 4 pm interview moved to 6, so the quiz notes go to 7:30.
          </div>
          <ol className="mt-3 space-y-1.5">
            <Row when="14:00" title="CN quiz" sub="LT-1" dim />
            <Row when="18:00" moved="16:00" title="Interview, round 2" sub="Room 3 · moved" />
            <Row when="19:30" moved="18:00" title="Quiz notes" sub="About 25 minutes" />
            <Row when="21:00" title="Call Mum" sub="Said aloud" />
          </ol>
          <p className="mt-4 inline-flex items-center gap-1.5 rounded-full border border-coming/50 px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-coming">
            <span className="h-1.5 w-1.5 rounded-full ring-[1.5px] ring-coming" aria-hidden="true" /> Coming
          </p>
        </App>
      );
    case "quiet":
      return (
        <div className="flex h-full flex-col items-center bg-[linear-gradient(180deg,hsl(228_40%_96%),hsl(40_33%_97%))]">
          <StatusBar />
          <p className="mt-10 flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.14em] text-ink-soft">
            <Moon className="h-3.5 w-3.5" aria-hidden="true" /> Study mode
          </p>
          <div className="relative mt-6 grid h-40 w-40 place-items-center">
            <svg viewBox="0 0 100 100" className="absolute inset-0 -rotate-90" aria-hidden="true">
              <circle cx="50" cy="50" r="44" fill="none" stroke="hsl(var(--ink) / 0.1)" strokeWidth="6" />
              <circle cx="50" cy="50" r="44" fill="none" stroke="hsl(var(--primary))" strokeWidth="6" strokeLinecap="round" strokeDasharray="276.5" strokeDashoffset="90" />
            </svg>
            <div className="text-center">
              <p className="font-app text-[30px] font-medium tabular-nums leading-none">42:10</p>
              <p className="mt-1 text-[10px] text-ink-soft">quiet until 6:30</p>
            </div>
          </div>
          <p className="mt-6 font-serif text-[20px]">Ratios</p>
          <p className="mt-1 px-8 text-center text-[11px] leading-snug text-ink-soft">
            Alarms and starred contacts still get through.
          </p>
          <span className="mt-6 rounded-full border border-ink/15 px-4 py-1.5 text-[12px] font-semibold">End now</span>
        </div>
      );
    case "recall":
      return <Shot name="review-question" alt="A review card from Saekhi: Expand (a + b) squared, with a Show answer button." />;
    case "lookback":
      return (
        <App kicker="Thursday" title="This evening">
          <ul className="space-y-1.5">
            {["Lab record", "CN quiz", "Interview, round 2"].map((t) => (
              <li key={t} className="flex items-center gap-2 rounded-xl bg-white px-3 py-2 text-[13px]">
                <Check className="h-3.5 w-3.5 text-live" strokeWidth={3} aria-hidden="true" /> {t}
              </li>
            ))}
            <li className="flex items-center gap-2 rounded-xl bg-white px-3 py-2 text-[13px] text-ink-soft">
              <ArrowRight className="h-3.5 w-3.5" aria-hidden="true" /> Quiz notes move to tomorrow
            </li>
          </ul>
          <p className="mt-6 font-serif text-[18px]">How was today?</p>
          {/* The app's three answers (sheets/look_back.dart). */}
          <div className="mt-3 flex gap-2" aria-hidden="true">
            {["Low", "Okay", "Good"].map((m, i) => (
              <span
                key={m}
                className={cn(
                  "flex-1 rounded-full border py-2 text-center text-[12px] font-semibold",
                  i === 2 ? "border-primary bg-primary text-white" : "border-ink/15 bg-white text-ink-soft",
                )}
              >
                {m}
              </span>
            ))}
          </div>
        </App>
      );
  }
}
