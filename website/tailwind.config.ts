import type { Config } from "tailwindcss";
import animate from "tailwindcss-animate";

// Every colour, shadow and gradient is a token from src/index.css. Components
// use these names and never a raw value, so the whole look changes in one file.
const token = (name: string) => `hsl(var(--${name}) / <alpha-value>)`;

export default {
  content: ["./*.html", "./investors/*.html", "./src/**/*.{ts,tsx}"],
  theme: {
    container: { center: true, padding: { DEFAULT: "1rem", md: "2rem" }, screens: { "2xl": "1200px" } },
    extend: {
      colors: {
        background: token("background"),
        foreground: token("foreground"),
        surface: { DEFAULT: token("surface"), 2: token("surface-2") },
        border: token("border"),
        muted: { foreground: token("muted-foreground") },
        primary: { DEFAULT: token("primary"), bright: token("primary-bright"), foreground: token("primary-foreground") },
        paper: token("paper"),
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
      fontWeight: { bold: "600", extrabold: "620" },
      fontFamily: {
        display: ['"Fraunces Variable"', "Georgia", "serif"],
        sans: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
        serif: ['"Fraunces Variable"', "Georgia", "serif"],
        app: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
        // Handwriting, for notes in the margin: Kalam, by the Indian Type Foundry.
        hand: ["Kalam", '"Comic Neue"', "cursive"],
      },
      borderRadius: { lg: "var(--radius)", xl: "calc(var(--radius) + 4px)", "2xl": "calc(var(--radius) + 12px)" },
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
