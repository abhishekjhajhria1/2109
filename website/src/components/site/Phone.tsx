import { forwardRef, type ReactNode } from "react";
import { cn } from "@/lib/utils";

/**
 * A phone, drawn rather than photographed, so a screen inside it can move.
 * The screen wears the app's own light theme: paper, ink and Saekhi blue.
 */
export const Phone = forwardRef<HTMLDivElement, { children: ReactNode; className?: string; screenClassName?: string }>(
  ({ children, className, screenClassName }, ref) => (
    <div
      className={cn(
        "relative rounded-[2.6rem] border border-white/10 bg-[hsl(230_20%_12%)] p-2.5 shadow-phone",
        className,
      )}
    >
      <div
        ref={ref}
        className={cn(
          "phone-screen relative aspect-[9/19.5] overflow-hidden rounded-[2.1rem] bg-paper font-app text-ink",
          screenClassName,
        )}
      >
        <div aria-hidden="true" className="absolute left-1/2 top-2.5 z-20 h-5 w-20 -translate-x-1/2 rounded-full bg-black" />
        {children}
      </div>
    </div>
  ),
);
Phone.displayName = "Phone";

/** The status bar row at the top of a drawn screen. */
export function StatusBar() {
  return (
    <div aria-hidden="true" className="flex items-center justify-between px-6 pt-3 text-[11px] font-semibold text-ink">
      <span>9:41</span>
      <span className="flex items-center gap-1">
        <span className="flex items-end gap-[2px]">
          {[4, 6, 8, 10].map((h) => (
            <span key={h} className="w-[3px] rounded-sm bg-ink" style={{ height: h }} />
          ))}
        </span>
        <span className="ml-1 h-[10px] w-5 rounded-[3px] border border-ink/70 p-[1.5px]">
          <span className="block h-full w-3/4 rounded-[1px] bg-ink" />
        </span>
      </span>
    </div>
  );
}

/** A real screenshot of the app, inside the phone. */
export function Shot({ name, alt, eager }: { name: string; alt: string; eager?: boolean }) {
  return (
    <img
      src={`/assets/shots/${name}-light.webp`}
      width={540}
      height={1199}
      alt={alt}
      loading={eager ? "eager" : "lazy"}
      decoding="async"
      className="h-full w-full object-cover object-top"
    />
  );
}
