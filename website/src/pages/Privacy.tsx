import { Page, Prose } from "@/components/site/Page";
import { Plate } from "@/components/site/Plate";
import { Status } from "@/components/ui/badge";
import { PRIVACY_PLATE } from "@/content/home";
import { PRIVACY_HTML, PRIVACY_TOC } from "@/content/pages";

/**
 * The privacy policy, in Plates (dec-site-plates, 10 Dec 2026): the head in
 * type over the day's band, with the app's own Settings, Privacy screen hung
 * beside it on peach - the same plate, alt text and wall label the home
 * page's On your phone section uses (PRIVACY_PLATE) - then the policy as a long
 * page with its contents beside it. The beta's note is fine print under the
 * line. What is not in the beta yet carries a Building now mark inside the
 * policy itself (src/content/pages.ts), so the page claims no more than the
 * app does.
 */
export default function Privacy() {
  return (
    <Page
      current="/privacy"
      eyebrow="Privacy"
      title="Your second brain stays on your phone."
      lede={
        <>
          <p>Written from the app's own code. Plain words, no legalese.</p>
          <p className="fine !mt-4">
            This is the beta's privacy policy, drafted from the code. Items in brackets are still to be filled in before the public
            release.
          </p>
        </>
      }
      plate={
        <Plate name="privacy" alt={PRIVACY_PLATE.alt} on="peach" eager>
          {PRIVACY_PLATE.label} <Status end />
        </Plate>
      }
    >
      <Prose toc={PRIVACY_TOC} html={PRIVACY_HTML} />
    </Page>
  );
}
