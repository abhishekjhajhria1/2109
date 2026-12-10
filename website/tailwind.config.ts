import type { Config } from "tailwindcss";
import animate from "tailwindcss-animate";

// Every colour, shadow and gradient is a token from src/index.css. Components
// use these names and never a raw value, so the whole look changes in one file.
// Since 10 Dec 2026 the look is the Pastel planner (dec-site-pastel-planner):
// paper, ink, and the five pastels of a planner, one per kind of thing in a
// day. Inside the drawn phones the same names give the app's own paper look
// (.phone-screen and .app-paper in index.css).
const token = (name: string) => `hsl(var(--${name}) / <alpha-value>)`;

export default {
  content: ["./*.html", "./investors/*.html", "./src/**/*.{ts,tsx}"],
  theme: {
    // The page's gutter either side, 1240px at most.
    container: { center: true, padding: { DEFAULT: "var(--gut)" }, screens: { "2xl": "1240px" } },
    extend: {
      colors: {
        background: token("background"),
        foreground: token("foreground"),
        surface: { DEFAULT: token("surface"), 2: token("surface-2") },
        border: token("border"),
        muted: { foreground: token("muted-foreground") },
        faint: token("faint"),
        // One pastel per kind of thing in a day: sky a class, mint study,
        // peach exercise, butter personal (and the highlighter), rose a deadline.
        pastel: {
          sky: token("sky"),
          mint: token("mint"),
          peach: token("peach"),
          butter: token("butter"),
          rose: token("rose"),
        },
        // The film's gold, kept as a name so a page not yet redrawn still
        // builds; it is the ink now (index.css).
        gold: { DEFAULT: token("gold"), hot: token("gold-hot") },
        primary: { DEFAULT: token("primary"), bright: token("primary-bright"), foreground: token("primary-foreground") },
        // The app's own colours, for the drawn phones.
        paper: token("paper"),
        ink: { DEFAULT: token("ink"), soft: token("ink-soft"), line: token("ink-line") },
      },
      fontWeight: { bold: "650", extrabold: "700" },
      fontFamily: {
        // Headlines: Fredoka, set at 600 - round and friendly, never heavy.
        display: ['"Fredoka Variable"', '"Fredoka"', "ui-rounded", "system-ui", "sans-serif"],
        // Everything else on the site: Figtree.
        sans: ['"Figtree Variable"', "system-ui", "-apple-system", '"Segoe UI"', "sans-serif"],
        // Inside the drawn phones, the app's own face: IBM Plex Sans for
        // everything you read (app/lib/design/paper/type.dart). The app says
        // its one sentence in Bricolage; a drawn phone sets that in Plex too.
        app: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
        serif: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
      },
      borderRadius: { lg: "0.75rem", xl: "1rem", "2xl": "1.5rem", "3xl": "2rem", "4xl": "2.5rem" },
      boxShadow: {
        // A sticker's hard ink shadow, and a smaller one for small things.
        sticker: "var(--sticker)",
        "sticker-sm": "var(--sticker-sm)",
        phone: "var(--shadow-phone)",
      },
      keyframes: {
        drift: {
          "0%, 100%": { transform: "translate3d(0, 0, 0) rotate(var(--r, 0deg))" },
          "50%": { transform: "translate3d(var(--dx, 4px), var(--dy, -8px), 0) rotate(calc(var(--r, 0deg) * -1))" },
        },
        marquee: { from: { transform: "translateX(0)" }, to: { transform: "translateX(-50%)" } },
        pulse: { "0%, 100%": { opacity: "1" }, "50%": { opacity: ".45" } },
      },
      animation: {
        drift: "drift var(--t, 6s) ease-in-out infinite",
        marquee: "marquee 40s linear infinite",
        "pulse-soft": "pulse 2.4s ease-in-out infinite",
      },
    },
  },
  plugins: [animate],
} satisfies Config;
