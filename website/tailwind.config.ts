import type { Config } from "tailwindcss";
import animate from "tailwindcss-animate";

// Every colour, shadow and gradient is a token from src/index.css. Components
// use these names and never a raw value, so the whole look changes in one file.
// Since 10 Dec 2026 the look is the app's own paper (dec-site-plates): warm
// white, ink, and the app's five muted fills, one per kind of thing in a day,
// each with a deep partner for the word that names it. Light and dark.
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
        rule: token("rule"),
        // One fill per kind of thing in a day: sky a class, mint study, peach
        // exercise, butter personal, rose a deadline. `-ink` is each one's deep
        // partner, for the word that names the kind.
        pastel: {
          sky: token("sky"),
          "sky-ink": token("sky-ink"),
          mint: token("mint"),
          "mint-ink": token("mint-ink"),
          peach: token("peach"),
          "peach-ink": token("peach-ink"),
          butter: token("butter"),
          "butter-ink": token("butter-ink"),
          rose: token("rose"),
          "rose-ink": token("rose-ink"),
        },
        // The film's gold, kept as a name so a page not yet redrawn still
        // builds; it is the ink now (index.css).
        gold: { DEFAULT: token("gold"), hot: token("gold-hot") },
        primary: { DEFAULT: token("primary"), bright: token("primary-bright"), foreground: token("primary-foreground") },
        // The app's own colours, for the drawn phones.
        paper: token("paper"),
        ink: { DEFAULT: token("ink"), soft: token("ink-soft"), line: token("ink-line") },
      },
      fontWeight: { bold: "600", extrabold: "700" },
      fontFamily: {
        // The one sentence a section: Bricolage Grotesque at the app's own
        // setting (app/lib/design/paper/type.dart), cut to that instance.
        display: ['"Bricolage Display"', '"Arial Narrow"', "system-ui", "sans-serif"],
        // Every other word, on the page and in the app: IBM Plex Sans.
        sans: ['"IBM Plex Sans"', "system-ui", "-apple-system", '"Segoe UI"', "sans-serif"],
        app: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
        serif: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
      },
      borderRadius: { lg: "0.75rem", xl: "1rem", "2xl": "1.5rem", "3xl": "2rem", "4xl": "2.5rem" },
      // Depth comes from paper, not shadows: the one "shadow" is a screen's
      // keyline.
      boxShadow: {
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
