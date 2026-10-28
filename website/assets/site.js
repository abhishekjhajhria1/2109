// Saekhi - the little the website does with script. Everything here is an
// enhancement: without it every page reads top to bottom and every screen in
// the steps is shown beside its words (the `.no-js` rules in style.css).

(() => {
  const root = document.documentElement;
  root.classList.remove("no-js");
  root.classList.add("js");

  // The bar gains a hairline once the page has moved under it.
  const bar = document.querySelector(".bar");
  const onScroll = () => bar && bar.classList.toggle("scrolled", window.scrollY > 8);
  onScroll();
  window.addEventListener("scroll", onScroll, { passive: true });

  // The year in the foot.
  for (const el of document.querySelectorAll("[data-year]")) {
    el.textContent = String(new Date().getFullYear());
  }

  if (!("IntersectionObserver" in window)) {
    for (const el of document.querySelectorAll(".rise")) el.classList.add("in");
    for (const el of document.querySelectorAll(".step")) el.classList.add("on");
    return;
  }

  // Things rise once, as they arrive.
  const arrive = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add("in");
          arrive.unobserve(entry.target);
        }
      }
    },
    { rootMargin: "0px 0px -8% 0px" }
  );
  for (const el of document.querySelectorAll(".rise")) arrive.observe(el);

  // The steps: the phone beside them shows the screen of whichever step is in
  // the middle of the window.
  const steps = [...document.querySelectorAll(".step[data-screen]")];
  const screens = new Map(
    [...document.querySelectorAll(".sticky picture[data-screen]")].map((p) => [p.dataset.screen, p])
  );
  if (steps.length) {
    const show = (step) => {
      for (const s of steps) s.classList.toggle("on", s === step);
      for (const [name, pic] of screens) pic.classList.toggle("on", name === step.dataset.screen);
    };
    show(steps[0]);
    const middle = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) if (entry.isIntersecting) show(entry.target);
      },
      { rootMargin: "-45% 0px -45% 0px" }
    );
    for (const s of steps) middle.observe(s);
  }
})();
