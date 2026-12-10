import type { ReactNode } from "react";
import { Mark } from "./Logo";
import { StatusBar } from "./Phone";
import { KIND, fill } from "./Plate";

/*
 * Drawn screens shared by the pages: a notification as Android draws it, and
 * the morning plan the investor note shows. Drawn because a notification and
 * a lock screen do not screenshot from inside the app. Since 10 Dec 2026 in
 * Plates (dec-site-plates): a notification is a sheet with a hairline, no
 * shadow; the morning's rows lie on their kinds' fills, as the app's Today
 * draws them (.row in index.css).
 */

/** One notification as Android draws it, from Saekhi: a sheet with a hairline. */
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
    <div className="rounded-2xl border bg-surface p-3 text-foreground">
      <div className="flex items-center gap-1.5 text-[11px] text-muted-foreground">
        <span className="grid h-4 w-4 place-items-center rounded-[5px] bg-foreground text-background">
          <Mark className="h-3.5 w-3.5" />
        </span>
        Saekhi &middot; {time}
        {tag && <span className="ml-auto">{tag}</span>}
      </div>
      <div className="mt-1 text-[13.5px] font-semibold leading-snug">{title}</div>
      <div className="text-[13px] leading-snug text-muted-foreground">{body}</div>
      {actions && (
        <div className="mt-2 flex gap-4 text-[12px] font-semibold">
          {actions.map((a) => (
            <span key={a}>{a}</span>
          ))}
        </div>
      )}
    </div>
  );
}

/** The plates' rows (.row), made small enough for a drawn phone: the sizes are a step down and the time's column narrower. */
const SMALL_ROWS =
  "[&_.row]:gap-2 [&_.row]:rounded-[12px] [&_.row]:px-2.5 [&_.row]:py-2 [&_.row]:[grid-template-columns:3.4em_minmax(0,1fr)] [&_.row_.t]:text-[11px] [&_.row_.kw]:text-[9.5px] [&_.row_b]:text-[12px] [&_.row_.sub]:text-[10.5px]";

/** The morning: a brief on the lock screen, then the day in order, each row on its kind's fill. */
export function PlanScreen() {
  const rows: [string, string, string, string][] = [
    ["09:00", "CN lecture", "LT-1", "class"],
    ["14:00", "Quiz", "Revise chapters 3 and 4", "class"],
    ["17:00", "Lab record due", "Hand in at the lab", "deadline"],
    ["17:30", "Study mode", "One quiet hour", "study"],
  ];
  return (
    <div className="flex h-full flex-col bg-background">
      <StatusBar />
      <div className="mt-6 text-center text-[44px] font-medium leading-none tracking-tight">7:30</div>
      <div className="mt-1 text-center text-[11px] text-muted-foreground">Thursday 29 October</div>
      <div className="mt-5 px-3">
        <Notice title="Good morning" body="The lab record is due at 5, and there's a quiz at 2." />
      </div>
      <div className="mx-3 mt-3 rounded-2xl border bg-surface p-2">
        <div className="px-1.5 pb-1.5 pt-0.5 text-[11px] font-semibold text-muted-foreground">Today</div>
        <ol className={`grid gap-1 ${SMALL_ROWS}`}>
          {rows.map(([t, a, b, k]) => (
            <li key={t} className="row" style={fill(k)}>
              <span className="t">
                {t}
                <span className="kw">{KIND[k].word}</span>
              </span>
              <span className="tx">
                <b>{a}</b>
                <span className="sub truncate">{b}</span>
              </span>
            </li>
          ))}
        </ol>
      </div>
    </div>
  );
}
