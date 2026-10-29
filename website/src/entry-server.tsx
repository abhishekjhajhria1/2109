import { createElement, type ComponentType } from "react";
import { renderToString } from "react-dom/server";
import Home from "@/pages/Home";
import Investors from "@/pages/Investors";
import Guide from "@/pages/Guide";
import Privacy from "@/pages/Privacy";
import Contact from "@/pages/Contact";
import NotFound from "@/pages/NotFound";

/** Each built HTML file, and the page that fills it. */
export const PAGES: Record<string, ComponentType> = {
  "index.html": Home,
  "investors/index.html": Investors,
  "guide.html": Guide,
  "privacy.html": Privacy,
  "contact.html": Contact,
  "404.html": NotFound,
};

export function render(file: string): string {
  return renderToString(createElement(PAGES[file]));
}
