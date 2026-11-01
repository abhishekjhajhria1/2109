import { Reveal } from "@/components/site/Reveal";
import { Ornament, Sunrise } from "@/components/site/Sunrise";
import { WaitlistForm } from "@/components/site/Waitlist";

/**
 * The last page: the way in. Since 1 Nov 2026 the waitlist (the owner: "we
 * need an waitlist count so when we are on playstore and app store we can
 * mail our waitlist"), under the same sunrise the page opened on, so it ends
 * where it began. The free Android beta is one tick in the same form.
 */
export function Join() {
  return (
    <section id="join" className="section pt-8" aria-labelledby="join-title">
      <div className="container">
        <div className="relative isolate overflow-hidden rounded-[2rem] border border-white/70 px-5 pb-16 pt-14 text-center md:rounded-[2.5rem] md:pb-24 md:pt-20">
          <Sunrise />
          <Reveal>
            <Ornament className="mx-auto text-white drop-shadow-[0_1px_6px_rgb(180_80_0/0.35)]" />
            <p className="eyebrow mt-6">The waitlist</p>
            <h2 id="join-title" className="mx-auto mt-5 max-w-3xl text-[2.9rem] leading-[1] tracking-[-0.03em] [font-weight:360] md:text-[4.6rem]">
              Less on your mind. <span className="accent-word">More in it.</span>
            </h2>
            <p className="lede mx-auto mt-6 max-w-xl">
              Saekhi is coming to the Play Store and the App Store. Leave your email, and we'll write once, on the day it's
              there.
            </p>
          </Reveal>
          <Reveal delay={120} className="mt-10">
            <WaitlistForm />
          </Reveal>
        </div>
      </div>
    </section>
  );
}
