import { LazyMotion } from "framer-motion";
import { Page, Prose } from "@/components/site/Page";
import { Everything } from "@/components/home/Everything";
import { Rhythm } from "@/components/home/Rhythm";
import { HomeScreen } from "@/components/home/HomeScreen";
import { BackOnTrack } from "@/components/home/BackOnTrack";
import { Faq } from "@/components/home/Faq";
import { GUIDE_HTML, GUIDE_TOC } from "@/content/pages";
import { SOURCES } from "@/content/home";
import { BooksDrawing } from "@/components/site/Drawings";

const loadMotion = () => import("@/lib/motion-features").then((r) => r.default);

/**
 * The guide: everything Saekhi does, for whoever wants the whole of it. Since
 * the notebook rebuild (30 Oct 2026) the home page tells one short story, and
 * the rest lives here - the full list, the evening that plans around how you
 * are, the home-screen widgets, getting back on track, every question, then
 * how to use each part. Since 4 Dec 2026 it opens on its still from the film
 * and reads as the home page's after-film sections do: each section under a
 * hairline, Newsreader headlines, no boxes.
 */
export default function Guide() {
  return (
    <LazyMotion features={loadMotion} strict>
      <Page
        art={<BooksDrawing />}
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
    </LazyMotion>
  );
}
