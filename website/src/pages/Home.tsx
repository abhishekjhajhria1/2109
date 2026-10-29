import { LazyMotion } from "framer-motion";
import { Nav } from "@/components/site/Nav";
import { Footer } from "@/components/site/Footer";
import { Hero, WaysIn } from "@/components/site/Hero";
import { Problem } from "@/components/home/Problem";
import { HowItWorks } from "@/components/home/HowItWorks";
import { Day } from "@/components/home/Day";
import { Promises } from "@/components/home/Promises";
import { Founder } from "@/components/home/Founder";
import { Ledger } from "@/components/home/Ledger";
import { Faq } from "@/components/home/Faq";
import { Join } from "@/components/home/Join";
import { SOURCES } from "@/content/home";

export const HOME_LINKS = [
  { href: "#how", label: "How it works" },
  { href: "#day", label: "A day" },
  { href: "#why", label: "Why I built it" },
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
        <Problem />
        <HowItWorks />
        <Day />
        <Promises />
        <Founder />
        <Ledger />
        <Faq />
        <Join />
      </main>
      <Footer sources={SOURCES} />
    </LazyMotion>
  );
}
