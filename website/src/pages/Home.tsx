import { lazy, Suspense, type ComponentType } from "react";
import { LazyMotion } from "framer-motion";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { Hero } from "@/components/site/Hero";
import { HowSteps } from "@/components/home/HowSteps";
import { Gap } from "@/components/home/Gap";
import { SOURCES } from "@/content/home";

// One story in a few sections (the owner chose "About 6 sections" after
// "website have too much content", then asked for "a new product that
// resolves problem that people don't have solution to" with "more in depth
// application or use of ai"): the problem and the promise, the gap nothing
// else fills, how it works, inside the AI, your day, your road, and the last
// page. Everything else Saekhi does is on the guide. Below the first screen
// each section arrives as its own small file; the prerendered HTML already
// holds all of it.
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

const Engine = section(() => import("@/components/home/Engine").then((m) => ({ default: m.Engine })));
const Day = section(() => import("@/components/home/Day").then((m) => ({ default: m.Day })));
const Road = section(() => import("@/components/home/Road").then((m) => ({ default: m.Road })));
const Founder = section(() => import("@/components/home/Founder").then((m) => ({ default: m.Founder })));
const Faq = section(() => import("@/components/home/Faq").then((m) => ({ default: m.Faq })));
const Join = section(() => import("@/components/home/Join").then((m) => ({ default: m.Join })));

export const HOME_LINKS = [
  { href: "#how", label: "How it works" },
  { href: "#ai", label: "Inside the AI" },
  { href: "#day", label: "Your day" },
  { href: "#road", label: "Your road" },
  { href: "#faq", label: "Questions" },
];

export default function Home() {
  return (
    <>
      <Nav links={HOME_LINKS} cta={{ href: "#join", label: "Join the beta" }} />
      <main id="main">
        <LazyMotion features={loadMotion} strict>
          <Hero />
          <Gap />
          <HowSteps />
        </LazyMotion>
        <Suspense>
          <Engine />
        </Suspense>
        <Suspense>
          <Day />
        </Suspense>
        <Suspense>
          <Road />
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
    </>
  );
}
