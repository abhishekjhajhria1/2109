import type { Config } from "tailwindcss";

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
      },
      fontWeight: { bold: "600", extrabold: "700" },
      fontFamily: {
        // The one sentence a section: Bricolage Grotesque at the app's own
        // setting (app/lib/design/paper/type.dart), cut to that instance.
        display: ['"Bricolage Display"', '"Arial Narrow"', "system-ui", "sans-serif"],
        // Every other word, on the page and in the app: IBM Plex Sans.
        sans: ['"IBM Plex Sans"', "system-ui", "-apple-system", '"Segoe UI"', "sans-serif"],
      },
      borderRadius: { lg: "0.75rem", xl: "1rem", "2xl": "1.5rem", "3xl": "2rem", "4xl": "2.5rem" },
      // Depth comes from paper, not shadows: the one "shadow" is a screen's
      // keyline.
      boxShadow: {
        phone: "var(--shadow-phone)",
      },
    },
  },
  plugins: [],
} satisfies Config;
