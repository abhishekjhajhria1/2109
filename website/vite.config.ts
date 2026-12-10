import { resolve } from "node:path";
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

// One HTML entry per page, so every URL the old site had keeps working and
// every page carries its own title and share preview. `scripts/prerender.mjs`
// fills each page's #root with HTML after the build.
const page = (file: string) => resolve(import.meta.dirname, file);

export default defineConfig({
  plugins: [react()],
  resolve: { alias: { "@": resolve(import.meta.dirname, "src") } },
  build: {
    rollupOptions: {
      input: {
        home: page("index.html"),
        // The scroll film, on hold at /film (dec-site-film-on-hold, 10 Dec 2026).
        film: page("film.html"),
        investors: page("investors/index.html"),
        guide: page("guide.html"),
        work: page("work.html"),
        privacy: page("privacy.html"),
        contact: page("contact.html"),
        notFound: page("404.html"),
      },
    },
  },
});
