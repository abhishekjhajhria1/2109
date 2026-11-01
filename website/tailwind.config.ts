import type { Config } from "tailwindcss";
import animate from "tailwindcss-animate";

// Every colour, shadow and gradient is a token from src/index.css. Components
// use these names and never a raw value, so the whole look changes in one file.
const token = (name: string) => `hsl(var(--${name}) / <alpha-value>)`;

export default {
  content: ["./*.html", "./investors/*.html", "./src/**/*.{ts,tsx}"],
  theme: {
    container: { center: true, padding: { DEFAULT: "1.25rem", md: "2rem" }, screens: { "2xl": "1240px" } },
    extend: {
      colors: {
        background: token("background"),
        foreground: token("foreground"),
        surface: { DEFAULT: token("surface"), 2: token("surface-2") },
        border: token("border"),
        muted: { foreground: token("muted-foreground") },
        primary: { DEFAULT: token("primary"), bright: token("primary-bright"), foreground: token("primary-foreground") },
        paper: token("paper"),
        indigo: token("indigo"),
        navy: token("navy"),
        sun: { DEFAULT: token("sun"), soft: token("sun-soft") },
        dawn: token("dawn"),
        dusk: token("dusk"),
        ink: { DEFAULT: token("ink"), soft: token("ink-soft"), line: token("ink-line") },
        hoodie: token("hoodie"),
        scrap: token("scrap"),
        chat: token("chat"),
        live: token("live"),
        redpen: token("redpen"),
        highlighter: token("highlighter"),
        sticky: token("sticky"),
        tape: token("tape"),
        pencil: token("pencil"),
        rule: token("rule"),
        coming: token("coming"),
        chaos: {
          coral: token("coral"),
          amber: token("amber"),
          mint: token("mint"),
          rose: token("rose"),
          sky: token("sky"),
          violet: token("violet"),
        },
      },
      fontWeight: { bold: "600", extrabold: "650" },
      fontFamily: {
        // Headlines: Newsreader, set light and tight (since 1 Nov 2026).
        display: ['"Newsreader Display"', "Georgia", "serif"],
        // Everything else on the site: Geist.
        sans: ['"Geist Variable"', "system-ui", "sans-serif"],
        // Inside the drawn phones, the app's own faces: Fraunces and IBM Plex Sans.
        serif: ['"Fraunces Variable"', "Georgia", "serif"],
        app: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
        // Was Kalam, for notes in the margin (the notebook look, 30 Oct-1 Nov
        // 2026); a note is now plain small type.
        hand: ['"Geist Variable"', "system-ui", "sans-serif"],
      },
      borderRadius: { lg: "0.875rem", xl: "var(--radius)", "2xl": "1.5rem", "3xl": "2rem", "4xl": "2.5rem" },
      boxShadow: {
        glow: "var(--shadow-glow)",
        card: "var(--shadow-card)",
        phone: "var(--shadow-phone)",
      },
      backgroundImage: {
        aurora: "var(--gradient-aurora)",
        cta: "var(--gradient-cta)",
        "text-fade": "var(--gradient-text)",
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
