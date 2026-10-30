import { useEffect, useRef, useState } from "react";
import { AnimatePresence, m } from "framer-motion";
import { Status } from "@/components/ui/badge";
import { Phone, StatusBar } from "@/components/site/Phone";
import { Notice } from "@/components/site/Screens";
import { Reveal } from "@/components/site/Reveal";
import { SectionHead } from "@/components/site/Section";
import { NOTICES } from "@/content/home";
import { cn } from "@/lib/utils";

const SHOWN = 4;
const EVERY = 2600;

/** The lock screen's clock and date follow the newest notification. */
function clockOf(time: string) {
  return time.startsWith("Sun") ? ["19:00", "Sunday 1 November"] : [time, "Thursday 29 October"];
}

/**
 * What Saekhi says on its own, arriving on a lock screen one at a time. The
 * prerendered page shows the first four still; a running page brings the
 * rest in while the phone is on screen, and stops when it is not.
 */
export function SpeaksUp() {
  const [newest, setNewest] = useState(SHOWN - 1);
  const phone = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const node = phone.current;
    if (!node || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    let timer = 0;
    const io = new IntersectionObserver(([e]) => {
      window.clearInterval(timer);
      if (e.isIntersecting) timer = window.setInterval(() => setNewest((n) => (n + 1) % NOTICES.length), EVERY);
    });
    io.observe(node);
    return () => {
      io.disconnect();
      window.clearInterval(timer);
    };
  }, []);

  const shown = Array.from({ length: SHOWN }, (_, i) => (newest - i + NOTICES.length) % NOTICES.length);
  const [clock, date] = clockOf(NOTICES[newest].time);

  return (
    <section id="speaks" className="section border-t bg-surface/30" aria-labelledby="speaks-title">
      {/* A phone sees the head, then the phone, then the list; a wide screen puts the phone beside both. */}
      <div className="container grid items-center gap-x-20 gap-y-12 lg:grid-cols-[1fr_auto]">
        <SectionHead
          className="lg:col-start-1 lg:row-start-1 lg:self-end"
          eyebrow="It speaks up"
          title={<span id="speaks-title">A tap on the shoulder, at the right moment.</span>}
          lede="Not a feed to scroll. A few notifications a day, each with a reason, at the times you choose. A reminder you set always rings; the rest start rare, and a kind you keep ignoring stops."
        />
        <Reveal className="mx-auto w-[264px] sm:w-[290px] lg:col-start-2 lg:row-span-2 lg:row-start-1">
          <Phone ref={phone} screenClassName="bg-[linear-gradient(180deg,hsl(230_30%_22%),hsl(230_35%_9%))] text-white">
            <div className="[&>div>span:first-child]:invisible [&_*]:text-white [&_.bg-ink]:bg-white [&_.border-ink\/70]:border-white/70">
              <StatusBar />
            </div>
            <p aria-hidden="true" className="mt-7 text-center font-app text-[46px] font-medium leading-none tracking-tight tabular-nums">
              {clock}
            </p>
            <p aria-hidden="true" className="mt-1 text-center text-[11px] text-white/70">
              {date}
            </p>
            <ul
              aria-label="Notifications from Saekhi"
              className="mt-6 space-y-2 px-3 text-ink [mask-image:linear-gradient(180deg,#000_78%,transparent)]"
            >
              <AnimatePresence initial={false} mode="popLayout">
                {shown.map((i) => {
                  const n = NOTICES[i];
                  return (
                    <m.li
                      key={i}
                      layout
                      initial={{ opacity: 0, y: -18, scale: 0.96 }}
                      animate={{ opacity: 1, y: 0, scale: 1 }}
                      exit={{ opacity: 0, scale: 0.96, transition: { duration: 0.25 } }}
                      transition={{ type: "spring", stiffness: 380, damping: 32 }}
                    >
                      <Notice
                        title={n.title}
                        body={n.body}
                        time={n.time}
                        actions={n.actions}
                        tag={n.coming ? <span className="font-semibold uppercase tracking-wider text-[hsl(44_100%_27%)]">Coming</span> : undefined}
                      />
                    </m.li>
                  );
                })}
              </AnimatePresence>
            </ul>
          </Phone>
        </Reveal>

        <Reveal as="ol" className="grid gap-1.5 sm:grid-cols-2 lg:col-start-1 lg:row-start-2 lg:self-start">
          {NOTICES.map((n, i) => (
            <li
              key={n.label}
              className={cn(
                "flex items-center gap-3 rounded-xl border border-transparent px-3 py-2.5 transition-colors duration-500",
                i === newest && "border-border bg-surface shadow-card",
              )}
            >
              <span className="w-12 shrink-0 text-xs font-semibold tabular-nums text-primary">{n.time}</span>
              <span className="min-w-0 flex-1 text-sm font-medium">{n.label}</span>
              {n.coming && <Status coming />}
            </li>
          ))}
        </Reveal>
      </div>
    </section>
  );
}
