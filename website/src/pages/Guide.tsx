import { Page, Prose } from "@/components/site/Page";
import { Everything } from "@/components/home/Everything";
import { GUIDE_HTML, GUIDE_TOC } from "@/content/pages";

export default function Guide() {
  return (
    <Page
      eyebrow="Guide"
      title="Getting started with Saekhi."
      lede="Everything the beta does today, and where to find it. Each section is a minute's read."
    >
      <Everything />
      <Prose toc={GUIDE_TOC} html={GUIDE_HTML} />
    </Page>
  );
}
