import { Lightbulb, Smartphone } from "lucide-react";
import { Page } from "@/components/site/Page";
import { Reveal } from "@/components/site/Reveal";
import { Button } from "@/components/ui/button";
import { BETA_MAIL } from "@/lib/utils";

export default function Contact() {
  return (
    <Page
      eyebrow="Contact"
      title="Say hello."
      lede={
        <>
          <p>One address for everything. A person reads it.</p>
          <a href="mailto:hello@saekhi.com" className="mt-4 inline-block font-display text-3xl text-indigo underline decoration-1 underline-offset-[10px] md:text-[2.6rem]">
            hello@saekhi.com
          </a>
        </>
      }
    >
      <section className="pb-24">
        <div className="container grid max-w-5xl gap-4 md:grid-cols-2">
          <Reveal className="card p-7 md:p-9">
            <span id="beta" className="grid h-11 w-11 place-items-center rounded-full bg-primary/10 text-primary">
              <Smartphone className="h-5 w-5" aria-hidden="true" />
            </span>
            <p className="eyebrow mt-6">Students</p>
            <h2 className="mt-3 text-3xl">Join the waitlist, or the beta</h2>
            <p className="mt-3 leading-relaxed text-muted-foreground">
              Join the waitlist with your email, and we write once when Saekhi is in the stores. For the Android beta now
              (Android 13 or newer, on a 64-bit phone), write and tell us what you are studying.
            </p>
            <div className="mt-7 flex flex-wrap gap-3">
              <Button href="/#join" arrow>
                Join the waitlist
              </Button>
              <Button href={BETA_MAIL} variant="ghost">
                Ask by email
              </Button>
            </div>
          </Reveal>
          <Reveal delay={80} className="card p-7 md:p-9">
            <span id="feedback" className="grid h-11 w-11 place-items-center rounded-full bg-primary/10 text-primary">
              <Lightbulb className="h-5 w-5" aria-hidden="true" />
            </span>
            <p className="eyebrow mt-6">Everyone else</p>
            <h2 className="mt-3 text-3xl">Ideas, bugs, partnerships</h2>
            <p className="mt-3 leading-relaxed text-muted-foreground">
              Colleges, coaching institutes, writers and anyone with a better idea: we would like to hear it.
            </p>
            <Button href="mailto:hello@saekhi.com?subject=Hello%20Saekhi" variant="ghost" className="mt-7">
              Write to us
            </Button>
          </Reveal>
        </div>
      </section>
    </Page>
  );
}
