import type { ReactNode } from "react";
import { Mark } from "./Logo";
import { StatusBar } from "./Phone";

/*
 * Drawn screens shared by the pages: a notification as Android draws it, and
 * the morning plan the investor note shows. Drawn in the app's own type and
 * colours, because a notification and a lock screen do not screenshot from
 * inside the app. The home page's day is in DayScreens.tsx.
 */

/** One notification as Android draws it, from Saekhi. */
export function Notice({
  title,
  body,
  time = "now",
  actions,
  tag,
}: {
  title: string;
  body: string;
  time?: string;
  actions?: string[];
  tag?: ReactNode;
}) {
  return (
    <div className="rounded-2xl bg-white/90 p-3 shadow-[0_8px_24px_-12px_rgb(0_0_0/0.35)]">
      <div className="flex items-center gap-1.5 text-[10px] text-ink-soft">
        <span className="grid h-4 w-4 place-items-center rounded-[5px] bg-ink text-paper">
          <Mark className="h-3.5 w-3.5" />
        </span>
        Saekhi &middot; {time}
        {tag && <span className="ml-auto">{tag}</span>}
      </div>
      <p className="mt-1 text-[12.5px] font-semibold leading-snug">{title}</p>
      <p className="text-[12px] leading-snug text-ink-soft">{body}</p>
      {actions && (
        <div className="mt-2 flex gap-4 text-[11.5px] font-semibold text-primary">
          {actions.map((a) => (
            <span key={a}>{a}</span>
          ))}
        </div>
      )}
    </div>
  );
}

/** The morning: a brief on the lock screen, then the day in order. */
export function PlanScreen() {
  const rows = [
    ["09:00", "CN lecture", "LT-1"],
    ["14:00", "Quiz", "Revise chapters 3 and 4"],
    ["17:00", "Lab record due", "Hand in at the lab"],
    ["17:30", "Study mode", "One quiet hour"],
  ];
  return (
    <div className="flex h-full flex-col bg-[linear-gradient(180deg,hsl(228_45%_88%),hsl(var(--paper))_55%)]">
      <StatusBar />
      <p className="mt-6 text-center font-app text-[44px] font-medium leading-none tracking-tight">7:30</p>
      <p className="mt-1 text-center text-[11px] text-ink-soft">Thursday 29 October</p>
      <div className="mt-5 px-3">
        <Notice title="Good morning" body="The lab record is due at 5, and there's a quiz at 2." />
      </div>
      <div className="mx-3 mt-3 rounded-2xl bg-paper/90 p-3">
        <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-ink-soft">Today</p>
        <ol className="mt-1.5 space-y-2">
          {rows.map(([t, a, b]) => (
            <li key={t} className="flex gap-3">
              <span className="w-10 text-[11.5px] font-semibold tabular-nums text-primary">{t}</span>
              <span className="min-w-0 border-l border-ink-line pl-2.5">
                <span className="block text-[12.5px] font-medium leading-tight">{a}</span>
                <span className="block truncate text-[10.5px] text-ink-soft">{b}</span>
              </span>
            </li>
          ))}
        </ol>
      </div>
    </div>
  );
}
