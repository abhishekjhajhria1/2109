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
const DayStory = lazy(() => import("@/components/home/DayStory").then((m) => ({ default: m.DayStory })));
const Rhythm = lazy(() => import("@/components/home/Rhythm").then((m) => ({ default: m.Rhythm })));
const BackOnTrack = lazy(() => import("@/components/home/BackOnTrack").then((m) => ({ default: m.BackOnTrack })));
const HomeScreen = lazy(() => import("@/components/home/HomeScreen").then((m) => ({ default: m.HomeScreen })));
const Best = lazy(() => import("@/components/home/Best").then((m) => ({ default: m.Best })));
const Promises = lazy(() => import("@/components/home/Promises").then((m) => ({ default: m.Promises })));
const Founder = lazy(() => import("@/components/home/Founder").then((m) => ({ default: m.Founder })));
const Faq = lazy(() => import("@/components/home/Faq").then((m) => ({ default: m.Faq })));
const Join = lazy(() => import("@/components/home/Join").then((m) => ({ default: m.Join })));

export const HOME_LINKS = [
  { href: "#day", label: "A day" },
  { href: "#rhythm", label: "Your life" },
  { href: "#best", label: "Your goals" },
  { href: "#widgets", label: "Widgets" },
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
          <DayStory />
        </Suspense>
        <Suspense>
          <Rhythm />
        </Suspense>
        <Suspense>
          <Best />
        </Suspense>
        <Suspense>
          <BackOnTrack />
        </Suspense>
        <Suspense>
          <HomeScreen />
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
