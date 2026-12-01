import { SkyShell, PageHead, Everything, Questions, Prose, JoinLine } from "@/components/sky/Sky";
import { EVERYTHING, EVERYTHING_COUNT } from "@/content/home";
import { GUIDE_HTML, GUIDE_TOC } from "@/content/pages";

/**
 * The guide: everything Saekhi does, for whoever wants the whole of it - every
 * group and every line, every fair question, then how to use each part. In the
 * home page's world since 1 Dec 2026.
 */
export default function Guide() {
  return (
    <SkyShell current="/guide">
      <PageHead kicker="The guide" title="Everything Saekhi does.">
        <p>The whole of it, and where to find each part. The home page is the short version.</p>
        <p className="count">{EVERYTHING_COUNT} things in {EVERYTHING.length} groups, every one in the beta today.</p>
      </PageHead>
      <Everything />
      <Questions />
      <PageHead title="How to use it." />
      <Prose toc={GUIDE_TOC} html={GUIDE_HTML} />
      <JoinLine line={<>Less on your mind.<br />More in it.</>} />
    </SkyShell>
  );
}
