import { Page, Prose } from "@/components/site/Page";
import { GUIDE_HTML, GUIDE_TOC } from "@/content/pages";

export default function Guide() {
  return (
    <Page
      eyebrow="Guide"
      title="Getting started with Saekhi."
      lede="Everything the beta does today, and where to find it. Each section is a minute's read."
    >
      <Prose toc={GUIDE_TOC} html={GUIDE_HTML} />
    </Page>
  );
}
