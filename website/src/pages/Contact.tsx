import { SkyShell, PageHead, PageScene, NextChapter, Px } from "@/components/sky/Sky";
import { BETA_MAIL } from "@/lib/utils";

/** One address for everything, and the two reasons people write. */
export default function Contact() {
  return (
    <SkyShell current="/contact">
      <PageHead kicker="Contact" title="Say hello.">
        <p>One address for everything. A person reads it.</p>
        <a className="mail" href="mailto:hello@saekhi.com">hello@saekhi.com</a>
      </PageHead>
      <PageScene name="contact" label="Saekhi's eaglet carries a letter to the mailbox, and a heart comes back" />
      <section className="duo2">
        <div className="w two">
          <article className="cube note" id="beta">
            <Px name="phone" />
            <p className="who">Students</p>
            <h2>Join the waitlist, or the beta</h2>
            <p>Join the waitlist, and tick the box for the Android beta if you want it now: Android 13 or newer, on a 64-bit phone. Or write and tell us what you are studying.</p>
            <div className="acts"><a className="btn dark" href="/#join">Join the waitlist</a><a className="link ink" href={BETA_MAIL}>Ask by email</a></div>
          </article>
          <article className="cube note" id="feedback">
            <Px name="idea" />
            <p className="who">Everyone else</p>
            <h2>Ideas, bugs, partnerships</h2>
            <p>Colleges, coaching institutes, writers and anyone with a better idea: we would like to hear it.</p>
            <div className="acts"><a className="link ink" href="mailto:hello@saekhi.com?subject=Hello%20Saekhi">Write to us</a></div>
          </article>
        </div>
      </section>
      <NextChapter href="/" title="Back to the start" line="Where the cloud carries your day." />
    </SkyShell>
  );
}
