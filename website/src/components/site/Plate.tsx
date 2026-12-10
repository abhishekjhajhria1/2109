import type { CSSProperties, ReactNode } from "react";

/**
 * The plates (dec-site-plates): the app's own screens, hung as prints. Each
 * is a crop of a golden the app's widget tests draw, cut by
 * scripts/plates.py into public/assets/plates/<name>-{light,dark}.webp, and
 * hangs on a mat of one kind's fill with a wall label under it (.plate in
 * index.css). Shared by every page since 10 Dec 2026.
 */

/** Each kind of thing in a day: its fill (index.css) and the word beside it. */
export const KIND: Record<string, { fill: string; word: string }> = {
  class: { fill: "sky", word: "Class" },
  study: { fill: "mint", word: "Study" },
  exercise: { fill: "peach", word: "Exercise" },
  personal: { fill: "butter", word: "Personal" },
  deadline: { fill: "rose", word: "Deadline" },
};

/** A kind's fill and its deep partner, for a row or a plate's mat: a kind ("study") or a fill ("mint"). */
export const fill = (k: string) => {
  const f = KIND[k]?.fill ?? k;
  return { ["--f" as string]: `var(--${f})`, ["--fi" as string]: `var(--${f}-ink)` } as CSSProperties;
};

/** The size of each cut plate (scripts/plates.py prints them), so an image never shifts the page as it lands. */
export const PLATE_SIZE: Record<string, [number, number]> = {
  today: [720, 1529],
  found: [760, 1269],
  ask: [760, 1055],
  evening: [760, 1099],
  path: [760, 1129],
  privacy: [760, 1347],
  workday: [720, 1014],
  roadmaps: [720, 682],
  todo: [720, 1113],
  review: [720, 1235],
};

/** One of the app's screens, light or dark as the reader's phone is, or always dark where the page is night (`dark`). */
export function Shot({ name, w, h, alt, eager, dark }: { name: string; w?: number; h?: number; alt: string; eager?: boolean; dark?: boolean }) {
  const src = `/assets/plates/${name}`;
  const [pw, ph] = PLATE_SIZE[name] ?? [w, h];
  // Its height for its width, so the print is narrowed rather than outgrow its 4:5 mat (.plate picture).
  const ar = (h ?? ph ?? 1) / (w ?? pw ?? 1);
  return (
    <picture style={{ ["--ar" as string]: ar.toFixed(3) } as CSSProperties}>
      {!dark && <source media="(prefers-color-scheme: dark)" srcSet={`${src}-dark.webp`} />}
      <img src={`${src}-${dark ? "dark" : "light"}.webp`} alt={alt} width={w ?? pw} height={h ?? ph} decoding="async" loading={eager ? "eager" : "lazy"} />
    </picture>
  );
}

/**
 * A screen hung as a print: the mat in `on` (a kind or a fill), the screen,
 * then the wall label - an optional headline and the words, which end in a
 * status (`children`). `drawn` hangs something drawn in place of a screen.
 */
export function Plate({
  name,
  alt,
  on,
  head,
  children,
  drawn,
  eager,
  className,
}: {
  name?: string;
  alt?: string;
  on: string;
  head?: ReactNode;
  children?: ReactNode;
  drawn?: ReactNode;
  eager?: boolean;
  className?: string;
}) {
  return (
    <figure className={className ? `plate ${className}` : "plate"} style={fill(on)}>
      <div className="mat">{drawn ?? (name && <Shot name={name} alt={alt ?? ""} eager={eager} />)}</div>
      {(head || children) && (
        <figcaption>
          {head && <h3>{head}</h3>}
          {children && <p>{children}</p>}
        </figcaption>
      )}
    </figure>
  );
}
