import type { CSSProperties, ReactNode } from "react";
import type { Hour } from "@/content/home";

/**
 * A tile that is a window onto the painted lake at one hour of the day
 * (scripts/scenery.mjs, public/assets/scenery/), with a solid paper label in
 * it so every word keeps its contrast (dec-site-mix, the owner's "make some
 * tiles transparent and show a bg behind it").
 *
 * As it stands - no script, or less motion asked for - the picture is a still
 * crop that fills the tile, and the browser loads it lazily on its own. With
 * the page's script, src/lib/scenery.ts gives the tile .live while it is near
 * the screen: the picture then fills the whole screen behind the page
 * (position: fixed) and the tile's clip-path cuts it to the tile, so the
 * scene holds still while the tile slides over it, as a window does. Nothing
 * animates. Two traps (website/README.md): no ancestor may have a transform
 * or content-visibility, or the fixed picture is caught inside it.
 */
export function Window({ hour, className, style, children }: { hour: Hour; className?: string; style?: CSSProperties; children?: ReactNode }) {
  const at = `/assets/scenery/${hour}`;
  return (
    <div className={className ? `win ${className}` : "win"} style={style} data-win="">
      <picture className="view" aria-hidden="true">
        <source type="image/avif" media="(orientation: portrait)" srcSet={`${at}-tall.avif`} />
        <source type="image/webp" media="(orientation: portrait)" srcSet={`${at}-tall.webp`} />
        <source type="image/avif" srcSet={`${at}-wide.avif`} />
        <img src={`${at}-wide.webp`} alt="" width={1600} height={1000} loading="lazy" decoding="async" />
      </picture>
      {children}
    </div>
  );
}
