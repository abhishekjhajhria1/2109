import { useId } from "react";
import { cn } from "@/lib/utils";

/*
 * The student, drawn in ink like the S: messy hair, a Saekhi-blue hoodie, a
 * backpack by the desk. Plain on purpose - no name, no gender - so every
 * reader can see themselves in it; the page calls it "you" (the owner chose
 * a doodle with details, 29 Oct 2026).
 *
 * Two moods. Stressed: hands on the head, eyes darting, a sweat drop, scribbles
 * over the hair, and lines that boil like a hand-drawn cartoon. Calm: hands on
 * the desk, eyes shut and smiling, a tick by the head. Everything moves by
 * transform and opacity only, so it stays smooth on a cheap phone.
 */
export type Mood = "stressed" | "calm";

const INK = { stroke: "currentColor", strokeWidth: 3, strokeLinecap: "round", strokeLinejoin: "round", fill: "none" } as const;
const T = "transition-all duration-500 ease-out";

/** A sleeve: an ink outline with the hoodie's colour inside it. */
function Arm({ d }: { d: string }) {
  return (
    <>
      <path d={d} fill="none" stroke="currentColor" strokeWidth={17} strokeLinecap="round" strokeLinejoin="round" />
      <path d={d} fill="none" stroke="hsl(var(--hoodie))" strokeWidth={11} strokeLinecap="round" strokeLinejoin="round" />
    </>
  );
}

function Hand({ x, y }: { x: number; y: number }) {
  return <circle cx={x} cy={y} r={8} {...INK} strokeWidth={2.6} style={{ fill: "hsl(var(--skin))" }} />;
}

export function Doodle({
  mood,
  look = 0,
  boil = false,
  className,
}: {
  mood: Mood;
  /** Where the head turns while distracted: -1 left, 0 ahead, 1 right. */
  look?: -1 | 0 | 1;
  /** The hand-drawn wobble, only while stressed and only when motion is welcome. */
  boil?: boolean;
  className?: string;
}) {
  const id = useId().replace(/:/g, "");
  const stressed = mood === "stressed";
  const on = (when: boolean) => cn(T, when ? "opacity-100" : "opacity-0");

  return (
    <svg viewBox="0 0 300 340" className={cn("text-foreground", className)} aria-hidden="true">
      <defs>
        <filter id={`boil${id}`} x="-5%" y="-5%" width="110%" height="110%">
          <feTurbulence type="fractalNoise" baseFrequency="0.035" numOctaves="1" seed="1">
            <animate attributeName="seed" values="1;3;5;7" dur="0.48s" repeatCount="indefinite" calcMode="discrete" />
          </feTurbulence>
          <feDisplacementMap in="SourceGraphic" scale="3" />
        </filter>
      </defs>

      <g filter={boil && stressed ? `url(#boil${id})` : undefined}>
        {/* The floor, the backpack and the desk. */}
        <path d="M0 336 H300" {...INK} strokeWidth={2} opacity={0.35} />
        <path d="M20 318 L18 336 M280 318 L282 336" {...INK} />

        {/* The student, behind the desk. */}
        <g>
          {/* Hoodie */}
          <path
            d="M112 158 C124 151 176 151 188 158 C206 166 214 184 216 206 L220 254 L80 254 L84 206 C86 184 94 166 112 158 Z"
            {...INK}
            style={{ fill: "hsl(var(--hoodie))" }}
          />
          <path d="M118 158 C126 178 174 178 182 158" {...INK} strokeWidth={2.6} />
          <path d="M140 172 C139 182 141 188 139 196 M160 172 C161 182 159 188 161 196" {...INK} strokeWidth={2.2} />
          <path d="M116 238 C140 230 160 230 184 238" {...INK} strokeWidth={2.2} />

          {/* Head: turns towards whatever just arrived */}
          <g
            className={T}
            style={{ transformOrigin: "150px 152px", transform: `rotate(${stressed ? look * 11 : 0}deg)` }}
          >
            <path d="M115 104 c-9 0 -9 17 0 17 M185 104 c9 0 9 17 0 17" {...INK} strokeWidth={2.6} />
            <circle cx={150} cy={110} r={36} {...INK} style={{ fill: "hsl(var(--skin))" }} />
            {/* Messy hair, in solid ink */}
            <path
              d="M113 108 C107 86 117 69 133 66 C137 55 152 51 160 59 C171 51 187 59 187 74 C197 80 196 99 188 108 C181 97 172 93 160 95 C152 87 140 87 132 95 C123 93 117 99 113 108 Z"
              {...INK}
              strokeWidth={2.4}
              style={{ fill: "hsl(var(--hair))" }}
            />
            <path d="M134 62 l-5 -11 M156 56 l1 -12 M177 62 l9 -8 M190 82 l11 -3" {...INK} strokeWidth={2.6} />

            {/* Stressed face */}
            <g className={on(stressed)}>
              <circle cx={137} cy={116} r={6} {...INK} strokeWidth={2.4} style={{ fill: "hsl(var(--surface))" }} />
              <circle cx={163} cy={116} r={6} {...INK} strokeWidth={2.4} style={{ fill: "hsl(var(--surface))" }} />
              <g className={T} style={{ transform: `translateX(${look * 2.5}px)` }}>
                <circle cx={137} cy={117} r={2.6} fill="currentColor" />
                <circle cx={163} cy={117} r={2.6} fill="currentColor" />
              </g>
              <path d="M127 105 L143 99 M173 105 L157 99" {...INK} strokeWidth={2.6} />
              <path d="M138 133 q3 -3.5 6 0 t6 0 t6 0 t6 0" {...INK} strokeWidth={2.4} />
              <path
                d="M193 92 c4 6 6 10 6 13 a6 6 0 0 1 -12 0 c0 -3 2 -7 6 -13 z"
                {...INK}
                strokeWidth={2}
                style={{ fill: "hsl(var(--sky) / 0.35)" }}
              />
            </g>

            {/* Calm face */}
            <g className={on(!stressed)}>
              <path d="M130 117 q7 -7 14 0 M156 117 q7 -7 14 0" {...INK} strokeWidth={2.6} />
              <path d="M137 128 q13 12 26 0" {...INK} strokeWidth={2.6} />
              <circle cx={126} cy={127} r={6} fill="hsl(var(--coral) / 0.22)" />
              <circle cx={174} cy={127} r={6} fill="hsl(var(--coral) / 0.22)" />
            </g>
          </g>

          {/* Arms: hands on the head, or resting on the desk */}
          <g className={on(stressed)}>
            <Arm d="M106 172 Q74 162 72 138 Q76 116 114 106" />
            <Arm d="M194 172 Q226 162 228 138 Q224 116 186 106" />
            <Hand x={114} y={106} />
            <Hand x={186} y={106} />
          </g>
        </g>

        {/* The desk, in front of the student */}
        <path
          d="M8 252 C80 247 220 248 292 253 L288 318 L12 318 Z"
          {...INK}
          style={{ fill: "hsl(var(--surface-2))" }}
        />
        <path d="M30 278 C110 274 190 274 270 279" {...INK} strokeWidth={2} opacity={0.35} />

        <g className={on(!stressed)}>
          <Arm d="M102 178 Q84 214 98 238 Q112 248 130 247" />
          <Arm d="M198 178 Q216 214 202 238 Q188 248 170 247" />
          <Hand x={131} y={247} />
          <Hand x={169} y={247} />
        </g>

        {/* A mug, steaming, and a stack of books */}
        <path d="M34 251 L37 227 L60 227 L62 251 Z" {...INK} strokeWidth={2.6} style={{ fill: "hsl(var(--amber) / 0.22)" }} />
        <path d="M61 233 C71 233 71 246 60 246" {...INK} strokeWidth={2.6} />
        <path d="M43 219 c-4 -6 4 -10 0 -16 M53 219 c-4 -6 4 -10 0 -16" {...INK} strokeWidth={2} opacity={0.6} />
        <path d="M206 252 L206 237 L268 237 L268 252" {...INK} strokeWidth={2.6} style={{ fill: "hsl(var(--sky) / 0.25)" }} />
        <path d="M212 237 L212 224 L262 224 L262 237" {...INK} strokeWidth={2.6} style={{ fill: "hsl(var(--rose) / 0.22)" }} />
        <path d="M218 245 H256 M222 231 H252" {...INK} strokeWidth={1.8} opacity={0.5} />

        {/* The backpack, slumped by the desk */}
        <path
          d="M30 300 C30 287 40 281 52 281 L70 281 C82 281 90 289 90 300 L90 330 C90 334 86 336 82 336 L38 336 C34 336 30 333 30 330 Z"
          {...INK}
          strokeWidth={2.6}
          style={{ fill: "hsl(var(--coral) / 0.2)" }}
        />
        <path d="M32 302 C46 311 74 311 88 302 M48 281 C48 268 72 268 72 281 M46 316 H74 V328 H46 Z" {...INK} strokeWidth={2.2} />

        {/* Stress, scribbled over the head */}
        <g className={cn(on(stressed), stressed && "animate-[jitter_0.5s_steps(2)_infinite]")}>
          <path d="M104 50 l6 -8 l6 8 l6 -8 M142 32 l6 -8 l6 8 l6 -8 M180 50 l6 -8 l6 8 l6 -8" {...INK} strokeWidth={2.4} />
        </g>

        {/* Calm: a tick by the head */}
        <g className={on(!stressed)}>
          <circle cx={226} cy={66} r={15} style={{ fill: "hsl(var(--live) / 0.14)" }} stroke="hsl(var(--live))" strokeWidth={2.4} />
          <path d="M218 66 l6 6 l10 -12" fill="none" stroke="hsl(var(--live))" strokeWidth={3} strokeLinecap="round" strokeLinejoin="round" />
        </g>
      </g>
    </svg>
  );
}
