import { Page, Prose } from "@/components/site/Page";
import { PRIVACY_HTML, PRIVACY_TOC } from "@/content/pages";
import { LockDrawing } from "@/components/site/Drawings";

/**
 * The privacy policy. Since 4 Dec 2026 it opens on its still from the film,
 * as every page does, and the policy reads as the home page's after-film
 * words do: ivory on black, Newsreader headlines, no boxes. The beta's note
 * is a not-yet, so it wears the film's mark for one - a hollow ivory ring -
 * rather than a frame.
 */
export default function Privacy() {
  return (
    <Page
      art={<LockDrawing />}
      current="/privacy"
      eyebrow="Privacy"
      title="Your second brain stays on your phone."
      lede={
        <>
          <p>Written from the app's own code. Plain words, no legalese.</p>
          <p className="mt-5 flex items-start gap-3 text-[15px] leading-[1.55] text-foreground">
            <span
              aria-hidden="true"
              className="mt-[0.5em] h-2 w-2 shrink-0 rounded-full shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.8)]"
            />
            <span>
              This is the beta's privacy policy, drafted from the code. Items in brackets are still to be filled in before the
              public release.
            </span>
          </p>
        </>
      }
    >
      <Prose toc={PRIVACY_TOC} html={PRIVACY_HTML} />
    </Page>
  );
}
