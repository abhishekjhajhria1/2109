import { Button } from "@/components/ui/button";
import { Reveal } from "@/components/site/Reveal";
import { Hand, Tape } from "@/components/site/Notebook";
import { BETA_MAIL } from "@/lib/utils";

/** The last page: the way in. No gradient, no glow - paper, ink and one button. */
export function Join() {
  return (
    <section id="join" data-loop="" className="section pt-0" aria-labelledby="join-title">
      <div className="container">
        <Reveal className="card relative mx-auto max-w-4xl px-6 py-14 text-center md:px-16 md:py-20">
          <Tape className="-top-3 left-1/2 -translate-x-1/2 rotate-2" />
          <h2 id="join-title" className="text-5xl font-extrabold leading-[0.98] md:text-7xl">
            Less on your mind.
            <br />
            <span className="accent-word">More in it.</span>
          </h2>
          <p className="mx-auto mt-6 max-w-xl text-lg text-muted-foreground">
            Saekhi is free in the beta, on Android 13 or newer (64-bit). Tell me what you're studying and which phone you
            have.
          </p>
          <div className="mt-9 flex flex-wrap items-center justify-center gap-x-6 gap-y-4">
            <Button href={BETA_MAIL} size="lg" arrow>
              Ask for the beta
            </Button>
            <Button href="/guide" variant="link" className="text-base">
              Read the guide
            </Button>
          </div>
          <Hand tone="pencil" className="mt-6 block text-lg">
            we use your email only to send your invite
          </Hand>
        </Reveal>
      </div>
    </section>
  );
}
