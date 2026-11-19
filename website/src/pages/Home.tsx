import { lazy, Suspense, useEffect, useState, type ComponentType } from "react";
import { LazyMotion } from "framer-motion";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { Hero } from "@/components/site/Hero";
import { SOURCES } from "@/content/home";

// The home page in sarvam.ai's rhythm (the owner, 1 Nov 2026: "Make the
// website looks like sarvam ai website please redo everything"): the promise
// over a cool first light; the app to try, and the ways in under it; the
// product in one framed panel of tabs; the gap nothing else fills; how it
// works in three numbered panels; inside the AI, on a night-blue panel; the
// door for engineers and managers to /work (19 Nov 2026); the founder's note; questions; and the waitlist. Everything else Saekhi does is
// on the guide. Below the first screen each section arrives as its own small
// file; the prerendered HTML already holds all of it.
const loadMotion = () => import("@/lib/motion-features").then((r) => r.default);

/**
 * Each lazy section brings its own LazyMotion, inside its own Suspense
 * boundary. With one LazyMotion around the whole page, its features arriving
 * after load were a context update that reached sections still waiting for
 * their file; React cannot update what it has not hydrated, so it threw #421
 * and dropped their prerendered HTML until the file came (seen 1 Nov 2026 on
 * a cold load; on a slow phone network, sections would blink out).
 */
function section(load: () => Promise<{ default: ComponentType }>) {
  return lazy(() =>
    load().then(({ default: C }) => ({
      default: () => (
        <LazyMotion features={loadMotion} strict>
          <C />
        </LazyMotion>
      ),
    })),
  );
}

const Try = section(() => import("@/components/home/Try").then((m) => ({ default: m.Try })));
const Showcase = section(() => import("@/components/home/Showcase").then((m) => ({ default: m.Showcase })));
const Gap = section(() => import("@/components/home/Gap").then((m) => ({ default: m.Gap })));
const HowSteps = section(() => import("@/components/home/HowSteps").then((m) => ({ default: m.HowSteps })));
const Engine = section(() => import("@/components/home/Engine").then((m) => ({ default: m.Engine })));
const AtWork = section(() => import("@/components/home/AtWork").then((m) => ({ default: m.AtWork })));
const Founder = section(() => import("@/components/home/Founder").then((m) => ({ default: m.Founder })));
const Faq = section(() => import("@/components/home/Faq").then((m) => ({ default: m.Faq })));
const Join = section(() => import("@/components/home/Join").then((m) => ({ default: m.Join })));

// The student who lives on the page (Student.tsx). It is not in the
// prerendered HTML and is not fetched until the page has loaded and the
// browser is idle, so it costs nothing on the way to the first screen.
const Student = lazy(() => import("@/components/site/Student"));
function StudentLater() {
  const [go, setGo] = useState(false);
  useEffect(() => {
    let idle = 0;
    // Idle, and not in the middle of a scroll: it arrives when the page is still.
    let still = 0;
    const arrive = () => {
      window.clearTimeout(still);
      if (performance.now() - lastScroll < 300) still = window.setTimeout(arrive, 300);
      else setGo(true);
    };
    let lastScroll = 0;
    const scrolled = () => (lastScroll = performance.now());
    window.addEventListener("scroll", scrolled, { passive: true });
    const start = () => {
      const w = window as Window & { requestIdleCallback?: (f: () => void, o?: { timeout: number }) => number };
      idle = w.requestIdleCallback ? w.requestIdleCallback(arrive, { timeout: 2500 }) : window.setTimeout(arrive, 1200);
    };
    if (document.readyState === "complete") start();
    else window.addEventListener("load", start, { once: true });
    return () => {
      window.removeEventListener("load", start);
      window.removeEventListener("scroll", scrolled);
      window.clearTimeout(still);
      const w = window as Window & { cancelIdleCallback?: (n: number) => void };
      if (w.cancelIdleCallback) w.cancelIdleCallback(idle);
      else window.clearTimeout(idle);
    };
  }, []);
  return go ? (
    <Suspense>
      <Student />
    </Suspense>
  ) : null;
}

export const HOME_LINKS = [
  { href: "#try", label: "Try it" },
  { href: "#see", label: "See it work" },
  { href: "#how", label: "How it works" },
  { href: "#ai", label: "Inside the AI" },
  { href: "/work", label: "For work" },
  { href: "#faq", label: "Questions" },
];

export default function Home() {
  return (
    <>
      <Nav links={HOME_LINKS} cta={{ href: "#join", label: "Join the waitlist" }} />
      <main id="main">
        <LazyMotion features={loadMotion} strict>
          <Hero />
        </LazyMotion>
        <Suspense>
          <Try />
        </Suspense>
        <Suspense>
          <Showcase />
        </Suspense>
        <Suspense>
          <Gap />
        </Suspense>
        <Suspense>
          <HowSteps />
        </Suspense>
        <Suspense>
          <Engine />
        </Suspense>
        <Suspense>
          <AtWork />
        </Suspense>
        <Suspense>
          <Founder />
        </Suspense>
        <Suspense>
          <Faq />
        </Suspense>
        <Suspense>
          <Join />
        </Suspense>
      </main>
      <Footer sources={SOURCES} />
      <StudentLater />
    </>
  );
}
