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
          <a href="mailto:hello@saekhi.com" className="mt-4 inline-block font-display text-3xl font-bold text-gradient md:text-4xl">
            hello@saekhi.com
          </a>
        </>
      }
    >
      <section className="pb-24">
        <div className="container grid gap-4 md:grid-cols-2">
          <Reveal className="card p-7 md:p-9">
            <span id="beta" className="grid h-11 w-11 place-items-center rounded-2xl border bg-surface-2 text-primary-bright">
              <Smartphone className="h-5 w-5" aria-hidden="true" />
            </span>
            <p className="eyebrow mt-6">Students</p>
            <h2 className="mt-2 text-3xl font-bold">Join the Android beta</h2>
            <p className="mt-3 leading-relaxed text-muted-foreground">
              Tell us what you are studying and which phone you have. Android 13 or newer, on a 64-bit phone.
            </p>
            <Button href={BETA_MAIL} className="mt-7" arrow>
              Ask for the beta
            </Button>
          </Reveal>
          <Reveal delay={80} className="card p-7 md:p-9">
            <span id="feedback" className="grid h-11 w-11 place-items-center rounded-2xl border bg-surface-2 text-primary-bright">
              <Lightbulb className="h-5 w-5" aria-hidden="true" />
            </span>
            <p className="eyebrow mt-6">Everyone else</p>
            <h2 className="mt-2 text-3xl font-bold">Ideas, bugs, partnerships</h2>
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
