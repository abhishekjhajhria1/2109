import { Page } from "@/components/site/Page";
import { Reveal } from "@/components/site/Reveal";
import { Button } from "@/components/ui/button";
import { BETA_MAIL } from "@/lib/utils";
import { EnvelopeDrawing } from "@/components/site/Drawings";

// The contact page in the home page's look (src/film/film.css): the film's
// still under the address, then a hairline where the still ends (as each
// section.after begins) and the two ways in side by side - small capitals, a
// Newsreader headline and the words in ivory at .7, as the home page's .verbs
// are set; on a phone a hairline between them. No boxes and no icons. The gold
// is the small capitals and the address's underline, the one thing to do here.
export default function Contact() {
  return (
    <Page
      art={<EnvelopeDrawing />}
      current="/contact"
      eyebrow="Contact"
      title="Say hello."
      lede={
        <>
          <p>One address for everything. A person reads it.</p>
          <a
            href="mailto:hello@saekhi.com"
            className="mt-4 inline-block font-display text-3xl text-foreground underline decoration-gold/50 decoration-1 underline-offset-[10px] transition-colors hover:decoration-gold md:text-[2.6rem]"
          >
            hello@saekhi.com
          </a>
        </>
      }
    >
      <section className="after">
        <div className="container grid gap-x-[clamp(28px,4vw,64px)] md:grid-cols-2">
          <Reveal>
            <div id="beta">
              <p className="kick">Students</p>
              <h2 className="mt-[18px] text-[clamp(30px,3.4vw,46px)] leading-[1.05]">Join the waitlist, or the beta</h2>
              <p className="mt-3 max-w-[34rem] text-muted-foreground">
                Join the waitlist with your email, and we write once when Saekhi is in the stores. For the Android beta now
                (Android 13 or newer, on a <span className="whitespace-nowrap">64-bit</span> phone), write and tell us what you are studying.
              </p>
              <div className="mt-[26px] flex flex-wrap gap-2.5">
                <Button href="/#join" arrow>
                  Join the waitlist
                </Button>
                <Button href={BETA_MAIL} variant="ghost">
                  Ask by email
                </Button>
              </div>
            </div>
          </Reveal>
          <Reveal delay={80} className="max-md:mt-[clamp(22px,3vw,34px)] max-md:border-t max-md:border-border max-md:pt-[clamp(22px,3vw,34px)]">
            <div id="feedback">
              <p className="kick">Everyone else</p>
              <h2 className="mt-[18px] text-[clamp(30px,3.4vw,46px)] leading-[1.05]">Ideas, bugs, partnerships</h2>
              <p className="mt-3 max-w-[34rem] text-muted-foreground">
                Colleges, coaching institutes, writers and anyone with a better idea: we would like to hear it.
              </p>
              <Button href="mailto:hello@saekhi.com?subject=Hello%20Saekhi" variant="ghost" className="mt-[26px]">
                Write to us
              </Button>
            </div>
          </Reveal>
        </div>
      </section>
    </Page>
  );
}
