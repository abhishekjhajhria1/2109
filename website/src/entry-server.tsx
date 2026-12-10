import { createElement, type ComponentType } from "react";
import { renderToPipeableStream } from "react-dom/server";
import { Writable } from "node:stream";
import Home from "@/pages/Home";
import Investors from "@/pages/Investors";
import Guide from "@/pages/Guide";
import Work from "@/pages/Work";
import Privacy from "@/pages/Privacy";
import Contact from "@/pages/Contact";
import NotFound from "@/pages/NotFound";

/** Each built HTML file, and the page that fills it. */
export const PAGES: Record<string, ComponentType> = {
  "index.html": Home,
  "investors/index.html": Investors,
  "guide.html": Guide,
  "work.html": Work,
  "privacy.html": Privacy,
  "contact.html": Contact,
  "404.html": NotFound,
};

/**
 * The whole page as HTML, waiting for every lazily loaded section, so the
 * prerendered file is complete; the browser then hydrates it a section at a
 * time (React's selective hydration) instead of in one long task.
 */
export function render(file: string): Promise<string> {
  return new Promise((resolve, reject) => {
    let html = "";
    const sink = new Writable({
      write(chunk, _enc, done) {
        html += chunk.toString();
        done();
      },
      final(done) {
        resolve(html);
        done();
      },
    });
    const stream = renderToPipeableStream(createElement(PAGES[file]), {
      onAllReady: () => stream.pipe(sink),
      onShellError: reject,
      onError: reject,
    });
  });
}
