import type { Config } from "tailwindcss";
import animate from "tailwindcss-animate";

// Every colour, shadow and gradient is a token from src/index.css. Components
// use these names and never a raw value, so the whole look changes in one file.
// Since 4 Dec 2026 the look is the home page's film (src/film/film.css): black,
// stone, ivory and one gold. Inside the drawn phones the same names give the
// app's own light theme (.phone-screen and .app-paper in index.css).
const token = (name: string) => `hsl(var(--${name}) / <alpha-value>)`;

export default {
  content: ["./*.html", "./investors/*.html", "./src/**/*.{ts,tsx}"],
  theme: {
    // The same measure as the home page's .wrap: the film's gutter either side, 1240px at most.
    container: { center: true, padding: { DEFAULT: "var(--gut)" }, screens: { "2xl": "1240px" } },
    extend: {
      colors: {
        background: token("background"),
        foreground: token("foreground"),
        surface: { DEFAULT: token("surface"), 2: token("surface-2") },
        border: token("border"),
        muted: { foreground: token("muted-foreground") },
        faint: token("faint"),
        gold: { DEFAULT: token("gold"), hot: token("gold-hot") },
        primary: { DEFAULT: token("primary"), bright: token("primary-bright"), foreground: token("primary-foreground") },
        paper: token("paper"),
        ink: { DEFAULT: token("ink"), soft: token("ink-soft"), line: token("ink-line") },
        hoodie: token("hoodie"),
        scrap: token("scrap"),
        chat: token("chat"),
        live: token("live"),
        coming: token("coming"),
        chaos: {
          coral: token("coral"),
          amber: token("amber"),
          mint: token("mint"),
          sky: token("sky"),
        },
      },
      fontWeight: { bold: "600", extrabold: "650" },
      fontFamily: {
        // Headlines: Newsreader at its display optical size, set light (the film's type).
        display: ['"Newsreader Variable"', '"Iowan Old Style"', "Georgia", "serif"],
        // Everything else on the site: Geist.
        sans: ['"Geist Variable"', "system-ui", "-apple-system", '"Segoe UI"', "sans-serif"],
        // Inside the drawn phones, the app's own faces: Fraunces and IBM Plex Sans.
        serif: ['"Fraunces Variable"', "Georgia", "serif"],
        app: ['"IBM Plex Sans"', "system-ui", "sans-serif"],
        // Was Kalam, for notes in the margin (the notebook look, 30 Oct-1 Nov
        // 2026); a note is now plain small type.
        hand: ['"Geist Variable"', "system-ui", "sans-serif"],
      },
      borderRadius: { lg: "0.875rem", xl: "var(--radius)", "2xl": "1.5rem", "3xl": "2rem", "4xl": "2.5rem" },
      boxShadow: {
        // The film's glow round a lit gold dot or line.
        glow: "var(--glow)",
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
