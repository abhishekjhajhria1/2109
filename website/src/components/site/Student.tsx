import { memo, useEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react";
import { BookOpen, CalendarDays, FileText, Mail, MessageCircle, MessageSquareText, StickyNote, Users, type LucideIcon } from "lucide-react";
import { ACT, lastAct, type Act } from "@/lib/act";
import { cn } from "@/lib/utils";

/**
 * The student who lives on the page (the owner, 1 Nov 2026: "add an glass 3d
 * doodle of an student on page that lives on page and acts with text on page
 * like if we are introducing the ps then it will act like the ps is really
 * affecting him and when we tell how saekhi resolves your problems ... it
 * shows saekhi on his phone and saekhi releaving him from stress and actually
 * managing things"). No name and no gender, as the doodle before it
 * (dec-site-theme-doodle): the page calls it "you".
 *
 * It stays in the corner and takes a role for the section in the middle of
 * the screen: swamped by the problems the hero names (and flinching at each
 * new one), handing them to Saekhi on its phone in Try it, walking the road,
 * juggling apps that don't talk at the gap, calm while Saekhi plans, and
 * waving at the waitlist. Sections tell it what happened (lib/act.ts), so it
 * reacts to a chip landing in Today or a tab being opened.
 *
 * The 3D is real and cheap: the figure is five flat glass layers at
 * different depths in one CSS 3D scene, so it turns with the pointer and its
 * parts move against each other; what swirls round its head is a ring in
 * 3D, passing behind the head and in front of it. Every move is transform or
 * opacity, on the compositor. Reduced motion: it still changes role, without
 * moving. It is decoration for sighted readers - everything it says, the
 * page already says - so it is hidden from screen readers.
 */

type Pt = [number, number];
type PhoneAt = { x: number; y: number; r?: number; s?: number };
type Pose = { l: Pt; r: Pt; lIn?: boolean; rIn?: boolean; head?: number; lean?: number; phone?: PhoneAt };
type Eyes = "open" | "wide" | "down" | "up" | "side" | "happy" | "closed";
type Mouth = "wavy" | "flat" | "smile" | "grin" | "o" | "hmm" | "talk";
type Brows = "worried" | "raised" | "neutral" | "none";
type Screen = "today" | "road" | "card" | "voice" | "read" | "check";
type Fx = "stress" | "checks" | "idea" | "waves" | "question" | "bubbles" | "confetti" | "none";
type Orbit = "pains" | "apps" | null;

type Role = { pose: keyof typeof POSES; eyes: Eyes; mouth: Mouth; brows: Brows; fx: Fx; orbit?: Orbit; screen?: Screen; line: string };

const SHOULDER_L: Pt = [68, 131];
const SHOULDER_R: Pt = [132, 131];
const UPPER = 36;
const FORE = 38;

const POSES = {
  stressed: { l: [72, 62], r: [128, 62], head: 0, lean: 0 },
  hold: { l: [86, 166], r: [114, 166], head: 6, phone: { x: 100, y: 152 } },
  look: { l: [86, 160], r: [114, 160], head: 4, phone: { x: 100, y: 146 } },
  lean: { l: [72, 52], r: [116, 162], head: -6, lean: -3, phone: { x: 108, y: 150, r: 6 } },
  chin: { l: [86, 172], r: [106, 106], rIn: true, head: 7, phone: { x: 90, y: 160, r: -8, s: 0.92 } },
  talk: { l: [80, 190], r: [126, 108], rIn: true, head: -4, phone: { x: 124, y: 96, r: 14, s: 0.86 } },
  shrug: { l: [34, 150], r: [166, 150], head: -5 },
  raise: { l: [52, 36], r: [106, 196], head: -6, lean: -2 },
  wave: { l: [86, 166], r: [166, 56], head: -5, phone: { x: 88, y: 156, r: -10, s: 0.9 } },
  cheer: { l: [44, 40], r: [156, 40], head: 0 },
  rest: { l: [94, 196], r: [106, 196], head: 5 },
} satisfies Record<string, Pose>;

/** What the student says to each problem the hero names, in order (Hero.tsx PAINS). */
const PAIN_LINES = [
  "Next month?! I haven't even started.",
  "Which group said the quiz moved?",
  "Okay. Monday. For real this time.",
  "I read this last week. Didn't I?",
  "Where do I even start?",
  "Tomorrow?! Since when?",
];

const ROLES: Record<string, Role> = {
  top: { pose: "stressed", eyes: "wide", mouth: "wavy", brows: "worried", fx: "stress", orbit: "pains", line: PAIN_LINES[0] },
  try: { pose: "hold", eyes: "down", mouth: "o", brows: "raised", fx: "none", screen: "today", line: "Wait. I can just hand all of this to Saekhi?" },
  "see:road": { pose: "look", eyes: "down", mouth: "smile", brows: "neutral", fx: "none", screen: "road", line: "One step a day. That I can do." },
  "see:day": { pose: "lean", eyes: "happy", mouth: "smile", brows: "none", fx: "none", screen: "today", line: "My whole day, finally in one place." },
  "see:learn": { pose: "chin", eyes: "up", mouth: "hmm", brows: "raised", fx: "idea", screen: "card", line: "It brings things back before I forget." },
  "see:horizon": { pose: "talk", eyes: "open", mouth: "talk", brows: "raised", fx: "waves", screen: "voice", line: "Still being built: I'll just say my goal." },
  gap: { pose: "shrug", eyes: "side", mouth: "flat", brows: "worried", fx: "none", orbit: "apps", line: "Calendar, chatbot, course app. None of them talk." },
  how: { pose: "lean", eyes: "happy", mouth: "grin", brows: "none", fx: "checks", screen: "today", line: "I pick the goal. Saekhi plans the day around me." },
  ai: { pose: "chin", eyes: "down", mouth: "hmm", brows: "neutral", fx: "none", screen: "read", line: "My phone reads it. The maths plans it." },
  why: { pose: "rest", eyes: "happy", mouth: "smile", brows: "none", fx: "none", line: "Abhishek is building this for days like mine." },
  faq: { pose: "raise", eyes: "open", mouth: "o", brows: "raised", fx: "question", line: "I had questions too. Fair ones." },
  join: { pose: "wave", eyes: "happy", mouth: "grin", brows: "none", fx: "bubbles", screen: "check", line: "Join me? One email, and you're on the list." },
  joined: { pose: "cheer", eyes: "happy", mouth: "grin", brows: "none", fx: "confetti", line: "We're on the list! See you on launch day." },
  end: { pose: "rest", eyes: "closed", mouth: "smile", brows: "none", fx: "bubbles", line: "Less on my mind now." },
};

/** What it says when a chip lands in Today in Try it (Playground.tsx's labels). */
function caughtLine(label: string) {
  if (label.startsWith("CN quiz")) return "Quiz, Thursday at 9. It's in my day.";
  if (label.startsWith("Call Mum")) return "Call Mum at 7. I won't forget now.";
  if (label.includes("done")) return "One step done. Phew.";
  if (label.includes("→")) return "Later still counts. Moved, not lost.";
  if (label.startsWith("Again")) return "It'll ask me again soon.";
  if (label.startsWith("Kept")) return "Remembered it!";
  return "In my day. Phew.";
}

const PAINS_ORBIT: { icon: LucideIcon; label: string }[] = [
  { icon: MessageCircle, label: "Quiz moved?" },
  { icon: Mail, label: "Shortlist out" },
  { icon: FileText, label: "Lab due" },
  { icon: Users, label: "+12 groups" },
];
const APPS_ORBIT: { icon: LucideIcon; label: string }[] = [
  { icon: CalendarDays, label: "Calendar" },
  { icon: MessageSquareText, label: "Chatbot" },
  { icon: BookOpen, label: "Course app" },
  { icon: StickyNote, label: "Notes" },
];

/* ---- The arm, solved from where the hand should be ---- */

const deg = (r: number) => (r * 180) / Math.PI;
const rad = (d: number) => (d * Math.PI) / 180;
/** The angle of a direction, with straight down as 0 and left as +90 (SVG's rotate turns clockwise). */
const dirAngle = (x: number, y: number) => deg(Math.atan2(-x, y));
const norm = (a: number) => ((((a + 180) % 360) + 360) % 360) - 180;

/** Shoulder and elbow angles that put the hand at `h`, elbow outward unless `inward`. */
function solve(s: Pt, h: Pt, left: boolean, inward?: boolean): [number, number] {
  const dx = h[0] - s[0];
  const dy = h[1] - s[1];
  const d = Math.min(Math.max(Math.hypot(dx, dy), Math.abs(UPPER - FORE) + 0.5), UPPER + FORE - 0.5);
  const base = dirAngle(dx, dy);
  const alpha = deg(Math.acos((UPPER * UPPER + d * d - FORE * FORE) / (2 * UPPER * d)));
  const elbow = (a: number): Pt => [s[0] - UPPER * Math.sin(rad(a)), s[1] + UPPER * Math.cos(rad(a))];
  const [a1, a2] = [base + alpha, base - alpha];
  const outward = left ? elbow(a1)[0] < elbow(a2)[0] : elbow(a1)[0] > elbow(a2)[0];
  const a = outward !== !!inward ? a1 : a2;
  const e = elbow(a);
  return [a, norm(dirAngle(h[0] - e[0], h[1] - e[1]) - a)];
}

/* ---- The glass ---- */

const INK = "hsl(238 52% 30% / 0.62)";
const RIM = "rgb(255 255 255 / 0.9)";

const Defs = memo(function Defs() {
  return (
    <defs>
      <linearGradient id="st-hoodie" x1="0" y1="0" x2="0.35" y2="1">
        <stop offset="0" stopColor="hsl(226 78% 70%)" stopOpacity="0.9" />
        <stop offset="0.55" stopColor="hsl(242 68% 66%)" stopOpacity="0.72" />
        <stop offset="1" stopColor="hsl(258 62% 70%)" stopOpacity="0" />
      </linearGradient>
      <linearGradient id="st-sleeve" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stopColor="hsl(226 80% 74%)" stopOpacity="0.95" />
        <stop offset="1" stopColor="hsl(246 66% 64%)" stopOpacity="0.85" />
      </linearGradient>
      <radialGradient id="st-skin" cx="0.38" cy="0.32" r="0.75">
        <stop offset="0" stopColor="hsl(30 90% 95%)" stopOpacity="0.98" />
        <stop offset="0.6" stopColor="hsl(26 62% 84%)" stopOpacity="0.94" />
        <stop offset="1" stopColor="hsl(18 46% 74%)" stopOpacity="0.92" />
      </radialGradient>
      <linearGradient id="st-hair" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stopColor="hsl(236 40% 34%)" stopOpacity="0.95" />
        <stop offset="1" stopColor="hsl(242 48% 18%)" stopOpacity="0.95" />
      </linearGradient>
      <linearGradient id="st-sheen" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stopColor="#fff" stopOpacity="0.85" />
        <stop offset="1" stopColor="#fff" stopOpacity="0" />
      </linearGradient>
      <linearGradient id="st-phone" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stopColor="hsl(234 34% 26%)" stopOpacity="0.95" />
        <stop offset="1" stopColor="hsl(236 40% 12%)" stopOpacity="0.95" />
      </linearGradient>
      <linearGradient id="st-screen" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stopColor="#fff" />
        <stop offset="1" stopColor="hsl(224 80% 92%)" />
      </linearGradient>
      <linearGradient id="st-edge" gradientUnits="userSpaceOnUse" x1="0" y1="114" x2="0" y2="236">
        <stop offset="0" stopColor="hsl(238 52% 30%)" stopOpacity="0.62" />
        <stop offset="0.6" stopColor="hsl(238 52% 30%)" stopOpacity="0.4" />
        <stop offset="1" stopColor="hsl(238 52% 30%)" stopOpacity="0" />
      </linearGradient>
      <linearGradient id="st-rim" gradientUnits="userSpaceOnUse" x1="0" y1="118" x2="0" y2="220">
        <stop offset="0" stopColor="#fff" stopOpacity="0.95" />
        <stop offset="1" stopColor="#fff" stopOpacity="0" />
      </linearGradient>
      <radialGradient id="st-aura" cx="0.5" cy="0.5" r="0.5">
        <stop offset="0" stopColor="hsl(226 90% 80%)" stopOpacity="0.55" />
        <stop offset="0.6" stopColor="hsl(258 80% 86%)" stopOpacity="0.25" />
        <stop offset="1" stopColor="hsl(258 80% 86%)" stopOpacity="0" />
      </radialGradient>
    </defs>
  );
});

/** One flat layer of the figure, at a depth in the scene. */
function Layer({ z, children, className }: { z: number; children: ReactNode; className?: string }) {
  return (
    <svg viewBox="0 0 200 240" className={cn("st-layer", className)} style={{ transform: `translateZ(${z}px)` }}>
      {children}
    </svg>
  );
}

const on = (when: boolean) => cn("st-fade", when ? "opacity-100" : "opacity-0");

const Arm = memo(function Arm({ s, a, b, side }: { s: Pt; a: number; b: number; side: "l" | "r" }) {
  return (
    <g className="st-joint" style={{ transform: `translate(${s[0]}px, ${s[1]}px) rotate(${a.toFixed(1)}deg)` }}>
      <path d={`M0 0 L0 ${UPPER}`} stroke={INK} strokeWidth={15.5} strokeLinecap="round" />
      <path d={`M0 0 L0 ${UPPER}`} stroke="url(#st-sleeve)" strokeWidth={12} strokeLinecap="round" />
      <path d={`M${side === "l" ? -3 : 3} 2 L${side === "l" ? -3 : 3} ${UPPER - 4}`} stroke={RIM} strokeOpacity={0.55} strokeWidth={2.2} strokeLinecap="round" />
      <g className="st-joint" style={{ transform: `translate(0px, ${UPPER}px) rotate(${b.toFixed(1)}deg)` }}>
        <g className={side === "r" ? "st-wave-arm" : undefined}>
          <path d={`M0 0 L0 ${FORE}`} stroke={INK} strokeWidth={14.5} strokeLinecap="round" />
          <path d={`M0 0 L0 ${FORE}`} stroke="url(#st-sleeve)" strokeWidth={11} strokeLinecap="round" />
          <path d={`M0 ${FORE - 5} L0 ${FORE - 1}`} stroke="hsl(232 60% 88%)" strokeWidth={11} strokeLinecap="round" opacity={0.9} />
          <circle cx={0} cy={FORE + 5} r={7.4} fill="url(#st-skin)" stroke={INK} strokeWidth={1.8} />
          <circle cx={-2.4} cy={FORE + 2.6} r={2.2} fill="#fff" opacity={0.7} />
        </g>
      </g>
    </g>
  );
});

function PhoneScreen({ screen, live }: { screen?: Screen; live: boolean }) {
  const s = (k: Screen) => on(screen === k);
  return (
    <g>
      <g className={s("today")}>
        <rect x={-11} y={-21} width={12} height={2.6} rx={1.3} fill="hsl(238 52% 30% / 0.55)" />
        {[-13, -3, 7].map((y, i) => (
          <g key={y} className="st-row" style={{ ["--i" as string]: i }}>
            <rect x={-12} y={y} width={24} height={8} rx={2.4} fill="#fff" stroke="hsl(228 59% 49% / 0.18)" strokeWidth={0.6} />
            <circle cx={-8.5} cy={y + 4} r={1.6} fill={i === 1 ? "hsl(var(--primary))" : "hsl(var(--sun))"} />
            <rect x={-5} y={y + 2.2} width={i === 2 ? 9 : 13} height={1.6} rx={0.8} fill="hsl(238 52% 30% / 0.6)" />
            <rect x={-5} y={y + 4.8} width={8} height={1.2} rx={0.6} fill="hsl(238 52% 30% / 0.28)" />
          </g>
        ))}
        <rect x={-12} y={17} width={24} height={4} rx={2} fill="hsl(var(--primary) / 0.16)" />
      </g>
      <g className={s("road")}>
        <path d="M-6 16 C-6 10 6 10 6 4 C6 -2 -6 -2 -6 -8 C-6 -14 5 -14 5 -19" fill="none" stroke="hsl(var(--primary))" strokeWidth={1.4} strokeDasharray="1.2 2.6" strokeLinecap="round" />
        {[[-6, 16], [6, 4], [-6, -8]].map(([x, y], i) => (
          <circle key={i} cx={x} cy={y} r={2.4} fill={i === 0 ? "hsl(var(--primary))" : "#fff"} stroke="hsl(var(--primary))" strokeWidth={1} />
        ))}
        <path d="M5 -19 V-25 L10 -23 L5 -21" fill="hsl(var(--sun))" stroke="hsl(var(--sun))" strokeWidth={0.8} strokeLinejoin="round" />
      </g>
      <g className={s("card")}>
        <rect x={-11} y={-15} width={22} height={24} rx={3} fill="#fff" stroke="hsl(228 59% 49% / 0.25)" strokeWidth={0.7} />
        <rect x={-7} y={-10} width={14} height={1.8} rx={0.9} fill="hsl(238 52% 30% / 0.6)" />
        <rect x={-7} y={-6} width={10} height={1.4} rx={0.7} fill="hsl(238 52% 30% / 0.3)" />
        <text x={0} y={6} textAnchor="middle" fontSize={9} fontWeight={700} fill="hsl(var(--primary))">?</text>
        <rect x={-11} y={13} width={10} height={5} rx={2.5} fill="hsl(var(--primary) / 0.15)" />
        <rect x={1} y={13} width={10} height={5} rx={2.5} fill="hsl(var(--primary))" />
      </g>
      <g className={s("voice")}>
        {[-9, -5, -1, 3, 7].map((x, i) => (
          <rect key={x} x={x} y={-6} width={2.2} height={12} rx={1.1} fill="hsl(var(--primary))" className={live && screen === "voice" ? "st-bar" : undefined} style={{ ["--i" as string]: i }} />
        ))}
        <circle cx={0} cy={14} r={4.4} fill="hsl(var(--primary))" />
      </g>
      {/* Reading a message on the phone: lines of text, a found date lit, a scan passing over. */}
      <g className={s("read")}>
        <rect x={-12} y={-19} width={24} height={22} rx={3} fill="#fff" stroke="hsl(228 59% 49% / 0.2)" strokeWidth={0.6} />
        {[-15, -11, -7, -3].map((y, i) => (
          <rect key={y} x={-9} y={y} width={i === 3 ? 10 : 18} height={1.6} rx={0.8} fill="hsl(238 52% 30% / 0.35)" />
        ))}
        <rect x={-10} y={-8} width={12} height={3.4} rx={1.2} fill="hsl(var(--primary) / 0.22)" />
        <rect x={-12} y={-19} width={24} height={2} fill="hsl(var(--primary) / 0.5)" className={live && screen === "read" ? "st-scan" : undefined} />
        <rect x={-12} y={8} width={24} height={9} rx={2.4} fill="hsl(var(--primary))" />
        <rect x={-8} y={11.6} width={12} height={1.8} rx={0.9} fill="#fff" />
      </g>
      <g className={s("check")}>
        <circle cx={0} cy={-2} r={9} fill="hsl(var(--live) / 0.14)" stroke="hsl(var(--live))" strokeWidth={1.4} />
        <path d="M-4 -2 L-1 1 L4.5 -5" fill="none" stroke="hsl(var(--live))" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round" />
        <rect x={-9} y={11} width={18} height={2} rx={1} fill="hsl(238 52% 30% / 0.35)" />
      </g>
    </g>
  );
}

/**
 * Blinking and darting eyes are set straight on the elements by timers, not
 * by CSS animations: an animation inside an SVG runs on the main thread and
 * redraws its layer every frame, which on a slow phone was three quarters
 * of the main thread (measured 1 Nov 2026). A timer costs one small redraw
 * when something actually moves.
 */
function useEyes(eyes: Eyes, live: boolean) {
  const ref = useRef<SVGGElement>(null);
  useEffect(() => {
    const g = ref.current;
    if (!g || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    let t = 0;
    let u = 0;
    const blink = () => {
      g.style.setProperty("--blink", "0.08");
      u = window.setTimeout(() => g.style.setProperty("--blink", "1"), 130);
      t = window.setTimeout(blink, 3600 + Math.random() * 3000);
    };
    t = window.setTimeout(blink, 2200 + Math.random() * 2000);
    return () => {
      window.clearTimeout(t);
      window.clearTimeout(u);
    };
  }, []);
  useEffect(() => {
    const g = ref.current;
    if (!g) return;
    const at = (x: number, y: number) => {
      g.style.setProperty("--dx", `${x}px`);
      g.style.setProperty("--dy", `${y}px`);
    };
    at(0, 0);
    if (!live || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    if (eyes !== "wide" && eyes !== "side") return;
    const spots: [number, number][] = eyes === "wide" ? [[-1.8, 0], [1.8, -0.6], [0, 1.4], [1.4, 0.8], [-1.2, -0.8]] : [[-2.6, 0], [2.6, 0]];
    let k = 0;
    const id = window.setInterval(() => {
      if (!g.closest(".st-scrolling")) at(...spots[k++ % spots.length]);
    }, eyes === "wide" ? 650 : 1100);
    return () => window.clearInterval(id);
  }, [eyes, live]);
  return ref;
}

function Face({ eyes, mouth, brows, live }: { eyes: Eyes; mouth: Mouth; brows: Brows; live: boolean }) {
  const ref = useEyes(eyes, live);
  const pupils = eyes === "open" || eyes === "wide" || eyes === "down" || eyes === "up" || eyes === "side";
  const gaze: Record<string, [number, number]> = { down: [0, 2.6], up: [2.2, -2.6], wide: [0, 0], open: [0, 0], side: [0, 0] };
  const [gx, gy] = gaze[eyes] ?? [0, 0];
  const follow = eyes === "open" ? 1 : 0;
  const r = eyes === "wide" ? 6.6 : 5.6;
  return (
    <g>
      {/* Eyes: glass whites and pupils that follow the pointer when nothing else holds their attention. */}
      <g ref={ref} className={cn("st-pupils", on(pupils))}>
        {[88, 112].map((cx) => (
          <g key={cx} className="st-eye">
            <ellipse cx={cx} cy={81} rx={r - 0.6} ry={r} fill="#fff" stroke={INK} strokeWidth={1.7} className="st-fade" />
            <g
              className="st-pupil"
              style={{ ["--gx" as string]: `${gx}px`, ["--gy" as string]: `${gy}px`, ["--f" as string]: follow } as CSSProperties}
            >
              <circle cx={cx} cy={81} r={eyes === "wide" ? 2 : 2.9} fill="hsl(238 50% 18%)" />
              <circle cx={cx - 1} cy={79.8} r={0.9} fill="#fff" />
            </g>
            {eyes === "down" && <path d={`M${cx - 5.4} 79 Q${cx} 74 ${cx + 5.4} 79`} fill="url(#st-skin)" stroke={INK} strokeWidth={1.5} />}
          </g>
        ))}
      </g>
      <path d="M82 82 Q88 75 94 82 M106 82 Q112 75 118 82" fill="none" stroke={INK} strokeWidth={2.4} strokeLinecap="round" className={on(eyes === "happy")} />
      <path d="M82 80 Q88 85 94 80 M106 80 Q112 85 118 80" fill="none" stroke={INK} strokeWidth={2.4} strokeLinecap="round" className={on(eyes === "closed")} />

      {/* Brows */}
      <path d="M80 72 L94 66 M120 72 L106 66" fill="none" stroke={INK} strokeWidth={2.4} strokeLinecap="round" className={on(brows === "worried")} />
      <path d="M81 68 Q87 63 94 66 M106 66 Q113 63 119 68" fill="none" stroke={INK} strokeWidth={2.2} strokeLinecap="round" className={on(brows === "raised")} />
      <path d="M82 70 Q88 68 94 70 M106 70 Q112 68 118 70" fill="none" stroke={INK} strokeWidth={2.2} strokeLinecap="round" className={on(brows === "neutral")} />

      {/* Cheeks, when it's happy */}
      <g className={on(eyes === "happy" || eyes === "closed" || mouth === "grin")}>
        <ellipse cx={79} cy={91} rx={5} ry={3} fill="hsl(340 80% 72% / 0.4)" />
        <ellipse cx={121} cy={91} rx={5} ry={3} fill="hsl(340 80% 72% / 0.4)" />
      </g>

      {/* Mouths */}
      <path d="M89 98 q2.75 -3 5.5 0 t5.5 0 t5.5 0 t5.5 0" fill="none" stroke={INK} strokeWidth={2.2} strokeLinecap="round" className={on(mouth === "wavy")} />
      <path d="M93 98 H107" stroke={INK} strokeWidth={2.2} strokeLinecap="round" className={on(mouth === "flat")} />
      <path d="M90 95 Q100 104 110 95" fill="none" stroke={INK} strokeWidth={2.4} strokeLinecap="round" className={on(mouth === "smile")} />
      <g className={on(mouth === "grin")}>
        <path d="M89 94 Q100 108 111 94 Z" fill="hsl(238 50% 22% / 0.85)" stroke={INK} strokeWidth={1.6} strokeLinejoin="round" />
        <path d="M93 98.5 Q100 102 107 98.5" fill="none" stroke="hsl(350 80% 76%)" strokeWidth={2.4} strokeLinecap="round" />
      </g>
      <ellipse cx={100} cy={98} rx={3.6} ry={4.4} fill="hsl(238 50% 22% / 0.8)" className={on(mouth === "o")} />
      <g className={on(mouth === "talk")}>
        <ellipse cx={100} cy={98} rx={4} ry={3.6} fill="hsl(238 50% 22% / 0.8)" className={live && mouth === "talk" ? "st-talk" : undefined} />
      </g>
      <path d="M94 99 Q101 95.5 108 99.5" fill="none" stroke={INK} strokeWidth={2.2} strokeLinecap="round" className={on(mouth === "hmm")} />
    </g>
  );
}

function Orb({ icon: I, label, i, n }: { icon: LucideIcon; label: string; i: number; n: number }) {
  return (
    <span className="st-orb" style={{ ["--a" as string]: `${(360 / n) * i}deg`, ["--d" as string]: `${(-9 / n) * i}s` } as CSSProperties}>
      <span className="st-chip">
        <I className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
        <span className="st-chip-label">{label}</span>
      </span>
    </span>
  );
}

/*
 * The parts that do not change when the head flinches or a line changes are
 * memoised, so a flinch re-renders a class name and not four hundred shapes.
 */
const Hoodie = memo(function Hoodie({ lean }: { lean: number }) {
  return (
    <g className="st-body" style={{ transform: `rotate(${lean}deg)` }}>
      <path d="M100 114 C83 114 69 118 61 129 C53 140 50 166 48 238 L152 238 C150 166 147 140 139 129 C131 118 117 114 100 114 Z" fill="url(#st-hoodie)" />
      {/* The edge of the glass, fading out where the figure does. */}
      <path
        d="M48 238 C50 166 53 140 61 129 C69 118 83 114 100 114 C117 114 131 118 139 129 C147 140 150 166 152 238"
        fill="none"
        stroke="url(#st-edge)"
        strokeWidth={2}
        strokeLinejoin="round"
      />
      {/* Light caught inside the glass: a bright rim down one side, a soft one down the other. */}
      <path d="M56 214 C57 168 59 146 65 135 C72 124 85 119 100 118.5" fill="none" stroke="url(#st-rim)" strokeWidth={2.4} strokeLinecap="round" />
      <path d="M144 200 C143 166 141 147 136 137" fill="none" stroke="url(#st-rim)" strokeWidth={1.6} strokeLinecap="round" opacity={0.6} />
      <path d="M70 150 C72 140 78 133 86 129" fill="none" stroke="#fff" strokeOpacity={0.5} strokeWidth={7} strokeLinecap="round" />
      <path d="M78 121 C82 106 118 106 122 121 C114 130 86 130 78 121 Z" fill="hsl(232 76% 80% / 0.85)" stroke={INK} strokeWidth={1.8} />
      <path d="M93 130 L91 156 M107 130 L109 156" stroke={INK} strokeWidth={1.6} strokeLinecap="round" />
      <circle cx={91} cy={158} r={2} fill="#fff" stroke={INK} strokeWidth={1.2} />
      <circle cx={109} cy={158} r={2} fill="#fff" stroke={INK} strokeWidth={1.2} />
      <path d="M74 200 C90 194 110 194 126 200 L128 224" fill="none" stroke={INK} strokeOpacity={0.4} strokeWidth={1.6} strokeLinecap="round" />
    </g>
  );
});

const HeadArt = memo(function HeadArt({ head, eyes, mouth, brows, live }: { head: number; eyes: Eyes; mouth: Mouth; brows: Brows; live: boolean }) {
  return (
    <g className="st-head" style={{ transform: `rotate(${head}deg)` }}>
      <path d="M93 104 L93 116 L107 116 L107 104 Z" fill="url(#st-skin)" stroke={INK} strokeWidth={1.6} />
      <path d="M69 74 c-8 0 -8 15 0 15 M131 74 c8 0 8 15 0 15" fill="url(#st-skin)" stroke={INK} strokeWidth={1.8} />
      <circle cx={100} cy={78} r={32} fill="url(#st-skin)" stroke={INK} strokeWidth={2} />
      <path d="M74 92 A28 28 0 0 0 108 104.5" fill="none" stroke="#fff" strokeOpacity={0.6} strokeWidth={2} strokeLinecap="round" />
      <ellipse cx={86} cy={62} rx={10} ry={6} fill="#fff" opacity={0.5} transform="rotate(-24 86 62)" />
      {/* Messy hair, in navy glass */}
      <path
        d="M67 80 C61 54 76 38 95 40 C101 31 121 32 126 45 C137 49 140 66 133 80 C128 69 118 63 105 64 C97 58 85 59 79 68 C74 70 70 75 67 80 Z"
        fill="url(#st-hair)"
        stroke={INK}
        strokeWidth={1.8}
        strokeLinejoin="round"
      />
      <path d="M95 40 l-5 -10 M112 37 l6 -9 M126 46 l10 -3 M80 46 l-8 -6" stroke="hsl(238 48% 22%)" strokeWidth={3} strokeLinecap="round" />
      <path d="M82 50 C90 43 102 42 112 44" fill="none" stroke="#fff" strokeOpacity={0.45} strokeWidth={2.6} strokeLinecap="round" />
      <Face eyes={eyes} mouth={mouth} brows={brows} live={live} />
    </g>
  );
});

/** One of the little things it thinks and does: its own layer, moved whole, so the compositor animates it. */
function Bit({ children, className, style }: { children: ReactNode; className: string; style?: CSSProperties }) {
  return (
    <svg viewBox="0 0 200 240" className={cn("st-layer", className)} style={style}>
      {children}
    </svg>
  );
}

const origin = (x: number, y: number) => ({ transformOrigin: `${(x / 200) * 100}% ${(y / 240) * 100}%` });

function Figure({ role, joy, live }: { role: Role; joy: boolean; live: boolean }) {
  const pose: Pose = POSES[role.pose];
  const [la, lb] = useMemo(() => solve(SHOULDER_L, pose.l, true, pose.lIn), [pose]);
  const [ra, rb] = useMemo(() => solve(SHOULDER_R, pose.r, false, pose.rIn), [pose]);
  const phone = pose.phone;
  const head = pose.head ?? 0;
  const lean = pose.lean ?? 0;
  const eyes: Eyes = joy ? "happy" : role.eyes;
  const mouth: Mouth = joy ? "grin" : role.mouth;
  const screen: Screen | undefined = joy && phone ? "check" : role.screen;
  const fx = role.fx;
  const stressed = role.fx === "stress";

  return (
    <div className={cn("st-scene", live && role.pose === "wave" && "st-waving")}>
      <div className="st-float">
        <div className="st-tilt">
          {/* Behind: the light it stands in. */}
          <Layer z={-26}>
            <Defs />
            <ellipse cx={100} cy={120} rx={92} ry={98} fill="url(#st-aura)" className={cn("st-fade", stressed ? "opacity-60" : "opacity-100")} />
            <ellipse cx={100} cy={232} rx={58} ry={6} fill="hsl(238 60% 30% / 0.14)" />
          </Layer>

          {/* The hoodie */}
          <Layer z={0}>
            <Hoodie lean={lean} />
          </Layer>

          {/* The head */}
          {/* Its shaking and flinching move the head's whole layer, on the compositor. */}
          <Layer z={10} className={cn("st-headl", live && stressed && "st-jitter")}>
            <HeadArt head={head} eyes={eyes} mouth={mouth} brows={role.brows} live={live} />
          </Layer>

          {/* The phone, with Saekhi open on it */}
          <Layer z={14}>
            <g
              className="st-joint st-fade"
              style={{
                transform: phone
                  ? `translate(${phone.x}px, ${phone.y}px) rotate(${phone.r ?? 0}deg) scale(${phone.s ?? 1})`
                  : "translate(100px, 200px) rotate(0deg) scale(0.2)",
                opacity: phone ? 1 : 0,
              }}
            >
              <rect x={-18} y={-30} width={36} height={60} rx={8} fill="url(#st-phone)" stroke={RIM} strokeOpacity={0.6} strokeWidth={1.2} />
              <rect x={-15} y={-26} width={30} height={52} rx={5} fill="url(#st-screen)" className={joy ? "st-flash" : undefined} />
              <rect x={-5} y={-24.5} width={10} height={2.4} rx={1.2} fill="hsl(236 40% 12%)" />
              <PhoneScreen screen={screen} live={live} />
              <path d="M-14 -24 L-4 -24 L-14 4 Z" fill="#fff" opacity={0.28} />
            </g>
          </Layer>

          {/* The arms, solved from where the hands should be */}
          <Layer z={20}>
            <Arm s={SHOULDER_L} a={la} b={lb} side="l" />
            <Arm s={SHOULDER_R} a={ra} b={rb} side="r" />
          </Layer>

          {/* Little things it thinks and does, each its own layer moved whole. */}
          <div className="st-fxl">
            {live && (
              <>
            {fx === "stress" && (
              <>
                <Bit className="st-sweat">
                  <path d="M138 52 c4 6 6 10 6 13 a6 6 0 0 1 -12 0 c0 -3 2 -7 6 -13 z" fill="hsl(200 90% 80% / 0.8)" stroke={INK} strokeWidth={1.4} />
                </Bit>
                <Bit className="st-scribble">
                  <path d="M76 22 l6 -8 l6 8 l6 -8 M104 16 l6 -8 l6 8 l6 -8" fill="none" stroke="hsl(var(--sun))" strokeWidth={2.4} strokeLinecap="round" strokeLinejoin="round" />
                </Bit>
              </>
            )}
            {(fx === "bubbles" || fx === "confetti") &&
              [
                [36, 150, 6, 0],
                [164, 120, 4.5, 1.1],
                [150, 60, 3.5, 2.2],
                [44, 90, 3, 1.6],
              ].map(([x, y, r, d], i) => (
                <Bit key={i} className="st-rise" style={{ animationDelay: `${d}s` }}>
                  <circle cx={x} cy={y} r={r} fill="rgb(255 255 255 / 0.55)" stroke="hsl(var(--primary) / 0.45)" strokeWidth={1} />
                  <circle cx={x - r * 0.35} cy={y - r * 0.35} r={r * 0.3} fill="#fff" />
                </Bit>
              ))}
            {fx === "checks" &&
              [
                [150, 112],
                [160, 140],
                [148, 168],
              ].map(([x, y], i) => (
                <Bit key={i} className="st-pop" style={{ ...origin(x, y), animationDelay: `${i * 0.45}s` }}>
                  <circle cx={x} cy={y} r={8} fill="rgb(255 255 255 / 0.85)" stroke="hsl(var(--live))" strokeWidth={1.4} />
                  <path d={`M${x - 3.5} ${y} l2.6 2.6 l4.6 -5`} fill="none" stroke="hsl(var(--live))" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round" />
                </Bit>
              ))}
            {fx === "idea" && (
              <Bit className="st-glow" style={origin(152, 36)}>
                <circle cx={152} cy={36} r={13} fill="rgb(255 255 255 / 0.8)" stroke={INK} strokeWidth={1.4} />
                <path d="M152 27 C157 27 160 31 160 35 C160 38 157 40 157 43 L147 43 C147 40 144 38 144 35 C144 31 147 27 152 27 Z" fill="hsl(48 100% 70% / 0.9)" stroke={INK} strokeWidth={1.2} />
                <circle cx={136} cy={58} r={3} fill="rgb(255 255 255 / 0.8)" stroke={INK} strokeWidth={1} />
                <circle cx={130} cy={66} r={1.8} fill="rgb(255 255 255 / 0.8)" stroke={INK} strokeWidth={1} />
              </Bit>
            )}
            {fx === "waves" &&
              [0, 1, 2].map((i) => (
                <Bit key={i} className="st-wave" style={{ animationDelay: `${i * 0.25}s` }}>
                  <path d={`M${140 + i * 6} ${80 - i * 2} q${6 + i * 2} ${12} 0 ${24 + i * 4}`} fill="none" stroke="hsl(var(--primary))" strokeWidth={2} strokeLinecap="round" />
                </Bit>
              ))}
            {fx === "question" && (
              <Bit className="st-bob-q">
                <circle cx={148} cy={34} r={14} fill="rgb(255 255 255 / 0.85)" stroke={INK} strokeWidth={1.4} />
                <text x={148} y={40} textAnchor="middle" fontSize={17} fontWeight={700} fill="hsl(var(--primary))">
                  ?
                </text>
              </Bit>
            )}
            {fx === "confetti" && (
              <Bit className="">
                {Array.from({ length: 10 }, (_, i) => (
                  <rect
                    key={i}
                    x={98}
                    y={30}
                    width={5}
                    height={8}
                    rx={1.5}
                    fill={["hsl(var(--primary))", "hsl(var(--sun))", "hsl(var(--mist))", "hsl(var(--dawn))", "hsl(var(--live))"][i % 5]}
                    className="st-confetti"
                    style={{ ["--cx" as string]: `${Math.cos((i / 10) * Math.PI * 2) * 70}px`, ["--cy" as string]: `${Math.sin((i / 10) * Math.PI * 2) * 50 - 20}px`, animationDelay: `${(i % 3) * 0.08}s` } as CSSProperties}
                  />
                ))}
              </Bit>
            )}
              </>
            )}
          </div>

          {/* What swirls round its head: a ring in 3D, through and behind it. */}
          <div className={cn("st-ring", role.orbit && live ? "st-ring-on" : "st-ring-in")}>
            <div className="st-ring-tilt">
              {(role.orbit === "apps" ? APPS_ORBIT : PAINS_ORBIT).map((o, i, all) => (
                <Orb key={o.label} {...o} i={i} n={all.length} />
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

/**
 * Which section is in the middle of the screen. The hero is the first
 * section and has no id; the footer counts as the end.
 */
function useSection() {
  const [at, setAt] = useState("top");
  useEffect(() => {
    // It takes its new role when the page stops moving, not mid-scroll: it
    // reacts to what you stopped to read, and a role change (a new pose
    // springing in) never lands on a frame the scroll needs (measured
    // 1 Nov 2026: changing during the scroll cost a slow phone a quarter of
    // a section's frames).
    let pending = "top";
    let t = 0;
    const settle = () => {
      window.clearTimeout(t);
      t = window.setTimeout(() => setAt(pending), 220);
    };
    const targets = [...document.querySelectorAll<HTMLElement>("main > section, body footer")];
    const io = new IntersectionObserver(
      (entries) => {
        for (const e of entries) {
          if (!e.isIntersecting) continue;
          const el = e.target as HTMLElement;
          pending = el.tagName === "FOOTER" ? "end" : el.id || "top";
          settle();
        }
      },
      { rootMargin: "-42% 0px -52% 0px" },
    );
    targets.forEach((t) => io.observe(t));
    window.addEventListener("scroll", settle, { passive: true });
    return () => {
      io.disconnect();
      window.removeEventListener("scroll", settle);
      window.clearTimeout(t);
    };
  }, []);
  return at;
}

export default function Student() {
  const section = useSection();
  const [tab, setTab] = useState(lastAct.tab?.id ?? "road");
  const [pain, setPain] = useState(lastAct.pain?.i ?? 0);
  const [joined, setJoined] = useState(!!lastAct.joined);
  const [react, setReact] = useState<{ line: string; n: number } | null>(null);
  const [talking, setTalking] = useState(true);
  const [hidden, setHidden] = useState(false);
  const root = useRef<HTMLDivElement>(null);
  const quiet = useRef(0);
  const reactT = useRef(0);
  // A flinch plays once on the head's layer, on the compositor, and React
  // never hears of it; the head then goes back to whatever it was doing.
  const flip = useRef(false);
  const flinchNow = () => {
    const el = root.current;
    const head = el?.querySelector<SVGSVGElement>(".st-headl");
    if (!el || !head || el.classList.contains("st-scrolling") || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const d = (flip.current = !flip.current) ? -1 : 1;
    head.animate(
      [
        { transform: "translateZ(10px)" },
        { transform: `translateZ(10px) translate(${2 * d}px, 3px) rotate(${7 * d}deg) scale(0.97)`, offset: 0.3 },
        { transform: "translateZ(10px)" },
      ],
      { duration: 550, easing: "cubic-bezier(0.3, 1.4, 0.5, 1)" },
    );
  };

  const key = section === "see" ? `see:${tab}` : (section === "join" || section === "end") && joined ? "joined" : section;
  const role = ROLES[key] ?? ROLES.top;
  const line = react?.line ?? (key === "top" ? PAIN_LINES[pain % PAIN_LINES.length] : role.line);
  const keyNow = useRef(key);
  keyNow.current = key;

  // Say it, then go quiet after a while; any new line says it again.
  const speak = () => {
    setTalking(true);
    window.clearTimeout(quiet.current);
    // Shorter on a phone, where the bubble sits over what you're reading.
    quiet.current = window.setTimeout(() => setTalking(false), innerWidth < 640 ? 3800 : 5600);
  };
  // A new line is said - except that at the top, where the problem line
  // changes every few seconds, it says the first three and then only
  // flinches at the rest, so it settles while you read (and stops costing
  // the phone anything).
  const said = useRef(0);
  useEffect(() => {
    if (key === "top" && !react) {
      if (said.current++ >= 3) return;
    } else said.current = key === "top" ? said.current : 0;
    speak();
  }, [line]); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    const onAct = (e: Event) => {
      const a = (e as CustomEvent<Act>).detail;
      if (a.kind === "tab") setTab(a.id);
      else if (a.kind === "pain") {
        // Past its first three, a new problem line is only a flinch: the
        // line it said stays, and nothing re-renders.
        if (keyNow.current === "top" && said.current < 3) setPain(a.i);
        if (keyNow.current === "top") flinchNow();
      } else if (a.kind === "joined") setJoined(true);
      else if (a.kind === "caught") {
        setReact((r) => ({ line: caughtLine(a.label), n: (r?.n ?? 0) + 1 }));
        window.clearTimeout(reactT.current);
        reactT.current = window.setTimeout(() => setReact(null), 2600);
      }
    };
    window.addEventListener(ACT, onAct);
    return () => {
      window.removeEventListener(ACT, onAct);
      window.clearTimeout(reactT.current);
      window.clearTimeout(quiet.current);
    };
  }, []);

  // It holds still while the page moves and picks up again when it stops:
  // every frame of a scroll is the page's. Set on the element, not in React
  // state, so starting and stopping cost no render.
  useEffect(() => {
    const el = root.current;
    if (!el) return;
    let t = 0;
    const on = () => {
      if (!el.classList.contains("st-scrolling")) el.classList.add("st-scrolling");
      window.clearTimeout(t);
      t = window.setTimeout(() => el.classList.remove("st-scrolling"), 200);
    };
    window.addEventListener("scroll", on, { passive: true });
    return () => {
      window.removeEventListener("scroll", on);
      window.clearTimeout(t);
    };
  }, []);

  // Out of the way while the keyboard is up on a phone.
  useEffect(() => {
    if (!matchMedia("(pointer: coarse)").matches) return;
    const field = (t: EventTarget | null) => t instanceof HTMLElement && t.matches("input, textarea, select");
    const inn = (e: FocusEvent) => field(e.target) && setHidden(true);
    const out = (e: FocusEvent) => field(e.target) && setHidden(false);
    document.addEventListener("focusin", inn);
    document.addEventListener("focusout", out);
    return () => {
      document.removeEventListener("focusin", inn);
      document.removeEventListener("focusout", out);
    };
  }, []);

  // It turns towards the pointer, and its eyes follow it. Mouse only; on a
  // phone it sways a little on its own instead (CSS).
  useEffect(() => {
    const el = root.current;
    if (!el || !matchMedia("(pointer: fine)").matches || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    let frame = 0;
    let px = 0;
    let py = 0;
    const move = (e: PointerEvent) => {
      px = e.clientX;
      py = e.clientY;
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        const r = el.getBoundingClientRect();
        const dx = Math.max(-1, Math.min(1, (px - (r.left + r.width / 2)) / (innerWidth * 0.6)));
        const dy = Math.max(-1, Math.min(1, (py - (r.top + r.height * 0.35)) / (innerHeight * 0.6)));
        // Set on the two elements that use them, not on the root: a custom
        // property on the root would restyle every part of the figure.
        const tilt = el.querySelector<HTMLElement>(".st-tilt");
        if (tilt) tilt.style.transform = `rotateX(${(-dy * 9).toFixed(2)}deg) rotateY(${(dx * 16).toFixed(2)}deg)`;
        const eyes = el.querySelector<SVGGElement>(".st-pupils");
        eyes?.style.setProperty("--lx", dx.toFixed(3));
        eyes?.style.setProperty("--ly", dy.toFixed(3));
      });
    };
    window.addEventListener("pointermove", move, { passive: true });
    return () => {
      window.removeEventListener("pointermove", move);
      cancelAnimationFrame(frame);
    };
  }, []);

  return (
    <div
      ref={root}
      aria-hidden="true"
      className={cn("student", !talking && "st-tucked", hidden && "st-hidden")}
      data-role={key}
    >
      <div key={`${line}-${react?.n ?? 0}`} className={cn("st-say", talking ? "st-say-on" : "st-say-off")}>
        {line}
      </div>
      <button
        type="button"
        tabIndex={-1}
        className="st-hit"
        onClick={() => {
          speak();
          flinchNow();
        }}
      >
        <Figure role={role} joy={!!react} live={talking} />
      </button>
    </div>
  );
}
