import { Nav } from "@/components/site/Nav";
import { Footer, type Source } from "@/components/site/Footer";
import { StillPicture } from "@/components/site/Page";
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
 *
 * Since 4 Dec 2026 it wears the home page's look (src/film/film.css): it
 * opens on its still from the film, with the label, headline, the founder's
 * opening and the two ways in over it in the shared header's order, then
 * reads like the sections after the film (section.after: a hairline and
 * room above each) - rules and space instead of boxes, Newsreader headlines,
 * ivory on black. Gold marks only what Saekhi has done (a gold dot) and the
 * one thing to do; a problem, a hire not made yet or a milestone still ahead
 * is a hollow ivory ring. The words are the founder's and did not change
 * with the look: every one is as it was before the restyle, in the same order.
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

/* The type of this page, from film.css. A small headline (a point in a list)
   is Newsreader at its text optical size, one step up from light, as the
   home page's promises are; a large one keeps the display cut. */
const H3_SMALL = "text-[clamp(22px,2vw,27px)] font-normal leading-[1.18] tracking-[-0.008em] [font-variation-settings:'opsz'_24]";
const H3_LARGE = "text-[clamp(28px,3vw,40px)] leading-[1.06]";
const BODY = "text-[clamp(16px,1.3vw,18px)] leading-[1.6] text-muted-foreground";
/* Lists ruled like the home page's: a hairline above each point, space between the columns. */
const COLS = "gap-x-[clamp(28px,4vw,64px)]";
const RULED = "border-t py-[clamp(22px,2.6vw,32px)]";
const SMALL_CAPS = "text-[11px] font-medium uppercase leading-none tracking-[0.2em]";

/** Not yet: a problem, a hire to make, a milestone ahead. A hollow ivory ring. */
function Ring({ className }: { className?: string }) {
  return (
    <i
      aria-hidden="true"
      className={cn("inline-block h-2 w-2 shrink-0 rounded-full shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.8)]", className)}
    />
  );
}

/** Done: what Saekhi has done. A gold dot, lit as the film lights it. */
function Dot({ className }: { className?: string }) {
  return (
    <i
      aria-hidden="true"
      className={cn("inline-block h-2 w-2 shrink-0 rounded-full bg-gold shadow-[0_0_10px_2px_hsl(var(--gold)/0.75)]", className)}
    />
  );
}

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
    <>
      {/* The still from the film with the note's label, its headline, the
          founder's opening and the two ways in over it, in the order the note
          has always had them - the shared page header (Page.tsx), on the whole
          first screen as the home page's first still is: the note is the
          investors host's only page. */}
      <section className="page-still min-h-screen min-h-svh" aria-labelledby="note-title">
        <StillPicture name="investors" />
        <div className="shade" aria-hidden="true" />
        {/* The note's words climb higher over its still than any other page's
            (the founder's opening is a paragraph, not a line), so a little more
            dark comes up behind them: from the foot, on the words' side only
            from a tablet up, so the rest of the picture keeps its light. */}
        <div
          aria-hidden="true"
          className="pointer-events-none absolute inset-x-0 bottom-0 z-[1] h-[80%] bg-gradient-to-t from-background/75 via-background/40 to-transparent md:[mask-image:linear-gradient(to_right,#000_40%,transparent_78%)]"
        />
        <div className="words">
          <p className="kick">A note for investors &middot; Pre-seed &middot; October 2026</p>
          <h1 id="note-title">
            Your AI that turns a goal into a plan, and a plan into&nbsp;<em className="text-gold-hot">progress.</em>
          </h1>
          <p className="lede">
            I'm Abhishek. Saekhi is for college students: it turns a goal into a road, fits each day's step around everything
            else their week throws at them, teaches it and keeps it learned. It catches what comes at them from everywhere and
            keeps up when things change. Fifteen students use it every day. I'm raising $125k to go full time, hire one
            engineer, and take it across Indian campuses, and with those students into their first jobs.
          </p>
          <div className="acts">
            <Button href={WRITE} size="lg" arrow>
              Write to me
            </Button>
            <Button href="#problem" variant="ghost" size="lg">
              Read the note
            </Button>
          </div>
        </div>
      </section>

      {/* The four numbers under the still, as /work sets its own. */}
      <div className="pb-[clamp(84px,14vh,160px)] pt-[clamp(36px,5vw,60px)]">
        <div className="container">
          <ul className={cn("grid grid-cols-2 lg:grid-cols-4", COLS)}>
            {proof.map((p, i) => (
              <Reveal as="li" key={i} delay={i * 80} className="border-t pb-4 pt-[22px]">
                <p className="font-display text-[clamp(44px,5.2vw,76px)] leading-none">{p.value}</p>
                <p className="mt-3 text-[clamp(14px,1.2vw,15.5px)] leading-snug text-muted-foreground">{p.text}</p>
              </Reveal>
            ))}
          </ul>
        </div>
      </div>
    </>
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
    <section id="problem" className="after" aria-labelledby="problem-title">
      <div className="container">
        <SectionHead eyebrow="The problem" title={<span id="problem-title">A student's week doesn't go to plan.</span>} />
        <ol className={cn("mt-14 grid md:grid-cols-3", COLS)}>
          {parts.map((p, i) => (
            <Reveal as="li" key={p.title} delay={i * 80} className={RULED}>
              <p className={cn("flex items-center gap-3 text-faint", SMALL_CAPS)}>
                <Ring />0{i + 1}
              </p>
              <h3 className={cn("mt-5", H3_SMALL)}>{p.title}</h3>
              <p className="mt-3 leading-relaxed text-muted-foreground">{p.body}</p>
            </Reveal>
          ))}
        </ol>
        <Reveal className="mt-12 max-w-3xl md:mt-16">
          <p className="font-display text-[clamp(22px,2.2vw,30px)] leading-[1.32] [font-variation-settings:'opsz'_36]">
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
  const axis = cn("absolute text-[10px] sm:text-[11px] font-medium uppercase leading-none tracking-[0.16em] text-faint");
  return (
    <section className="after" aria-labelledby="gap-title">
      <div className="container grid gap-14 lg:grid-cols-2 lg:items-center lg:gap-20">
        <div>
          <SectionHead
            eyebrow="The gap"
            title={<span id="gap-title">Chatbots wait to be asked. Planners wait to be filled&nbsp;in.</span>}
          />
          <Reveal className={cn("mt-6 space-y-4", BODY)}>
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

        {/* The map is drawn as the film draws its places: a hollow ring for each
            tool that waits, Saekhi's gold dot for the one that keeps up. */}
        <Reveal>
          <figure>
            <div className="relative aspect-square w-full rounded-[2px] border">
              <div aria-hidden="true" className="absolute inset-x-0 top-1/2 border-t" />
              <div aria-hidden="true" className="absolute inset-y-0 left-1/2 border-l" />
              <span className={cn(axis, "left-3 top-3")}>&uarr; Knows your week</span>
              <span className={cn(axis, "bottom-10 left-3")}>&darr; Generic</span>
              <span className={cn(axis, "bottom-3 left-3")}>&larr; Waits for you</span>
              <span className={cn(axis, "bottom-3 right-3 text-right")}>Keeps up on its own &rarr;</span>
              <ul>
                {MAP.map((m) => (
                  <li
                    key={m.name}
                    className="absolute flex -translate-x-1/2 -translate-y-1 flex-col items-center gap-2 whitespace-nowrap text-center"
                    style={{ left: `${m.x}%`, top: `${m.y}%` }}
                  >
                    {m.us ? <Dot /> : <Ring />}
                    <span className="flex flex-col items-center gap-1 bg-background px-1.5 pb-0.5">
                      <b className="font-display text-[13px] font-normal leading-none text-foreground [font-variation-settings:'opsz'_24] sm:text-[15px]">
                        {m.name}
                        {m.ref && <Ref n={m.ref} />}
                      </b>
                      <span className={cn("hidden text-xs leading-tight sm:block", m.us ? "text-gold" : "text-faint")}>{m.note}</span>
                    </span>
                  </li>
                ))}
              </ul>
            </div>
            <figcaption className="mt-4 text-sm leading-relaxed text-muted-foreground">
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
    <section id="product" className="after" aria-labelledby="product-title">
      <div className="container">
        <SectionHead eyebrow="What it does" title={<span id="product-title">Catch it. Plan it. Keep up.</span>} />
        {/* One ruled list, as the home page's verbs: what works now, then what is being built and what comes next. */}
        <ul className={cn("mt-14 grid md:grid-cols-2", COLS)}>
          {verbs.map((v, i) => (
            <Reveal as="li" key={v.title} delay={(i % 2) * 60} className={RULED}>
              <div className="flex items-baseline justify-between gap-4">
                <h3 className={H3_LARGE}>{v.title}</h3>
                <Status />
              </div>
              <p className="mt-3 max-w-[34rem] leading-relaxed text-muted-foreground">{v.body}</p>
            </Reveal>
          ))}
          <Reveal as="li" className={cn(RULED, "md:border-b")}>
            <Status state="building" />
            <p className="mt-4 max-w-[34rem] leading-relaxed text-muted-foreground">
              <b className="font-medium text-foreground">Saekhi Horizon</b>, our cloud AI, off until a student turns it on: answers in depth, a road from
              any goal in their own words, reshaped around their week. Saekhi's engine checks every draft against the week
              before it is kept.
            </p>
          </Reveal>
          <Reveal as="li" delay={60} className={cn(RULED, "border-b")}>
            <Status state="next" />
            <p className="mt-4 max-w-[34rem] leading-relaxed text-muted-foreground">
              Re-planning the whole day when one thing moves, saying what can wait when there's too much, a calendar widget,
              and the timetable from a photo.
            </p>
          </Reveal>
        </ul>

        <div className="mt-20 grid gap-12 sm:grid-cols-3 sm:gap-6 md:mt-28 lg:gap-12">
          {shots.map((s, i) => (
            <Reveal key={s.name} delay={i * 100} as="figure" className="mx-auto w-full max-w-[260px]">
              <Phone>{s.name === "plan" ? <PlanScreen /> : <Shot name={s.name} alt={s.alt} />}</Phone>
              <figcaption className="mt-5 text-sm leading-relaxed text-muted-foreground">
                <b className="font-medium text-foreground">{s.cap}</b> {s.sub}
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
    <section className="after" aria-labelledby="users-title">
      <div className="container grid gap-12 lg:grid-cols-[auto_1fr] lg:gap-24">
        <Reveal>
          <p className="font-display text-[8rem] leading-[0.9] md:text-[11rem]">
            <CountUp to={15} />
          </p>
          <p className="mt-5 flex items-center gap-3 text-muted-foreground">
            <Dot />
            students, every day
          </p>
        </Reveal>
        <div>
          <SectionHead eyebrow="Who uses it" title={<span id="users-title">Fifteen students, every day.</span>} />
          <Reveal className={cn("mt-6 max-w-2xl space-y-4", BODY)}>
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
      title: "AI got cheap enough to give every student.",
      body: (
        <>
          With today's small models, we estimate the cloud AI for an active student at about 33 cents a month.
          <Ref n={7} /> A personal assistant used to be something only a few could afford. It doesn't have to be any more.
        </>
      ),
    },
    {
      title: "The phone can carry the rest.",
      body: "Saekhi's brain is a Rust core that runs on the student's phone, offline. Planning, reminders and everything Saekhi knows about them live there, not on our servers, so one more student costs us almost nothing.",
    },
    {
      title: "The worst weeks come on a calendar.",
      body: "Placement season comes round every year, campus after campus. It hits a whole batch in the same week, and students tell each other what helped. That's how we plan to spread Saekhi: one batch at a time.",
    },
    {
      title: "It gets better the longer it's used.",
      body: "Everything a student does stays as a record on their phone, so Saekhi knows their week, what they've kept and what they're forgetting, and can always say why it suggests something. That record is hard to copy, and it never leaves the phone without their say.",
    },
  ];
  return (
    <section className="after" aria-labelledby="now-title">
      <div className="container">
        <SectionHead eyebrow="Why now" title={<span id="now-title">This couldn't have worked two years ago.</span>} />
        <ul className={cn("mt-14 grid md:grid-cols-2", COLS)}>
          {reasons.map(({ title, body }, i) => (
            <Reveal as="li" key={title} delay={(i % 2) * 60} className={RULED}>
              <h3 className={H3_SMALL}>{title}</h3>
              <p className="mt-3 max-w-[34rem] leading-relaxed text-muted-foreground">{body}</p>
            </Reveal>
          ))}
        </ul>
      </div>
    </section>
  );
}

function Money() {
  const steps = [
    { title: "Free core", body: "Catching, planning, reminders and everything they keep run on the phone, so they stay free." },
    {
      title: "A student plan, to be tested",
      body: "We charge where we carry a cost, Saekhi Horizon, the cloud AI: answers in depth, roads drawn from any goal, and a mock-interview tutor. We'll test it once Horizon ships.",
    },
    {
      title: "Graduates who can pay more",
      body: "Students graduate into young professionals who need the same help. Saekhi goes with them, so a batch moves up instead of moving on.",
    },
  ];
  return (
    <section className="after" aria-labelledby="money-title">
      <div className="container">
        <SectionHead eyebrow="How it makes money" title={<span id="money-title">Free where it costs us nothing.</span>} />
        {/* Three steps on one ruled line, an arrow in each gap between them. */}
        <ol className={cn("mt-14 grid md:grid-cols-3", COLS)}>
          {steps.map(({ title, body }, i) => (
            <Reveal as="li" key={title} delay={i * 80} className={cn("relative", RULED)}>
              <h3 className={H3_SMALL}>{title}</h3>
              <p className="mt-3 leading-relaxed text-muted-foreground">{body}</p>
              {i < steps.length - 1 && (
                <span
                  aria-hidden="true"
                  className="absolute right-0 top-0 hidden -translate-y-1/2 translate-x-[calc(50%+clamp(14px,2vw,32px))] text-sm leading-none text-faint md:block"
                >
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
    <section id="team" className="after" aria-labelledby="team-title">
      <div className="container">
        <SectionHead eyebrow="Team" title={<span id="team-title">Built by someone who lived it.</span>} />
        <div className="mt-14 grid gap-12 lg:grid-cols-[1.4fr_1fr] lg:gap-20">
          <Reveal className="border-t pt-8">
            <div className="flex items-center gap-4">
              <span className="grid h-14 w-14 shrink-0 place-items-center rounded-full font-display text-xl shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.3)]">
                AJ
              </span>
              <div>
                <h3 className="text-[clamp(26px,2.4vw,32px)] leading-[1.1]">Abhishek Jhajhria</h3>
                <p className="mt-1 text-muted-foreground">Founder</p>
              </div>
            </div>
            <div className={cn("mt-6 space-y-4", BODY)}>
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

          <ul className="self-start">
            {[
              ["Manoj Nehra", "Advisor. IIT Kharagpur graduate."],
              ["Sonu Nimiwal", "Advisor. IIT Kharagpur graduate, assistant professor."],
            ].map(([name, role], i) => (
              <Reveal as="li" key={name} delay={i * 80} className={cn("border-t py-6", i === 1 && "border-b")}>
                <h3 className={H3_SMALL}>{name}</h3>
                <p className="mt-1.5 text-sm text-muted-foreground">{role}</p>
              </Reveal>
            ))}
          </ul>
        </div>

        <Reveal className="mt-16 md:mt-24">
          <p className="sub-kick">The gaps I can't fill alone: the first hire, and the three after it</p>
          <ol className={cn("mt-6 grid md:grid-cols-2 lg:grid-cols-4", COLS)}>
            {hires.map(([who, why], i) => (
              <li key={who} className="border-t pb-6 pt-5">
                <p className={cn("flex items-center gap-3 text-faint", SMALL_CAPS)}>
                  <Ring />0{i + 1}
                </p>
                <p className={cn("mt-4 font-display", H3_SMALL)}>{who}</p>
                {why && <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{why}</p>}
              </li>
            ))}
          </ol>
        </Reveal>
      </div>
    </section>
  );
}

/* The budget is drawn in ivory alone, a step fainter for each smaller line,
   and the buffer - what we didn't plan for - as a hollow outline. */
const BUDGET = [
  { name: "People", amount: 82, tone: "bg-foreground/90", note: "Me and one AI and backend engineer, both full time from the first month, remote in India" },
  { name: "AI and hardware", amount: 15, tone: "bg-foreground/60", note: "Cloud AI for students, paid by use, servers, and Android test phones from budget to flagship" },
  { name: "Growth", amount: 10, tone: "bg-foreground/40", note: "Pilots on campuses through two placement seasons, and short videos" },
  { name: "Company", amount: 8, tone: "bg-foreground/25", note: "Setting the company up the way our investors need it, with legal and accounting" },
  { name: "Buffer", amount: 10, tone: "shadow-[inset_0_0_0_1px_hsl(var(--foreground)/0.55)]", note: "For what we didn't plan for" },
];

function Round() {
  const total = BUDGET.reduce((s, b) => s + b.amount, 0);
  return (
    <section id="round" className="after" aria-labelledby="round-title">
      <div className="container">
        <SectionHead
          eyebrow="The round"
          title={<span id="round-title">$125k, for about eighteen months.</span>}
          lede="Two of us, remote in India, with no office, so nearly all of it goes into people and the product. There are no GPUs to buy: the AI on the phone costs us nothing to run, and at our size paying for cloud AI by use costs far less than owning or renting servers for it."
        />

        <Reveal className="mt-14 max-w-4xl">
          <div className="flex h-3 w-full gap-[3px]" aria-hidden="true">
            {BUDGET.map((b, i) => (
              <span
                key={b.name}
                className={cn("grow-x h-full rounded-[1px]", b.tone)}
                style={{ flex: `${b.amount} 1 0%`, ["--d" as string]: `${i * 120}ms` }}
              />
            ))}
          </div>
          <table className="mt-8 w-full text-left">
            <caption className="sr-only">Where the $125k goes</caption>
            <tbody>
              {BUDGET.map((b) => (
                <tr key={b.name} className="border-t">
                  <th scope="row" className="py-4 pr-4 align-top font-normal">
                    <span className="flex items-center gap-3 font-medium text-foreground">
                      <span className={cn("h-2.5 w-2.5 shrink-0 rounded-[1px]", b.tone)} aria-hidden="true" />
                      {b.name}
                    </span>
                    <span className="mt-1 block pl-[22px] text-sm leading-relaxed text-muted-foreground">{b.note}</span>
                  </th>
                  <td className="py-4 text-right align-top font-display text-[26px] leading-tight tabular-nums">${b.amount}k</td>
                </tr>
              ))}
              <tr className="border-t border-foreground/30">
                <th scope="row" className="pt-5 text-lg font-medium">
                  Total
                </th>
                <td className="pt-5 text-right font-display text-[clamp(34px,3.4vw,46px)] leading-none tabular-nums">${total}k</td>
              </tr>
            </tbody>
          </table>
        </Reveal>

        <Reveal className="mt-12 max-w-3xl leading-relaxed text-muted-foreground">
          We'll also apply for startup cloud credits; Google's program alone offers funded AI startups up to $350k.
          <Ref n={8} /> Whatever they cover goes back into runway.
        </Reveal>

        <Reveal className="mt-16 md:mt-24">
          <h3 className={H3_LARGE}>What it gets us</h3>
          <ul className={cn("mt-8 grid md:grid-cols-2", COLS)}>
            {[
              <>Saekhi Horizon switched on: answers in depth, and a road from any goal, reshaped around each student's week</>,
              <>Re-planning when things move, and a clear &ldquo;this can wait&rdquo; when there's too much</>,
              <>Saekhi on the Play Store, out of private beta</>,
              <>
                Two placement seasons of campus pilots, and the numbers a seed round needs: how many use it every day, how much
                of their week it holds, and how many stay once placements are over
              </>,
            ].map((t, i) => (
              <li key={i} className="flex gap-4 border-t py-5 leading-relaxed">
                <Ring className="mt-[0.55em]" />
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
    <section className="after text-center">
      <div className="container">
        <Reveal>
          <h2 className="mx-auto max-w-[16em] text-[clamp(32px,4.4vw,60px)] leading-[1.06]">
            If this is a problem you'd want to help solve, I'd love to talk.
          </h2>
          <div className="mt-10 flex justify-center">
            <Button href={WRITE} size="lg" arrow>
              hello@saekhi.com
            </Button>
          </div>
          <p className="mt-10 font-display text-[clamp(26px,2.4vw,34px)] italic text-muted-foreground">Abhishek</p>
        </Reveal>
      </div>
    </section>
  );
}
