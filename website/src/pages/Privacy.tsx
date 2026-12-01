import { SkyShell, PageHead, PageScene, NextChapter, Prose } from "@/components/sky/Sky";
import { PRIVACY_HTML, PRIVACY_TOC } from "@/content/pages";

/** The privacy policy the Play listing points at, word for word from src/content/pages.ts. */
export default function Privacy() {
  return (
    <SkyShell current="/privacy">
      <PageHead kicker="Privacy" title="Your second brain stays on your phone.">
        <p>Written from the app's own code. Plain words, no legalese.</p>
        <p className="draft">This is the beta's privacy policy, drafted from the code. Items in brackets are still to be filled in before the public release.</p>
      </PageHead>
      <PageScene name="privacy" label="What you keep goes into your phone and stays there, with Saekhi's eaglet on guard; something leaves for a friend only when the switch is turned on" />
      <Prose toc={PRIVACY_TOC} html={PRIVACY_HTML} />
      <NextChapter href="/contact" name="contact" title="Say hello" line="Write to us; a person reads it, and something comes back." />
    </SkyShell>
  );
}
