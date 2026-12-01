import { resolve } from "node:path";
import { defineConfig } from "vite";

// The two looks the owner asked to compare (1 Dec 2026): a floating island and
// a desk, each built for real so it can be scrolled. A separate build, so the
// live site is untouched; relative paths, so the output runs from any folder.
const p = (f: string) => resolve(import.meta.dirname, "proto", f);

export default defineConfig({
  root: p(""),
  base: "./",
  build: {
    outDir: resolve(import.meta.dirname, "dist-proto"),
    emptyOutDir: true,
    rollupOptions: { input: { index: p("index.html"), island: p("island.html"), desk: p("desk.html") } },
  },
});
