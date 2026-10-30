import { Coins, Cpu, GraduationCap, Repeat, Smartphone, TrendingUp, Users, Wallet } from "lucide-react";
import { Nav } from "@/components/site/Nav";
import { Footer, type Source } from "@/components/site/Footer";
import { Phone, Shot } from "@/components/site/Phone";
import { PlanScreen } from "@/components/site/Screens";
import { Reveal } from "@/components/site/Reveal";
import { Ref, SectionHead } from "@/components/site/Section";
import { CountUp } from "@/components/site/CountUp";
import { Status } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

/*
 * The note for investors, served only at investors.saekhi.com and never
 * linked from saekhi.com (the owner, 29 Oct 2026). Every claim follows the
 * `investor-pitch` and `positioning` skills. The round is $125k for about
 * eighteen months (the owner, 30 Oct 2026: "I'd like to go for a 125k pre
 * seed round", then "$125k (Recommended)"); its lines are costed in that
 * skill. What the round gets us is said as milestones, with no target the
 * owner has not set.
 */

const WRITE = "mailto:hello@saekhi.com?subject=Saekhi%20pre-seed";

const SOURCES: Source[] = [
  { id: "s1", text: "Placements, part 2. Insight, the student newspaper of IIT Bombay, 7 April 2026.", href: "https://insightiitb.org/placements-part-2/", site: "insightiitb.org" },
  { id: "s2", text: "Cowan, N. (2001). The magical number 4 in short-term memory. Behavioral and Brain Sciences 24(1), 87-114.", href: "https://doi.org/10.1017/S0140525X01003922", site: "doi.org" },
  { id: "s3", text: "Deloitte Global 2025 Gen Z and Millennial Survey, more than 23,000 people in 44 countries.", href: "https://www.deloitte.com/ge/en/issues/work/world-mental-health-day.html", site: "deloitte.com" },
  { id: "s4", text: "Sequoia Capital (2023). Generative AI's Act Two.", href: "https://www.sequoiacap.com/article/generative-ai-act-two/", site: "sequoiacap.com" },
  { id: "s5", text: "Snap acquires Saturn, a social calendar app for high school and college students. TechCrunch, 20 June 2025.", href: "https://techcrunch.com/2025/06/20/snap-acquires-saturn-a-social-calendar-app-for-high-school-and-college-students/", site: "techcrunch.com" },
  { id: "s6", text: "2025 App Store Award winners: Tiimo is the iPhone App of the Year.", href: "https://daringfireball.net/2025/12/2025_app_store_award_winners", site: "daringfireball.net" },
  { id: "s7", text: "Our estimate: 20 requests a day, each about 3,000 tokens in and 500 out, at the list price of a small current model (Claude Haiku 5.5: $0.10 per million tokens in, $0.50 out).", href: "https://platform.claude.com/docs/en/about-claude/pricing", site: "Anthropic pricing" },
  { id: "s8", text: "Google for Startups Cloud Program, AI tier.", href: "https://cloud.google.com/startup/ai", site: "cloud.google.com/startup/ai" },
  { id: "s9", text: "All India Survey on Higher Education 2021-22, Ministry of Education, Government of India.", href: "https://education.gov.in/sites/upload_files/mhrd/files/statistics-new/AISHE%20Book_2021-22_4.pdf", site: "education.gov.in" },
];

const LINKS = [
  { href: "#problem", label: "Problem" },
  { href: "#product", label: "Product" },
  { href: "#team", label: "Team" },
  { href: "#round", label: "The round" },
];

export default function Investors() {
  return (
    <>
      <Nav links={LINKS} cta={{ href: WRITE, label: "Write to me" }} />
      <main id="main">
        <Opening />
        <Problem />
        <Gap />
        <Product />
        <UsersNow />
        <WhyNow />
        <Money />
        <Team />
        <Round />
        <Close />
      </main>
      <Footer sources={SOURCES} links={[{ href: "https://saekhi.com/", label: "saekhi.com" }]} />
    </>
  );
}

function Opening() {
  const proof = [
    { value: <CountUp to={125} prefix="$" suffix="k" />, text: "pre-seed, for about eighteen months of runway" },
    { value: <CountUp to={15} />, text: "students use Saekhi every day, in a private Android beta" },
    { value: <CountUp to={43.3} suffix="M" decimals={1} />, text: <>students in Indian higher education<Ref n={9} /></> },
    { value: <CountUp to={33} suffix="¢" />, text: <>our estimate of the AI cost for one active student, for a month<Ref n={7} /></> },
  ];
  return (
    <section className="relative overflow-hidden pb-16 pt-32 md:pt-40">
      <div aria-hidden="true" className="absolute inset-0 -z-10 bg-aurora" />
      <div className="container">
        <p className="eyebrow">A note for investors &middot; Pre-seed &middot; October 2026</p>
        <h1 className="mt-6 max-w-5xl text-[2.6rem] font-extrabold leading-[1.02] tracking-[-0.028em] sm:text-6xl lg:text-[4.5rem]">
          Your AI that turns a{" "}
          <span className="accent-word bg-gradient-to-r from-chaos-coral to-chaos-amber bg-clip-text pr-1 text-transparent">goal</span>{" "}
          into a plan, and a plan into&nbsp;<span className="text-gradient">progress.</span>
        </h1>
        <p className="lede mt-7 max-w-3xl">
          I'm Abhishek. Saekhi is for college students: it turns a goal into a road, fits each day's step around everything
          else their week throws at them, teaches it and keeps it learned. It catches what comes at them from everywhere and
          keeps up when things change. Fifteen students use it every day. I'm raising $125k to go full time, hire one
          engineer, and take it across Indian campuses, and with those students into their first jobs.
        </p>
        <div className="mt-9 flex flex-wrap gap-3">
          <Button href={WRITE} size="lg" arrow>
            Write to me
          </Button>
          <Button href="#problem" variant="ghost" size="lg">
            Read the note
          </Button>
        </div>

        <div className="mt-16 grid grid-cols-2 gap-3 lg:grid-cols-4">
          {proof.map((p, i) => (
            <Reveal key={i} delay={i * 80} className="card p-5 md:p-7">
              <p className="font-display text-4xl font-extrabold tracking-tight text-gradient md:text-6xl">{p.value}</p>
              <p className="mt-2 text-sm leading-snug text-muted-foreground">{p.text}</p>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

function Problem() {
  const parts = [
    {
      title: "Plans change under them.",
      body: (
        <>
          In placement week at IIT Bombay, the evening interview slot officially ends at 1 a.m. One student was still waiting for
          an update at 2 a.m. and had to be back at 8, and one company put out a new shortlist on the day of its interviews with
          none of the original names on it.
          <Ref n={1} /> An ordinary week is a smaller version: a class moves, a deadline shifts, a test is announced on a Friday
          night.
        </>
      ),
    },
    {
      title: "What they need to know is everywhere.",
      body: "The class WhatsApp group, the placement cell's emails, the college portal, a photo of a notice board, a screenshot somebody forwarded at midnight.",
    },
    {
      title: "More on the plate than anyone can digest.",
      body: (
        <>
          A mind holds about four things at once.
          <Ref n={2} /> Forty percent of Gen Z say they feel stressed or anxious all or most of the time.
          <Ref n={3} />
        </>
      ),
    },
  ];
  return (
    <section id="problem" className="section border-t" aria-labelledby="problem-title">
      <div className="container">
        <SectionHead eyebrow="The problem" title={<span id="problem-title">A student's week doesn't go to plan.</span>} />
        <div className="mt-14 grid gap-4 md:grid-cols-3">
          {parts.map((p, i) => (
            <Reveal key={p.title} delay={i * 80} className="card p-7">
              <p className="font-display text-sm font-bold tracking-[0.2em] text-primary-bright">0{i + 1}</p>
              <h3 className="mt-3 text-2xl font-bold">{p.title}</h3>
              <p className="mt-3 leading-relaxed text-muted-foreground">{p.body}</p>
            </Reveal>
          ))}
        </div>
        <Reveal className="mt-8 max-w-3xl">
          <p className="lede">
            Every planner assumes you already have your life together: you type everything in, plan ahead and keep it up to date.
            When the week is chaos, the planner is wrong by Wednesday and you stop opening it.
          </p>
        </Reveal>
      </div>
    </section>
  );
}

/** Our view of where each tool sits, said as ours. */
const MAP = [
  { name: "Calendars and notes", x: 24, y: 24, note: "Hold what you type in" },
  { name: "Tiimo", x: 36, y: 46, note: "You plan with it, step by step", ref: 6 },
  { name: "Saturn", x: 63, y: 30, note: "Class schedules, shared", ref: 5 },
  { name: "Saekhi", x: 76, y: 10, note: "Takes it in, keeps it current", us: true },
  { name: "Chat assistants", x: 26, y: 72, note: "Answer anything, once asked" },
];

function Gap() {
  return (
    <section className="section border-t bg-surface/30" aria-labelledby="gap-title">
      <div className="container grid gap-14 lg:grid-cols-2 lg:items-center">
        <div>
          <SectionHead
            eyebrow="The gap"
            title={<span id="gap-title">Chatbots wait to be asked. Planners wait to be filled&nbsp;in.</span>}
          />
          <Reveal className="mt-6 space-y-4 text-lg leading-relaxed text-muted-foreground">
            <p>
              Nobody does the organizing for you. Today's AI is remarkable, and it waits: you have to know what to ask, find the
              time to ask it, and explain your situation from scratch every time. It doesn't know your interview just moved to 1
              a.m. That's part of why so few people make it a habit: on a typical day, a generative-AI app sees about 14% of its
              monthly users, against 60 to 65% for the best consumer apps.
              <Ref n={4} />
            </p>
            <p>
              Saekhi fills that gap. The AI underneath is the kind anyone can use. What's new is everything around it: Saekhi
              takes the mess in as it arrives, keeps the plan current, and comes to you at the moment it matters.
            </p>
          </Reveal>
        </div>

        <Reveal>
          <figure className="card p-5 md:p-7">
            <div className="relative aspect-square w-full rounded-xl border bg-background/60">
              <div aria-hidden="true" className="absolute inset-x-0 top-1/2 border-t border-dashed" />
              <div aria-hidden="true" className="absolute inset-y-0 left-1/2 border-l border-dashed" />
              <span className="absolute left-3 top-3 text-[10px] uppercase tracking-[0.14em] text-muted-foreground sm:text-[11px]">
                &uarr; Knows your week
              </span>
              <span className="absolute bottom-10 left-3 text-[10px] uppercase tracking-[0.14em] text-muted-foreground sm:text-[11px]">
                &darr; Generic
              </span>
              <span className="absolute bottom-3 left-3 text-[10px] uppercase tracking-[0.14em] text-muted-foreground sm:text-[11px]">
                &larr; Waits for you
              </span>
              <span className="absolute bottom-3 right-3 text-right text-[10px] uppercase tracking-[0.14em] text-muted-foreground sm:text-[11px]">
                Keeps up on its own &rarr;
              </span>
              <div aria-hidden="true" className="absolute right-[6%] top-[4%] h-32 w-32 bg-[radial-gradient(closest-side,hsl(var(--primary)/0.25),transparent)]" />
              <ul>
                {MAP.map((m) => (
                  <li
                    key={m.name}
                    className="absolute -translate-x-1/2 -translate-y-1/2"
                    style={{ left: `${m.x}%`, top: `${m.y}%` }}
                  >
                    <span
                      className={cn(
                        "flex flex-col items-center gap-1 whitespace-nowrap rounded-xl border px-2.5 py-1.5 text-center text-[11px] sm:text-xs",
                        m.us ? "border-primary-bright/60 bg-primary text-white shadow-glow" : "bg-surface-2 text-foreground/90",
                      )}
                    >
                      <b className="font-semibold">
                        {m.name}
                        {m.ref && <Ref n={m.ref} />}
                      </b>
                      <span className={cn("hidden sm:block", m.us ? "text-white/80" : "text-muted-foreground")}>{m.note}</span>
                    </span>
                  </li>
                ))}
              </ul>
            </div>
            <figcaption className="mt-4 text-sm text-muted-foreground">
              Where each sits, in our view. Good tools on either side; nobody in the middle, taking things in as they arrive and
              keeping the plan current when the day changes.
            </figcaption>
          </figure>
        </Reveal>
      </div>
    </section>
  );
}

function Product() {
  const verbs = [
    {
      title: "Catches it.",
      body: "Share, select or screenshot anything in any app, scan a page, or just say it. Saekhi finds the dates and times on its own, and “remind me to call Mum at 6” becomes a task with a time.",
    },
    {
      title: "Plans it.",
      body: "A plan for today built around what's due: one thing next instead of forty, and reminders that ring and can be answered Done or Later straight from the notification.",
    },
    {
      title: "Keeps up.",
      body: "Later moves a reminder in one tap. The evening look-back carries what didn't get done to tomorrow. Miss a week and nothing is lost, and nothing nags.",
    },
    {
      title: "Walks them to their goal.",
      body: "83 roadmaps for exams, roles and skills. Saekhi lays the road in the order each step builds on the last, puts today's step into today, teaches it with a short lesson, and brings it back just before they'd forget it.",
    },
  ];
  const shots = [
    { name: "things-to-do", cap: "Caught and planned.", sub: "The essay due at 7, and a line from a lecture to come back to at 7:05.", alt: "Things to do: Hand in the essay, due today at 7 pm; a line from a lecture planned for 7:05 pm." },
    { name: "plan", cap: "Planned around the day.", sub: "A morning brief at the time they chose, and the day in order. Drawn in the app's own style.", alt: "" },
    { name: "review-answer", cap: "Back before it fades.", sub: "What they learned returns just before they'd forget it.", alt: "A review card with its answer and four grades, each showing when the card comes back." },
  ];
  return (
    <section id="product" className="section border-t" aria-labelledby="product-title">
      <div className="container">
        <SectionHead eyebrow="What it does" title={<span id="product-title">Catch it. Plan it. Keep up.</span>} />
        <div className="mt-14 grid gap-4 md:grid-cols-2">
          {verbs.map((v, i) => (
            <Reveal key={v.title} delay={i * 60} className="card p-7">
              <div className="flex items-center justify-between">
                <h3 className="text-2xl font-bold">{v.title}</h3>
                <Status />
              </div>
              <p className="mt-3 leading-relaxed text-muted-foreground">{v.body}</p>
            </Reveal>
          ))}
        </div>
        <div className="mt-4 grid gap-4 md:grid-cols-2">
          <Reveal className="flex flex-col gap-3 rounded-2xl border border-coming/40 bg-coming/5 p-6">
            <Status state="building" className="self-start" />
            <p className="leading-relaxed text-muted-foreground">
              <b className="text-foreground">Saekhi Horizon</b>, our cloud AI, off until a student turns it on: answers in depth, a road from
              any goal in their own words, reshaped around their week. Saekhi's engine checks every draft against the week
              before it is kept.
            </p>
          </Reveal>
          <Reveal delay={80} className="flex flex-col gap-3 rounded-2xl border border-dashed p-6">
            <Status state="next" className="self-start" />
            <p className="leading-relaxed text-muted-foreground">
              Re-planning the whole day when one thing moves, saying what can wait when there's too much, a calendar widget,
              and the timetable from a photo.
            </p>
          </Reveal>
        </div>

        <div className="mt-20 grid gap-12 sm:grid-cols-3 sm:gap-6 lg:gap-12">
          {shots.map((s, i) => (
            <Reveal key={s.name} delay={i * 100} as="figure" className="mx-auto w-full max-w-[260px]">
              <Phone>{s.name === "plan" ? <PlanScreen /> : <Shot name={s.name} alt={s.alt} />}</Phone>
              <figcaption className="mt-5 text-sm leading-relaxed text-muted-foreground">
                <b className="text-foreground">{s.cap}</b> {s.sub}
              </figcaption>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

function UsersNow() {
  return (
    <section className="section border-t bg-surface/30" aria-labelledby="users-title">
      <div className="container grid gap-12 lg:grid-cols-[auto_1fr] lg:gap-24">
        <Reveal>
          <p className="font-display text-[8rem] font-extrabold leading-none tracking-tight text-gradient md:text-[11rem]">
            <CountUp to={15} />
          </p>
          <p className="text-muted-foreground">students, every day</p>
        </Reveal>
        <div>
          <SectionHead eyebrow="Who uses it" title={<span id="users-title">Fifteen students, every day.</span>} />
          <Reveal className="mt-6 max-w-2xl space-y-4 text-lg leading-relaxed text-muted-foreground">
            <p>
              Fifteen students open Saekhi every day in a private Android beta. Back in September, I described Saekhi by its
              engine. Since then I've spent my time listening to the people using it, and the same three things keep coming up:
              planning the day with reminders that actually ring, keeping the things that come at them from everywhere, and
              getting through placement season. So that's where Saekhi goes first.
            </p>
            <p>
              Nothing in the app pushes them to come back. There are no streaks, no ads and no notifications they didn't choose.
              They come back because it helps.
            </p>
            <p className="text-foreground">
              What I'm measuring next is what matters: how much of a student's week Saekhi holds without them typing it in, and
              how many keep using it once placement season is over.
            </p>
          </Reveal>
        </div>
      </div>
    </section>
  );
}

function WhyNow() {
  const reasons = [
    {
      icon: Coins,
      title: "AI got cheap enough to give every student.",
      body: (
        <>
          With today's small models, we estimate the cloud AI for an active student at about 33 cents a month.
          <Ref n={7} /> A personal assistant used to be something only a few could afford. It doesn't have to be any more.
        </>
      ),
    },
    {
      icon: Cpu,
      title: "The phone can carry the rest.",
      body: "Saekhi's brain is a Rust core that runs on the student's phone, offline. Planning, reminders and everything Saekhi knows about them live there, not on our servers, so one more student costs us almost nothing.",
    },
    {
      icon: GraduationCap,
      title: "The worst weeks come on a calendar.",
      body: "Placement season comes round every year, campus after campus. It hits a whole batch in the same week, and students tell each other what helped. That's how we plan to spread Saekhi: one batch at a time.",
    },
    {
      icon: Repeat,
      title: "It gets better the longer it's used.",
      body: "Everything a student does stays as a record on their phone, so Saekhi knows their week, what they've kept and what they're forgetting, and can always say why it suggests something. That record is hard to copy, and it never leaves the phone without their say.",
    },
  ];
  return (
    <section className="section border-t" aria-labelledby="now-title">
      <div className="container">
        <SectionHead eyebrow="Why now" title={<span id="now-title">This couldn't have worked two years ago.</span>} />
        <div className="mt-14 grid gap-4 md:grid-cols-2">
          {reasons.map(({ icon: Icon, title, body }, i) => (
            <Reveal key={title} delay={i * 60} className="card p-7">
              <span className="grid h-11 w-11 place-items-center rounded-2xl border bg-surface-2 text-primary-bright">
                <Icon className="h-5 w-5" aria-hidden="true" />
              </span>
              <h3 className="mt-5 text-xl font-bold">{title}</h3>
              <p className="mt-2 leading-relaxed text-muted-foreground">{body}</p>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

function Money() {
  const steps = [
    { icon: Smartphone, title: "Free core", body: "Catching, planning, reminders and everything they keep run on the phone, so they stay free." },
    {
      icon: Wallet,
      title: "A student plan, to be tested",
      body: "We charge where we carry a cost, Saekhi Horizon, the cloud AI: answers in depth, roads drawn from any goal, and a mock-interview tutor. We'll test it once Horizon ships.",
    },
    {
      icon: TrendingUp,
      title: "Graduates who can pay more",
      body: "Students graduate into young professionals who need the same help. Saekhi goes with them, so a batch moves up instead of moving on.",
    },
  ];
  return (
    <section className="section border-t bg-surface/30" aria-labelledby="money-title">
      <div className="container">
        <SectionHead eyebrow="How it makes money" title={<span id="money-title">Free where it costs us nothing.</span>} />
        <ol className="mt-14 grid gap-4 md:grid-cols-3">
          {steps.map(({ icon: Icon, title, body }, i) => (
            <Reveal as="li" key={title} delay={i * 80} className="card relative p-7">
              <span className="grid h-11 w-11 place-items-center rounded-2xl border bg-surface-2 text-primary-bright">
                <Icon className="h-5 w-5" aria-hidden="true" />
              </span>
              <h3 className="mt-5 text-xl font-bold">{title}</h3>
              <p className="mt-2 leading-relaxed text-muted-foreground">{body}</p>
              {i < steps.length - 1 && (
                <span aria-hidden="true" className="absolute -right-3 top-1/2 z-10 hidden h-6 w-6 -translate-y-1/2 place-items-center rounded-full border bg-background text-xs text-muted-foreground md:grid">
                  &rarr;
                </span>
              )}
            </Reveal>
          ))}
        </ol>
      </div>
    </section>
  );
}

function Team() {
  const hires = [
    ["An AI and backend engineer", "from the first month, paid by this round: Saekhi Horizon, and re-planning."],
    ["A mobile engineer", "after the seed round, to bring Saekhi to the iPhone."],
    ["A product designer", "after the seed round."],
    ["A growth and content lead", "after the seed round. Until then, campus pilots and short videos are mine."],
  ];
  return (
    <section id="team" className="section border-t" aria-labelledby="team-title">
      <div className="container">
        <SectionHead eyebrow="Team" title={<span id="team-title">Built by someone who lived it.</span>} />
        <div className="mt-14 grid gap-4 lg:grid-cols-[1.4fr_1fr]">
          <Reveal className="card relative overflow-hidden p-7 md:p-10">
            <div aria-hidden="true" className="absolute -right-24 -top-24 h-72 w-72 bg-[radial-gradient(closest-side,hsl(var(--primary)/0.18),transparent)]" />
            <div className="relative flex items-center gap-4">
              <span className="grid h-16 w-16 place-items-center rounded-full bg-gradient-to-br from-primary-bright via-primary to-chaos-coral p-[2px]">
                <span className="grid h-full w-full place-items-center rounded-full bg-surface font-display text-xl font-bold">AJ</span>
              </span>
              <div>
                <h3 className="text-2xl font-bold">Abhishek Jhajhria</h3>
                <p className="text-muted-foreground">Founder</p>
              </div>
            </div>
            <div className="relative mt-6 space-y-4 text-lg leading-relaxed text-muted-foreground">
              <p>
                I'm a recent graduate, and I've lived this: classes, deadlines and exam prep all at once, and now a 9-to-7 job on
                top. I built Saekhi myself on nights and weekends, using AI tools to work at the pace of a small team: a Rust core,
                the Android app and a browser extension. In the last six weeks alone I shipped the assistant, reminders you answer
                from the notification, tasks from what you say, and keeping anything from any app.
              </p>
              <p className="text-foreground">
                I go full time the day this round closes. We'll work remotely, with no office, so the money goes into the product.
              </p>
            </div>
          </Reveal>

          <div className="grid gap-4">
            {[
              ["Manoj Nehra", "Advisor. IIT Kharagpur graduate."],
              ["Sonu Nimiwal", "Advisor. IIT Kharagpur graduate, assistant professor."],
            ].map(([name, role], i) => (
              <Reveal key={name} delay={i * 80} className="card flex items-center gap-4 p-6">
                <span className="grid h-12 w-12 shrink-0 place-items-center rounded-full border bg-surface-2">
                  <Users className="h-5 w-5 text-primary-bright" aria-hidden="true" />
                </span>
                <div>
                  <h3 className="text-lg font-bold">{name}</h3>
                  <p className="text-sm text-muted-foreground">{role}</p>
                </div>
              </Reveal>
            ))}
          </div>
        </div>

        <Reveal className="card mt-4 p-7 md:p-10">
          <p className="eyebrow">The gaps I can't fill alone: the first hire, and the three after it</p>
          <ol className="mt-6 grid gap-4 md:grid-cols-4">
            {hires.map(([who, why], i) => (
              <li key={who} className="rounded-xl border bg-surface-2 p-5">
                <span className="font-display text-sm font-bold tracking-[0.2em] text-primary-bright">0{i + 1}</span>
                <p className="mt-2 font-semibold">{who}</p>
                {why && <p className="mt-1 text-sm leading-relaxed text-muted-foreground">{why}</p>}
              </li>
            ))}
          </ol>
        </Reveal>
      </div>
    </section>
  );
}

const BUDGET = [
  { name: "People", amount: 82, tone: "bg-primary", note: "Me and one AI and backend engineer, both full time from the first month, remote in India" },
  { name: "AI and hardware", amount: 15, tone: "bg-chaos-sky", note: "Cloud AI for students, paid by use, servers, and Android test phones from budget to flagship" },
  { name: "Growth", amount: 10, tone: "bg-chaos-mint", note: "Pilots on campuses through two placement seasons, and short videos" },
  { name: "Company", amount: 8, tone: "bg-chaos-amber", note: "Setting the company up the way our investors need it, with legal and accounting" },
  { name: "Buffer", amount: 10, tone: "bg-muted-foreground/60", note: "For what we didn't plan for" },
];

function Round() {
  const total = BUDGET.reduce((s, b) => s + b.amount, 0);
  return (
    <section id="round" className="section border-t bg-surface/30" aria-labelledby="round-title">
      <div className="container">
        <SectionHead
          eyebrow="The round"
          title={<span id="round-title">$125k, for about eighteen months.</span>}
          lede="Two of us, remote in India, with no office, so nearly all of it goes into people and the product. There are no GPUs to buy: the AI on the phone costs us nothing to run, and at our size paying for cloud AI by use costs far less than owning or renting servers for it."
        />

        <Reveal className="card mt-14 p-6 md:p-10">
          <div className="flex h-5 w-full overflow-hidden rounded-full bg-surface-2" aria-hidden="true">
            {BUDGET.map((b, i) => (
              <span
                key={b.name}
                className={cn("grow-x h-full", b.tone)}
                style={{ width: `${(b.amount / total) * 100}%`, ["--d" as string]: `${i * 120}ms` }}
              />
            ))}
          </div>
          <table className="mt-8 w-full text-left">
            <caption className="sr-only">Where the $125k goes</caption>
            <tbody className="divide-y">
              {BUDGET.map((b) => (
                <tr key={b.name}>
                  <th scope="row" className="py-4 pr-4 align-top font-normal">
                    <span className="flex items-center gap-3 font-semibold">
                      <span className={cn("h-3 w-3 shrink-0 rounded-full", b.tone)} aria-hidden="true" />
                      {b.name}
                    </span>
                    <span className="mt-1 block pl-6 text-sm leading-relaxed text-muted-foreground">{b.note}</span>
                  </th>
                  <td className="py-4 text-right align-top font-display text-xl font-bold tabular-nums">${b.amount}k</td>
                </tr>
              ))}
              <tr>
                <th scope="row" className="pt-5 text-lg font-bold">
                  Total
                </th>
                <td className="pt-5 text-right font-display text-3xl font-extrabold tabular-nums text-gradient">${total}k</td>
              </tr>
            </tbody>
          </table>
        </Reveal>

        <Reveal className="mt-4 rounded-2xl border border-dashed p-6 text-muted-foreground">
          We'll also apply for startup cloud credits; Google's program alone offers funded AI startups up to $350k.
          <Ref n={8} /> Whatever they cover goes back into runway.
        </Reveal>

        <Reveal className="card relative mt-4 overflow-hidden p-7 md:p-10">
          <div aria-hidden="true" className="absolute -bottom-24 -right-24 h-72 w-72 bg-[radial-gradient(closest-side,hsl(var(--coral)/0.14),transparent)]" />
          <h3 className="relative text-2xl font-bold md:text-3xl">What it gets us</h3>
          <ul className="relative mt-6 grid gap-3 md:grid-cols-2">
            {[
              <>Saekhi Horizon switched on: answers in depth, and a road from any goal, reshaped around each student's week</>,
              <>Re-planning when things move, and a clear &ldquo;this can wait&rdquo; when there's too much</>,
              <>Saekhi on the Play Store, out of private beta</>,
              <>
                Two placement seasons of campus pilots, and the numbers a seed round needs: how many use it every day, how much
                of their week it holds, and how many stay once placements are over
              </>,
            ].map((t, i) => (
              <li key={i} className="flex gap-3 rounded-xl border bg-surface-2 p-4 leading-relaxed">
                <span className="mt-1.5 h-2 w-2 shrink-0 rounded-full bg-primary-bright" aria-hidden="true" />
                <span>{t}</span>
              </li>
            ))}
          </ul>
        </Reveal>
      </div>
    </section>
  );
}

function Close() {
  return (
    <section className="section pt-0">
      <div className="container">
        <Reveal className="relative overflow-hidden rounded-[2rem] bg-cta px-6 py-16 text-center text-white shadow-glow md:px-16 md:py-24">
          <h2 className="relative mx-auto max-w-3xl text-4xl font-extrabold leading-[1.02] md:text-6xl">
            If this is a problem you'd want to help solve, I'd love to talk.
          </h2>
          <div className="relative mt-9 flex justify-center">
            <Button href={WRITE} size="lg" arrow className="bg-white text-ink shadow-none hover:bg-paper">
              hello@saekhi.com
            </Button>
          </div>
          <p className="relative mt-8 font-serif text-3xl italic">Abhishek</p>
        </Reveal>
      </div>
    </section>
  );
}
