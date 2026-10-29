import { createElement, type ComponentType } from "react";
import { createRoot, hydrateRoot } from "react-dom/client";
import "../index.css";

/** Mount a page: take over the prerendered HTML, or draw it in development. */
export function boot(Page: ComponentType) {
  const root = document.getElementById("root")!;
  if (root.firstElementChild) hydrateRoot(root, createElement(Page));
  else createRoot(root).render(createElement(Page));
  reveal();
}

/** Anything marked data-reveal rises in once, the first time it is seen. */
function reveal() {
  const io = new IntersectionObserver(
    (entries) => {
      for (const e of entries) {
        if (!e.isIntersecting) continue;
        e.target.classList.add("in");
        io.unobserve(e.target);
      }
    },
    { rootMargin: "0px 0px -8% 0px", threshold: 0.12 },
  );
  const watch = () => document.querySelectorAll("[data-reveal]:not(.in)").forEach((el) => io.observe(el));
  requestAnimationFrame(watch);
}
