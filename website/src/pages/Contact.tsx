import { Page } from "@/components/site/Page";
import { Button } from "@/components/ui/button";
import { BETA_MAIL } from "@/lib/utils";

// The contact page, in Plates (dec-site-plates, 10 Dec 2026): the address in
// display type under the head, its underline a soft ink line that turns full
// ink on hover, the one thing to do here. Then, under a hairline (.after),
// the two ways in side by side on the page's own paper - a plain label, the
// headline and the words - with a hairline between them on a phone. No
// boxes, no icons, and nothing waits for a script to be seen.
export default function Contact() {
  return (
    <Page
      current="/contact"
      eyebrow="Contact"
      title="Say hello."
      lede={
        <>
          <p>One address for everything. A person reads it.</p>
          <a
            href="mailto:hello@saekhi.com"
            className="mt-4 inline-block font-display text-3xl text-foreground underline decoration-foreground/35 decoration-1 underline-offset-[10px] hover:decoration-foreground md:text-[2.6rem]"
          >
            hello@saekhi.com
          </a>
        </>
      }
    >
      <section className="after">
        <div className="container grid gap-x-[clamp(28px,4vw,64px)] md:grid-cols-2">
          <div id="beta">
            <p className="kick">Students</p>
            <h2 className="mt-[18px] text-[clamp(30px,3.4vw,46px)] leading-[1.05]">Join the waitlist, or the beta</h2>
            <p className="mt-3 max-w-[34rem] text-muted-foreground">
              Join the waitlist with your email, and we write once when Saekhi is in the stores. For the Android beta now (Android 13 or
              newer, on a <span className="whitespace-nowrap">64-bit</span> phone), write and tell us what you are studying.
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
          <div
            id="feedback"
            className="max-md:mt-[clamp(22px,3vw,34px)] max-md:border-t max-md:border-border max-md:pt-[clamp(22px,3vw,34px)]"
          >
            <p className="kick">Everyone else</p>
            <h2 className="mt-[18px] text-[clamp(30px,3.4vw,46px)] leading-[1.05]">Ideas, bugs, partnerships</h2>
            <p className="mt-3 max-w-[34rem] text-muted-foreground">
              Colleges, coaching institutes, writers and anyone with a better idea: we would like to hear it.
            </p>
            <Button href="mailto:hello@saekhi.com?subject=Hello%20Saekhi" variant="ghost" className="mt-[26px]">
              Write to us
            </Button>
          </div>
        </div>
      </section>
    </Page>
  );
}
