import { LazyMotion, MotionConfig } from "framer-motion";
import { Page, Prose } from "@/components/site/Page";
import { Everything } from "@/components/home/Everything";
import { Rhythm } from "@/components/home/Rhythm";
import { HomeScreen } from "@/components/home/HomeScreen";
import { BackOnTrack } from "@/components/home/BackOnTrack";
import { Faq } from "@/components/home/Faq";
import { GUIDE_HTML, GUIDE_TOC } from "@/content/pages";
import { SOURCES } from "@/content/home";
import "./guide.css";

const loadMotion = () => import("@/lib/motion-features").then((r) => r.default);

/**
 * The guide: everything Saekhi does, for whoever wants the whole of it. The
 * home page tells one short story; the rest lives here - the full list, the
 * evening that plans around how you are, the home-screen widgets, getting
 * back on track, every question, then how to use each part.
 *
 * Since 10 Dec 2026 in Plates (dec-site-plates), as the home page is: each
 * section under a hairline, its one sentence in Bricolage, the rest in Plex;
 * lists as rows between hairlines in two columns; the drawn screens (tonight's
 * plan, the home screen, the routine's record) hung on the mat of the fill
 * their verb wears on the home page - sky plans, rose catches, butter keeps
 * up. Everything is in the prerendered page; framer-motion only moves rows
 * that re-plan and the voices, and stands still for a reader who asked for
 * less motion (MotionConfig reducedMotion="user").
 */
export default function Guide() {
  return (
    <LazyMotion features={loadMotion} strict>
      <MotionConfig reducedMotion="user">
        <Page
          current="/guide"
          eyebrow="the guide"
          title="Everything Saekhi does."
          lede="The whole of it, and where to find each part. The home page is the short version."
          // BackOnTrack cites Source 8 (Gollwitzer & Sheeran); the foot lists it so its #s8 link lands.
          sources={SOURCES.filter((s) => s.id === "s8")}
        >
          <Everything />
          <Rhythm />
          <HomeScreen />
          <BackOnTrack />
          <Faq all />
          {/* The how-to sits under a hairline, as every section above it does (Prose is a .after). */}
          <Prose toc={GUIDE_TOC} html={GUIDE_HTML} />
        </Page>
      </MotionConfig>
    </LazyMotion>
  );
}
