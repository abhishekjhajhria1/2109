import { lazy, Suspense } from "react";
import { LazyMotion } from "framer-motion";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { Hero, WaysIn } from "@/components/site/Hero";
import { SOURCES } from "@/content/home";

// Everything below the first screen arrives as its own small file and is
// brought to life after the hero, so the first screen answers a tap sooner.
// The prerendered HTML already holds all of it.
const Problem = lazy(() => import("@/components/home/Problem").then((m) => ({ default: m.Problem })));
const Need = lazy(() => import("@/components/home/Need").then((m) => ({ default: m.Need })));
const HowItWorks = lazy(() => import("@/components/home/HowItWorks").then((m) => ({ default: m.HowItWorks })));
const Best = lazy(() => import("@/components/home/Best").then((m) => ({ default: m.Best })));
const Day = lazy(() => import("@/components/home/Day").then((m) => ({ default: m.Day })));
const Promises = lazy(() => import("@/components/home/Promises").then((m) => ({ default: m.Promises })));
const Founder = lazy(() => import("@/components/home/Founder").then((m) => ({ default: m.Founder })));
const SpeaksUp = lazy(() => import("@/components/home/SpeaksUp").then((m) => ({ default: m.SpeaksUp })));
const Everything = lazy(() => import("@/components/home/Everything").then((m) => ({ default: m.Everything })));
const Faq = lazy(() => import("@/components/home/Faq").then((m) => ({ default: m.Faq })));
const Join = lazy(() => import("@/components/home/Join").then((m) => ({ default: m.Join })));

export const HOME_LINKS = [
  { href: "#how", label: "How it works" },
  { href: "#best", label: "Do your best" },
  { href: "#everything", label: "What it does" },
  { href: "#day", label: "A day" },
  { href: "#faq", label: "Questions" },
];

const loadMotion = () => import("@/lib/motion-features").then((r) => r.default);

export default function Home() {
  return (
    <LazyMotion features={loadMotion} strict>
      <Nav links={HOME_LINKS} cta={{ href: "#join", label: "Join the beta" }} />
      <main id="main">
        <Hero />
        <WaysIn />
        <Suspense>
          <Problem />
        </Suspense>
        <Suspense>
          <Need />
        </Suspense>
        <Suspense>
          <HowItWorks />
        </Suspense>
        <Suspense>
          <Best />
        </Suspense>
        <Suspense>
          <SpeaksUp />
        </Suspense>
        <Suspense>
          <Day />
        </Suspense>
        <Suspense>
          <Everything />
        </Suspense>
        <Suspense>
          <Promises />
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
    </LazyMotion>
  );
}
