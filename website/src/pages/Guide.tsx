import { SkyShell, PageHead, NextChapter, Everything, Questions, Prose, JoinLine } from "@/components/sky/Sky";
import { EVERYTHING, EVERYTHING_COUNT } from "@/content/home";
import { GUIDE_HTML, GUIDE_TOC } from "@/content/pages";

/**
 * The guide: everything Saekhi does, for whoever wants the whole of it - every
 * group and every line, every fair question, then how to use each part. In the
 * home page's world since 1 Dec 2026.
 */
export default function Guide() {
  return (
    <SkyShell current="/guide" page="guide">
      <PageHead kicker="The guide" title="Everything Saekhi does." chapter={1}>
        <p>The whole of it, and where to find each part. The home page is the short version.</p>
        <p className="count">{EVERYTHING_COUNT} things in {EVERYTHING.length} groups, every one in the beta today.</p>
      </PageHead>
      <Everything />
      <Questions chapter={11} />
      <PageHead title="How to use it." />
      <Prose toc={GUIDE_TOC} html={GUIDE_HTML} />
      <NextChapter href="/work" title="For engineers and managers" line="Your work keeps growing while the pings are caught and sorted into the week." />
      <JoinLine line={<>Less on your mind.<br />More in it.</>} />
    </SkyShell>
  );
}
