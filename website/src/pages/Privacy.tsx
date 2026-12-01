import { Page, Prose } from "@/components/site/Page";
import { PRIVACY_HTML, PRIVACY_TOC } from "@/content/pages";

export default function Privacy() {
  return (
    <Page
      eyebrow="Privacy"
      title="Your second brain stays on your phone."
      lede={
        <>
          <p>Written from the app's own code. Plain words, no legalese.</p>
          <p className="mt-4 rounded-xl border border-dashed border-coming/40 px-4 py-3 text-base text-coming">
            This is the beta's privacy policy, drafted from the code. Items in brackets are still to be filled in before the
            public release.
          </p>
        </>
      }
    >
      <Prose toc={PRIVACY_TOC} html={PRIVACY_HTML} />
    </Page>
  );
}
