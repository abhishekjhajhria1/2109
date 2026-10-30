import { forwardRef, type ReactNode } from "react";
import { cn } from "@/lib/utils";

/**
 * A phone, drawn rather than photographed, so a screen inside it can move.
 * An Android phone, because Saekhi is one (the owner, 30 Oct 2026: "make the
 * phone in website looks a little real ... rn the phone looks like a block
 * with thick boundary"): a thin black bezel inside a metal rim, the power key
 * above the volume rocker on the right, a punch-hole camera, and glass that
 * catches the light. Every size is a share of the phone's own width (cqw), so
 * a small phone and a large one are the same phone. The screen is 9:20, the
 * shape of the app's own screenshots, and wears the app's light theme.
 */
export const Phone = forwardRef<HTMLDivElement, { children: ReactNode; className?: string; screenClassName?: string }>(
  ({ children, className, screenClassName }, ref) => (
    <div className={cn("phone relative", className)}>
      <span aria-hidden="true" className="phone-key top-[20%] h-[7%]" />
      <span aria-hidden="true" className="phone-key top-[30%] h-[12%]" />
      <div className="phone-rim">
        <div className="phone-bezel">
          <div
            ref={ref}
            className={cn(
              "phone-screen relative aspect-[9/20] overflow-hidden bg-paper font-app text-ink",
              screenClassName,
            )}
          >
            <div aria-hidden="true" className="phone-camera" />
            {children}
            <div aria-hidden="true" className="phone-glare" />
          </div>
        </div>
      </div>
    </div>
  ),
);
Phone.displayName = "Phone";

/** The status bar of a drawn screen, as Android draws it: the time on the left, the radios and the battery on the right. */
export function StatusBar({ time = "9:41", light }: { time?: string; light?: boolean }) {
  return (
    <div
      aria-hidden="true"
      className={cn(
        "relative z-10 flex h-[26px] items-center justify-between px-6 pt-1 text-[11px] font-semibold tabular-nums",
        light ? "text-white" : "text-ink",
      )}
    >
      <span>{time}</span>
      <span className="flex items-center gap-[5px]">
        <svg viewBox="0 0 16 12" className="h-[9px] w-auto" fill="currentColor">
          <path d="M8 11.5 0.6 4.2a10.5 10.5 0 0 1 14.8 0Z" />
        </svg>
        <svg viewBox="0 0 12 12" className="h-[9px] w-auto" fill="currentColor">
          <path d="M11.5 0.5v11h-11Z" />
        </svg>
        <span className="relative ml-0.5 h-[9px] w-[16px] rounded-[2.5px] border border-current p-[1.2px] opacity-90">
          <span className="block h-full w-3/4 rounded-[1px] bg-current" />
          <span className="absolute -right-[3px] top-1/2 h-[4px] w-[1.5px] -translate-y-1/2 rounded-r bg-current" />
        </span>
      </span>
    </div>
  );
}

/** A real screenshot of the app, inside the phone. */
export function Shot({ name, alt, eager }: { name: string; alt: string; eager?: boolean }) {
  return (
    <>
      {/* The camera photographs the app alone, with room above it for the bar
          the phone itself draws; so the bar is drawn here, over that room. */}
      <div className="absolute inset-x-0 top-0">
        <StatusBar />
      </div>
      <img
        src={`/assets/shots/${name}-light.webp`}
        width={900}
        height={1999}
        alt={alt}
        loading={eager ? "eager" : "lazy"}
        decoding="async"
        className="h-full w-full object-cover object-top"
      />
    </>
  );
}

/**
 * The app's own bar along the foot of a destination, drawn as the app draws
 * it (app/lib/shell): a floating pill with Today, Path, Atlas and You, the
 * open one on a lighter tile. Each glyph is the app's own shape.
 */
export function AppNav({ active }: { active: "today" | "path" | "atlas" | "you" }) {
  const items = [
    { id: "today", label: "Today", glyph: <path d="M6 15.5h12M12 8.2a2 2 0 1 0 0 4 2 2 0 0 0 0-4Z" /> },
    { id: "path", label: "Path", glyph: <path d="M6.5 16.5c1.5-4.5 4-2.5 6-6 1-1.7 2.2-2.6 4-3" /> },
    { id: "atlas", label: "Atlas", glyph: <path d="M5.5 15.5 10.5 8.5l3 3.2 4-3.2M10.5 8.5h0M17.5 8.5h0" /> },
    { id: "you", label: "You", glyph: <path d="M12 5.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM12 10.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3Z" /> },
  ] as const;
  return (
    <div
      aria-hidden="true"
      className="absolute inset-x-3 bottom-3 z-10 flex rounded-[18px] border border-white/70 bg-white/80 p-1 shadow-[0_8px_20px_-12px_rgb(0_0_0/0.35)] backdrop-blur-sm"
    >
      {items.map((it) => (
        <span
          key={it.id}
          className={cn(
            "flex flex-1 flex-col items-center gap-0.5 rounded-[14px] py-1.5 text-[9.5px]",
            it.id === active ? "bg-paper font-semibold text-ink" : "text-ink-soft",
          )}
        >
          <svg viewBox="0 0 24 24" className="h-4 w-4" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round">
            {it.glyph}
          </svg>
          {it.label}
        </span>
      ))}
    </div>
  );
}
