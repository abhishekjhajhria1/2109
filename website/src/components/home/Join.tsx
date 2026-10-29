import { Button } from "@/components/ui/button";
import { Mark } from "@/components/site/Logo";
import { Reveal } from "@/components/site/Reveal";
import { BETA_MAIL } from "@/lib/utils";

export function Join() {
  return (
    <section id="join" className="section pt-0" aria-labelledby="join-title">
      <div className="container">
        <Reveal className="grain relative overflow-hidden rounded-[2rem] bg-cta px-6 py-16 text-center shadow-glow md:px-16 md:py-24">
          <div aria-hidden="true" className="absolute left-1/2 top-0 h-72 w-[42rem] -translate-x-1/2 -translate-y-1/2 rounded-full bg-white/20 blur-3xl" />
          <span className="relative mx-auto grid h-16 w-16 place-items-center rounded-2xl bg-paper text-ink shadow-card">
            <Mark className="h-12 w-12" />
          </span>
          <h2 id="join-title" className="relative mt-8 text-5xl font-extrabold leading-[0.95] md:text-7xl">
            Less on your mind.
            <br />
            <span className="accent-word">More in it.</span>
          </h2>
          <p className="relative mx-auto mt-6 max-w-xl text-lg text-white/80">
            Saekhi is free in the beta, on Android 13 or newer (64-bit). Tell me what you're studying and which phone you have.
          </p>
          <div className="relative mt-9 flex flex-wrap justify-center gap-3">
            <Button href={BETA_MAIL} size="lg" arrow className="bg-white text-ink shadow-none hover:bg-paper">
              Ask for the beta
            </Button>
            <Button href="/guide.html" variant="ghost" size="lg" className="border-white/25 bg-white/10 text-white hover:bg-white/15">
              Read the guide
            </Button>
          </div>
          <p className="relative mt-6 text-sm text-white/65">We use your email only to send your beta invite.</p>
        </Reveal>
      </div>
    </section>
  );
}
