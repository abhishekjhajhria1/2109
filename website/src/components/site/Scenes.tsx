import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import { m as motion } from "framer-motion";
import { RotateCcw } from "lucide-react";
import { cn } from "@/lib/utils";

/*
 * The small scenes down the home page, each acting out one true thing with
 * the same doodled student as the hero (Doodle.tsx). Each plays when it comes
 * into view, can be played again, stops when it is off-screen, and is a still
 * drawing for anyone who has asked for less motion or has no scripts.
 */

const INK = { stroke: "currentColor", strokeWidth: 3, strokeLinecap: "round", strokeLinejoin: "round", fill: "none" } as const;
const paper = { fill: "hsl(var(--skin))" };
const hoodie = { fill: "hsl(var(--hoodie))" };

/** Plays once, the first time it is half in view; reports whether motion is wanted at all. */
export function useScene<T extends Element>(threshold = 0.5) {
  const ref = useRef<T>(null);
  const [run, setRun] = useState(0);
  const [moving, setMoving] = useState(false);
  const [visible, setVisible] = useState(false);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    setMoving(!reduce);
    const io = new IntersectionObserver(
      ([e]) => {
        setVisible(e.isIntersecting);
        if (e.isIntersecting && !reduce) setRun((r) => (r === 0 ? 1 : r));
      },
      { threshold },
    );
    io.observe(el);
    return () => io.disconnect();
  }, [threshold]);
  const replay = useCallback(() => setRun((r) => r + 1), []);
  return { ref, run, moving, visible, replay };
}

export function Replay({ show, onClick, className }: { show: boolean; onClick: () => void; className?: string }) {
  return (
    <button
      type="button"
      onClick={onClick}
      tabIndex={show ? 0 : -1}
      aria-hidden={!show}
      className={cn(
        "inline-flex items-center gap-1.5 rounded-full border bg-surface/90 px-2.5 py-1 text-[11px] text-muted-foreground transition-opacity duration-500 hover:text-foreground",
        show ? "opacity-100" : "pointer-events-none opacity-0",
        className,
      )}
    >
      <RotateCcw className="h-3 w-3" /> Again
    </button>
  );
}

export type Face = "calm" | "worried" | "tired" | "dizzy" | "panic" | "focus" | "sleep";

/**
 * The student's head, centred on (x, y): messy hair, ears, and one of seven
 * faces. Drawn in the hero's coordinates and moved into place, so every scene
 * shares one head.
 */
export function Head({ x, y, face, turn = 0, look = 0, scale = 1 }: { x: number; y: number; face: Face; turn?: number; look?: number; scale?: number }) {
  const show = (f: Face | Face[]) => cn("transition-opacity duration-300", ([] as Face[]).concat(f).includes(face) ? "opacity-100" : "opacity-0");
  return (
    <g transform={`translate(${x} ${y}) scale(${scale})`}>
      <g className="transition-transform duration-500 ease-out" style={{ transform: `rotate(${turn}deg)`, transformOrigin: "0px 40px" }}>
        <g transform="translate(-150 -110)">
          <path d="M115 104 c-9 0 -9 17 0 17 M185 104 c9 0 9 17 0 17" {...INK} strokeWidth={2.6} />
          <circle cx={150} cy={110} r={36} {...INK} style={paper} />
          <path
            d="M113 108 C107 86 117 69 133 66 C137 55 152 51 160 59 C171 51 187 59 187 74 C197 80 196 99 188 108 C181 97 172 93 160 95 C152 87 140 87 132 95 C123 93 117 99 113 108 Z"
            {...INK}
            strokeWidth={2.4}
            style={{ fill: "hsl(var(--hair))" }}
          />
          <path d="M134 62 l-5 -11 M156 56 l1 -12 M177 62 l9 -8 M190 82 l11 -3" {...INK} strokeWidth={2.6} />

          {/* Open eyes: worried, panic, focus */}
          <g className={show(["worried", "focus", "panic"])}>
            <circle cx={137} cy={116} r={face === "panic" ? 7.5 : 6} {...INK} strokeWidth={2.4} style={{ fill: "hsl(var(--surface))" }} />
            <circle cx={163} cy={116} r={face === "panic" ? 7.5 : 6} {...INK} strokeWidth={2.4} style={{ fill: "hsl(var(--surface))" }} />
            <g className="transition-transform duration-300" style={{ transform: `translate(${look * 2.5}px, ${face === "focus" ? -2.5 : 1}px)` }}>
              <circle cx={137} cy={116} r={face === "panic" ? 1.8 : 2.6} fill="currentColor" />
              <circle cx={163} cy={116} r={face === "panic" ? 1.8 : 2.6} fill="currentColor" />
            </g>
          </g>
          <path className={show("worried")} d="M127 105 L143 99 M173 105 L157 99" {...INK} strokeWidth={2.6} />
          <path className={show("worried")} d="M138 133 q3 -3.5 6 0 t6 0 t6 0 t6 0" {...INK} strokeWidth={2.4} />
          <path className={show("panic")} d="M126 99 q10 -8 20 -2 M174 99 q-10 -8 -20 -2" {...INK} strokeWidth={2.6} />
          <ellipse className={show("panic")} cx={150} cy={134} rx={6} ry={7} {...INK} strokeWidth={2.4} style={{ fill: "hsl(var(--ink) / 0.85)" }} />
          <path className={show("focus")} d="M141 131 q9 4 18 -2" {...INK} strokeWidth={2.4} />

          {/* Tired: heavy lids, bags, a flat mouth */}
          <g className={show("tired")}>
            <path d="M130 114 a7 6 0 0 0 14 0 Z M156 114 a7 6 0 0 0 14 0 Z" {...INK} strokeWidth={2.4} style={{ fill: "hsl(var(--surface))" }} />
            <circle cx={137} cy={116.5} r={2.2} fill="currentColor" />
            <circle cx={163} cy={116.5} r={2.2} fill="currentColor" />
            <path d="M129 114 h16 M155 114 h16" {...INK} strokeWidth={3} />
            <path d="M131 124 q6 3 12 0 M157 124 q6 3 12 0" {...INK} strokeWidth={1.8} opacity={0.6} />
            <path d="M142 133 h16" {...INK} strokeWidth={2.4} />
          </g>

          {/* Dizzy: spiral eyes */}
          <g className={show("dizzy")}>
            <path d="M137 116 m-1 0 a1 1 0 1 1 2 0 a3 3 0 1 1 -6 0 a5 5 0 1 1 10 0" {...INK} strokeWidth={2} />
            <path d="M163 116 m-1 0 a1 1 0 1 1 2 0 a3 3 0 1 1 -6 0 a5 5 0 1 1 10 0" {...INK} strokeWidth={2} />
            <path d="M138 133 q3 -3.5 6 0 t6 0 t6 0 t6 0" {...INK} strokeWidth={2.4} />
          </g>

          {/* Calm and asleep: eyes shut */}
          <path className={show("calm")} d="M130 117 q7 -7 14 0 M156 117 q7 -7 14 0" {...INK} strokeWidth={2.6} />
          <path className={show("calm")} d="M137 128 q13 12 26 0" {...INK} strokeWidth={2.6} />
          <path className={show("sleep")} d="M130 114 q7 6 14 0 M156 114 q7 6 14 0" {...INK} strokeWidth={2.6} />
          <ellipse className={show("sleep")} cx={150} cy={132} rx={3.5} ry={4} {...INK} strokeWidth={2.2} />
          <g className={show(["calm", "sleep"])}>
            <circle cx={126} cy={127} r={6} fill="hsl(var(--coral) / 0.22)" />
            <circle cx={174} cy={127} r={6} fill="hsl(var(--coral) / 0.22)" />
          </g>
        </g>
      </g>
    </g>
  );
}

/** Shoulders in the hoodie, under a head at (x, y). */
function Shoulders({ x, y }: { x: number; y: number }) {
  return (
    <g transform={`translate(${x - 150} ${y - 110})`}>
      <path d="M112 158 C124 151 176 151 188 158 C206 166 214 184 216 206 L218 236 L82 236 L84 206 C86 184 94 166 112 158 Z" {...INK} style={hoodie} />
      <path d="M118 158 C126 178 174 178 182 158" {...INK} strokeWidth={2.6} />
      <path d="M140 172 C139 182 141 188 139 196 M160 172 C161 182 159 188 161 196" {...INK} strokeWidth={2.2} />
    </g>
  );
}

function Frame({ children, className, label }: { children: ReactNode; className?: string; label: string }) {
  return (
    <svg viewBox="0 0 260 200" role="img" aria-label={label} className={cn("h-auto w-full text-foreground", className)}>
      {children}
    </svg>
  );
}

/** 1 a.m., still waiting: the clock races, the eyes droop, the phone says nothing new. */
export function NightScene({ className }: { className?: string }) {
  const s = useScene<HTMLDivElement>();
  const on = s.run > 0;
  return (
    <div ref={s.ref} className={cn("relative", className)}>
      <Frame label="A student awake at 1 a.m., eyes drooping, watching a clock race and a phone with no update.">
        {/* Moon and the night */}
        <path d="M228 26 a14 14 0 1 0 10 24 a11 11 0 1 1 -10 -24 Z" {...INK} strokeWidth={2.4} style={{ fill: "hsl(var(--amber) / 0.25)" }} />
        <path d="M200 20 l2 5 l5 2 l-5 2 l-2 5 l-2 -5 l-5 -2 l5 -2 Z" fill="currentColor" opacity={0.5} />
        {/* The clock */}
        <circle cx={58} cy={64} r={38} {...INK} style={paper} />
        {[0, 90, 180, 270].map((a) => (
          <path key={a} d="M58 30 v6" {...INK} strokeWidth={2.4} transform={`rotate(${a} 58 64)`} />
        ))}
        {/* One hour passes, once: the minute hand goes round, the hour hand moves from one to two. */}
        <g style={{ transformOrigin: "58px 64px" }} className={cn(on && "animate-[spin_4s_cubic-bezier(0.45,0,0.2,1)_1]")}>
          <path d="M58 64 V38" {...INK} strokeWidth={2.6} />
        </g>
        <g
          style={{ transformOrigin: "58px 64px", transform: `rotate(${on ? 60 : 30}deg)`, transition: "transform 4s cubic-bezier(0.45,0,0.2,1)" }}
        >
          <path d="M58 64 V48" {...INK} strokeWidth={3.4} />
        </g>
        <circle cx={58} cy={64} r={3} fill="currentColor" />
        {/* The student */}
        <Shoulders x={170} y={98} />
        <Head x={170} y={98} face="tired" />
        {/* The phone, glowing, nothing new */}
        <g transform="translate(118 150) rotate(-8)">
          <rect x={0} y={0} width={34} height={52} rx={6} {...INK} strokeWidth={2.6} style={{ fill: "hsl(var(--primary) / 0.15)" }} />
          <g className={cn(on && "animate-[blink_1.4s_steps(1)_3]")}>
            <circle cx={11} cy={22} r={2} fill="currentColor" />
            <circle cx={17} cy={22} r={2} fill="currentColor" />
            <circle cx={23} cy={22} r={2} fill="currentColor" />
          </g>
        </g>
        <path d="M150 168 q12 -4 18 4 M190 168 q-12 -4 -18 4" {...INK} strokeWidth={2.4} />
      </Frame>
    </div>
  );
}

const ORBIT = [
  // a chat bubble, an envelope, a pinned notice, a screenshot, the portal
  <g key="chat">
    <path d="M-12 -9 h24 a4 4 0 0 1 4 4 v9 a4 4 0 0 1 -4 4 h-14 l-7 6 v-6 h-3 a4 4 0 0 1 -4 -4 v-9 a4 4 0 0 1 4 -4 Z" {...INK} strokeWidth={2.2} style={{ fill: "hsl(var(--chat))" }} />
  </g>,
  <g key="mail">
    <rect x={-14} y={-10} width={28} height={20} rx={3} {...INK} strokeWidth={2.2} style={paper} />
    <path d="M-14 -8 l14 10 l14 -10" {...INK} strokeWidth={2} />
  </g>,
  <g key="notice">
    <path d="M-12 -12 h24 v20 l-4 4 l-4 -4 l-4 4 l-4 -4 l-4 4 l-4 -4 Z" {...INK} strokeWidth={2.2} style={{ fill: "hsl(var(--scrap))" }} />
    <circle cx={0} cy={-12} r={3} fill="hsl(var(--coral))" />
  </g>,
  <g key="shot">
    <rect x={-9} y={-14} width={18} height={28} rx={3} {...INK} strokeWidth={2.4} style={paper} />
    <path d="M-4 -9 h8 M-4 -3 h8 M-4 3 h5" {...INK} strokeWidth={1.6} />
  </g>,
  <g key="web">
    <rect x={-14} y={-10} width={28} height={20} rx={3} {...INK} strokeWidth={2.2} style={paper} />
    <path d="M-14 -4 h28" {...INK} strokeWidth={1.8} />
    <circle cx={-10} cy={-7} r={1} fill="currentColor" />
  </g>,
];

/** Everything everywhere: the head turns after each thing as it goes round, until the eyes spin. */
export function EverywhereScene({ className }: { className?: string }) {
  const s = useScene<HTMLDivElement>();
  const on = s.run > 0;
  const [t, setT] = useState(0);
  useEffect(() => {
    if (!on) return;
    setT(0);
    const id = window.setInterval(() => setT((v) => v + 1), 700);
    return () => window.clearInterval(id);
  }, [on, s.run]);
  const dizzy = s.moving ? t >= 7 : true;
  const turn = dizzy ? 0 : [-14, 12, -10, 14, -12, 10, 0][t % 7];
  return (
    <div ref={s.ref} className={cn("relative", className)}>
      <Frame label="A student turning from a chat to an email to a notice to a screenshot, until their eyes spin.">
        <g transform="translate(130 112)">
          <g className={cn(on && !dizzy && "animate-[spin_6s_linear_infinite]")} style={{ transformOrigin: "0 0" }}>
            {ORBIT.map((icon, i) => {
              const a = (i / ORBIT.length) * Math.PI * 2;
              return (
                <g key={i} transform={`translate(${Math.cos(a) * 92} ${Math.sin(a) * 62})`}>
                  <g className={cn(on && !dizzy && "animate-[spin_6s_linear_infinite_reverse]")} style={{ transformOrigin: "0 0" }}>
                    {icon}
                  </g>
                </g>
              );
            })}
          </g>
        </g>
        <Shoulders x={130} y={100} />
        <Head x={130} y={100} face={dizzy ? "dizzy" : "worried"} turn={turn} look={turn > 0 ? 1 : turn < 0 ? -1 : 0} />
      </Frame>
      <Replay show={on && dizzy} onClick={s.replay} className="absolute bottom-0 right-0" />
    </div>
  );
}

const BALLS = ["hsl(var(--coral))", "hsl(var(--sky))", "hsl(var(--mint))", "hsl(var(--rose))"];
/** One loop of the shower pattern, as offsets from the right hand. */
const LOOP_X = [0, -14, -40, -66, -80, -66, -40, -14, 0];
const LOOP_Y = [0, -46, -70, -46, 0, 6, 10, 6, 0];

/** About four things at once: juggled fine, until a fifth arrives. */
export function JuggleScene({ className }: { className?: string }) {
  const s = useScene<HTMLDivElement>();
  const [phase, setPhase] = useState<"still" | "juggle" | "extra" | "drop">("still");
  useEffect(() => {
    if (s.run === 0) return;
    setPhase("juggle");
    const a = window.setTimeout(() => setPhase("extra"), 3600);
    const b = window.setTimeout(() => setPhase("drop"), 4500);
    return () => {
      window.clearTimeout(a);
      window.clearTimeout(b);
    };
  }, [s.run]);

  // Hands at (170, 128) and (90, 128) in this frame; balls at rest on the floor after the drop.
  const HX = 170;
  const HY = 128;
  const still = [
    [128, 58],
    [104, 84],
    [152, 84],
    [92, 120],
  ];
  const floor = [
    [38, 190],
    [74, 192],
    [196, 191],
    [226, 190],
    [118, 192],
  ];
  return (
    <div ref={s.ref} className={cn("relative", className)}>
      <Frame label="A student juggling four things easily; when a fifth arrives, everything falls.">
        <path d="M14 196 H246" {...INK} strokeWidth={2} opacity={0.35} />
        {/* Legs and shoes */}
        <path d="M121 170 L114 194 M139 170 L146 194" {...INK} />
        <path d="M104 195 h12 M144 195 h12" {...INK} strokeWidth={4} />
        {/* Body */}
        <path d="M112 114 C118 108 142 108 148 114 C155 124 157 146 155 172 L105 172 C103 146 105 124 112 114 Z" {...INK} style={hoodie} />
        <path d="M120 114 C124 124 136 124 140 114" {...INK} strokeWidth={2.2} />
        {/* Arms out to the hands */}
        <path d="M113 120 Q96 148 90 130" {...INK} strokeWidth={12} />
        <path d="M113 120 Q96 148 90 130" fill="none" stroke="hsl(var(--hoodie))" strokeWidth={6.5} strokeLinecap="round" />
        <path d="M147 120 Q164 148 170 130" {...INK} strokeWidth={12} />
        <path d="M147 120 Q164 148 170 130" fill="none" stroke="hsl(var(--hoodie))" strokeWidth={6.5} strokeLinecap="round" />
        <circle cx={90} cy={128} r={6} {...INK} strokeWidth={2.4} style={paper} />
        <circle cx={170} cy={128} r={6} {...INK} strokeWidth={2.4} style={paper} />
        <Head x={130} y={74} face={phase === "drop" ? "panic" : phase === "extra" ? "worried" : "focus"} scale={0.62} />

        {BALLS.map((color, i) => {
          const juggling = phase === "juggle" || phase === "extra";
          return (
            <motion.circle
              key={i}
              r={7}
              cx={0}
              cy={0}
              fill={color}
              stroke="currentColor"
              strokeWidth={2}
              initial={{ x: still[i][0], y: still[i][1] }}
              animate={
                phase === "drop"
                  ? { x: floor[i][0], y: floor[i][1] - 7 }
                  : juggling
                    ? { x: LOOP_X.map((v) => HX + v), y: LOOP_Y.map((v) => HY + v - 6) }
                    : { x: still[i][0], y: still[i][1] }
              }
              transition={
                phase === "drop"
                  ? { duration: 0.55, ease: [0.5, 0, 0.9, 0.6], delay: i * 0.06 }
                  : juggling
                    ? { duration: 1.2, ease: "linear", repeat: Infinity, delay: i * 0.3 }
                    : { duration: 0 }
              }
            />
          );
        })}
        {/* The fifth thing, dropping in from above */}
        <motion.g
          initial={{ x: 130, y: -20, opacity: 0 }}
          animate={
            phase === "extra"
              ? { x: 130, y: 40, opacity: 1 }
              : phase === "drop"
                ? { x: floor[4][0], y: floor[4][1] - 7, opacity: 1 }
                : { x: 130, y: -20, opacity: 0 }
          }
          transition={{ duration: phase === "drop" ? 0.5 : 0.6, ease: "easeIn" }}
        >
          <circle r={8} fill="hsl(var(--amber))" stroke="currentColor" strokeWidth={2} />
          {phase === "extra" && (
            <text y={-13} textAnchor="middle" className="fill-current font-app text-[11px] font-semibold">
              +1
            </text>
          )}
        </motion.g>
        {phase === "drop" && (
          <path d="M178 58 l4 -14 M188 64 l12 -8 M74 58 l-4 -14 M66 66 l-12 -8" {...INK} strokeWidth={2.6} />
        )}
      </Frame>
      <Replay show={phase === "drop"} onClick={s.replay} className="absolute bottom-0 right-0" />
    </div>
  );
}

/** The end of the day: head down on folded arms, phone face down, Zs rising. */
export function SleepScene({ className }: { className?: string }) {
  const s = useScene<HTMLDivElement>(0.3);
  const on = s.run > 0;
  return (
    <div ref={s.ref} className={cn("relative", className)}>
      <svg
        viewBox="0 0 260 150"
        role="img"
        aria-label="The student asleep at the desk, phone face down, at peace."
        className="h-auto w-full text-white"
        style={{ ["--skin" as string]: "228 45% 32%", ["--hoodie" as string]: "228 50% 44%", ["--hair" as string]: "228 40% 16%" }}
      >
        <path d="M20 128 C90 124 170 124 240 129" {...INK} />
        {/* Folded arms */}
        <path d="M78 118 C92 104 130 104 150 114 M110 120 C128 106 166 106 182 118" {...INK} strokeWidth={16} />
        <path d="M78 118 C92 104 130 104 150 114 M110 120 C128 106 166 106 182 118" fill="none" stroke="hsl(var(--hoodie))" strokeWidth={10} strokeLinecap="round" />
        <Head x={120} y={78} face="sleep" turn={-28} scale={0.8} />
        {/* Phone, face down */}
        <rect x={196} y={114} width={36} height={10} rx={4} {...INK} strokeWidth={2.4} style={{ fill: "hsl(228 30% 30%)" }} />
        {/* Zs */}
        {["z", "z", "Z"].map((z, i) => (
          <text
            key={i}
            x={168 + i * 16}
            y={56 - i * 16}
            className={cn("fill-current font-display font-semibold", on && "animate-[float-z_2.4s_ease-in-out_3_both]")}
            style={{ fontSize: 14 + i * 5, animationDelay: `${i * 0.5}s` }}
          >
            {z}
          </text>
        ))}
      </svg>
    </div>
  );
}

/** The walking student's drawing, 60 by 92, for a scene to place and move. */
function WalkerFigure({ walking }: { walking: boolean }) {
  const swing = walking ? "animate-[swing_0.5s_ease-in-out_infinite_alternate]" : "";
  return (
    <>
      <g style={{ transformOrigin: "30px 58px" }} className={cn(swing)}>
        <path d="M30 60 L22 84 l-5 2" {...INK} strokeWidth={3} />
      </g>
      <g style={{ transformOrigin: "30px 58px" }} className={cn(swing, walking && "[animation-direction:alternate-reverse]")}>
        <path d="M30 60 L38 84 l5 2" {...INK} strokeWidth={3} />
      </g>
      <path d="M20 40 C22 34 38 34 40 40 L42 62 L18 62 Z" {...INK} strokeWidth={2.6} style={hoodie} />
      <path d="M22 44 L12 56 M38 44 L46 54" {...INK} strokeWidth={3} />
      <rect x={42} y={48} width={8} height={13} rx={2} {...INK} strokeWidth={2} style={{ fill: "hsl(var(--primary) / 0.3)" }} />
      <Head x={30} y={22} face="calm" scale={0.42} />
    </>
  );
}

/** A small walking student for the day's timeline; the legs swing only while it moves. */
export function Walker({ walking, className }: { walking: boolean; className?: string }) {
  return (
    <svg viewBox="0 0 60 92" aria-hidden="true" className={cn("h-auto w-full text-foreground", className)}>
      <WalkerFigure walking={walking} />
    </svg>
  );
}

/**
 * Doing your best: the student climbs a step at a time to the flag at the
 * top. Still drawings, and a page without scripts, show the student arrived.
 */
export function ClimbScene({ className }: { className?: string }) {
  const s = useScene<HTMLDivElement>(0.4);
  const [step, setStep] = useState(0);
  useEffect(() => {
    if (s.run === 0) return;
    setStep(0);
    const t = [1, 2, 3].map((n) => window.setTimeout(() => setStep(n), 500 + n * 950));
    return () => t.forEach(window.clearTimeout);
  }, [s.run]);
  const at = s.moving ? step : 3;
  const treads = [196, 160, 124, 88];
  const climbing = s.moving && s.run > 0 && step < 3;
  return (
    <div ref={s.ref} className={cn("relative", className)}>
      <svg viewBox="0 0 300 220" role="img" aria-label="The student climbing steps, one at a time, to a flag at the top." className="h-auto w-full text-foreground">
        <path d="M14 206 H286" {...INK} strokeWidth={2} opacity={0.35} />
        {/* The steps */}
        <path d="M24 206 V196 H84 V160 H144 V124 H204 V88 H276 V206" {...INK} strokeWidth={2.6} style={{ fill: "hsl(var(--surface))" }} />
        {treads.map((y, i) => (
          <path key={y} d={`M${30 + i * 60} ${y + 7} h46`} {...INK} strokeWidth={1.4} opacity={0.3} />
        ))}
        {/* The flag */}
        <path d="M262 88 V30" {...INK} strokeWidth={2.6} />
        <path d="M262 32 L292 42 L262 52 Z" {...INK} strokeWidth={2.2} style={{ fill: "hsl(var(--primary-bright))" }} />
        <g className={cn("transition-opacity duration-500", at === 3 ? "opacity-100" : "opacity-0")}>
          <path d="M226 46 l-8 -6 M230 34 l-3 -9 M240 30 l2 -10" {...INK} strokeWidth={2.2} />
        </g>
        {/* The student, a step at a time */}
        <g style={{ transform: `translate(${[26, 86, 146, 196][at]}px, ${treads[at] - 82}px)`, transition: "transform 0.85s cubic-bezier(0.45, 0, 0.25, 1)" }}>
          <g transform="scale(0.95)">
            <WalkerFigure walking={climbing} />
          </g>
        </g>
      </svg>
      <Replay show={s.run > 0 && step === 3} onClick={s.replay} className="absolute bottom-0 right-0" />
    </div>
  );
}

/** The load: a stack of books and papers held overhead, wobbling, until the top note slides off. */
export function LoadScene({ className }: { className?: string }) {
  const s = useScene<HTMLDivElement>();
  const on = s.run > 0;
  const stack: [number, number, number, number, string][] = [
    [80, 46, 60, 12, "hsl(var(--coral) / 0.25)"],
    [76, 34, 68, 12, "hsl(var(--sky) / 0.3)"],
    [84, 24, 54, 10, "hsl(var(--scrap))"],
    [79, 12, 62, 12, "hsl(var(--mint) / 0.3)"],
    [86, 2, 50, 10, "hsl(var(--surface))"],
    [82, -10, 58, 12, "hsl(var(--rose) / 0.25)"],
  ];
  return (
    <div ref={s.ref} className={cn("relative", className)}>
      <svg viewBox="0 -44 220 274" role="img" aria-label="A student holding a tall, wobbling stack of books and papers overhead, as the top note slides off." className="h-auto w-full text-foreground">
        <path d="M30 224 H190" {...INK} strokeWidth={2} opacity={0.35} />
        {/* Legs, braced */}
        <path d="M100 186 L92 222 M120 186 L128 222" {...INK} />
        <path d="M82 223 h12 M126 223 h12" {...INK} strokeWidth={4} />
        <path d="M92 130 C98 124 122 124 128 130 C135 140 137 162 135 188 L85 188 C83 162 85 140 92 130 Z" {...INK} style={hoodie} />
        {/* Arms up, holding it all */}
        {["M95 136 Q74 104 86 62", "M125 136 Q146 104 134 62"].map((d) => (
          <g key={d}>
            <path d={d} {...INK} strokeWidth={12} />
            <path d={d} fill="none" stroke="hsl(var(--hoodie))" strokeWidth={6.5} strokeLinecap="round" />
          </g>
        ))}
        <Head x={110} y={104} face="worried" scale={0.55} look={0} />
        <path d="M134 84 c3 4 4 7 4 9 a4 4 0 0 1 -8 0 c0 -2 1 -5 4 -9 z" {...INK} strokeWidth={1.6} style={{ fill: "hsl(var(--sky) / 0.35)" }} />
        {/* The stack, swaying on the hands */}
        <g style={{ transformOrigin: "110px 60px" }} className={cn(on && "animate-[wobble_2.2s_ease-in-out_2]")}>
          {stack.map(([x, y, w, h, fill], i) => (
            <rect key={i} x={x} y={y} width={w} height={h} rx={2} {...INK} strokeWidth={2.2} style={{ fill }} />
          ))}
          <path d="M84 52 h52 M82 40 h60 M85 18 h54 M84 -4 h50" {...INK} strokeWidth={1.4} opacity={0.4} />
          {/* The note on top: the one thing that slides off */}
          <g style={{ transformOrigin: "110px -20px" }} className={cn(on && "animate-[slide-off_1.1s_cubic-bezier(0.5,0,0.9,0.6)_4.3s_both]")}>
            <rect x={94} y={-24} width={34} height={14} rx={1.5} {...INK} strokeWidth={2} style={{ fill: "hsl(var(--scrap))" }} />
            <path d="M99 -17 h20" {...INK} strokeWidth={1.4} opacity={0.6} />
          </g>
          <circle cx={86} cy={58} r={6} {...INK} strokeWidth={2.2} style={paper} />
          <circle cx={134} cy={58} r={6} {...INK} strokeWidth={2.2} style={paper} />
        </g>
      </svg>
      <Replay show={on} onClick={s.replay} className="absolute bottom-0 right-0" />
    </div>
  );
}
