import { Nav } from "@/components/site/Nav";
import { Footer, type Source } from "@/components/site/Footer";
import { DayBand } from "@/components/site/Page";
import { Phone } from "@/components/site/Phone";
import { Plate } from "@/components/site/Plate";
import { PlanScreen } from "@/components/site/Screens";
import { Ref, SectionHead } from "@/components/site/Section";
import { Status } from "@/components/ui/badge";
import { SHOW_FROM, useWaitlistCount } from "@/lib/waitlist";
import "./investors.css";

/*
 * The note for investors, served only at investors.saekhi.com and never
 * linked from saekhi.com (the owner, 29 Oct 2026). Every claim follows the
 * `investor-pitch` and `positioning` skills.
 *
 * Since 4 Dec 2026 it states no count of users and no ask - no amount, no
 * budget, no round section - and investors write in (the owner: "remove
 * numbers and just show how many people have given email for waitlist", then
 * "Remove the ask let investors contact us"). Its one count of people is the
 * live waitlist, shown from 100 (useShownCount below). The raise itself is
 * still $125k (dec-raise-125k); only the note stops saying it.
 *
 * Since 10 Dec 2026 it wears Plates (dec-site-plates), from the shared parts
 * in index.css: a page head in type over the day's band, then sections under
 * hairlines. The problem, the money and the hires are ledgers (rows between
 * hairlines), why now and the advisers are questions and answers in two
 * columns, the map is a white sheet, and three of the app's screens hang as
 * plates, each label ending in its status. Nothing waits for a script to be
 * seen; only the waitlist count arrives after load, because it is read then.
 * Its own head (not Page) because the bar and the foot here are the note's:
 * on investors.saekhi.com "/" is the note itself, so the foot's links go to
 * https://saekhi.com. The words are the founder's; the only ones changed with
 * the look made a claim true (what can wait, the timetable from a photo and
 * the calendar widget are built, so they moved from Next to Works now).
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
  { id: "s8", text: "All India Survey on Higher Education 2021-22, Ministry of Education, Government of India.", href: "https://education.gov.in/sites/upload_files/mhrd/files/statistics-new/AISHE%20Book_2021-22_4.pdf", site: "education.gov.in" },
];

const LINKS = [
  { href: "#problem", label: "Problem" },
  { href: "#product", label: "Product" },
  { href: "#team", label: "Team" },
];

/** Body copy under a section's head. */
const BODY = "text-[clamp(16px,1.3vw,18px)] leading-[1.6] text-muted-foreground";

export default function Investors() {
  return (
    <>
      <Nav links={LINKS} cta={{ href: WRITE, label: "Write to me" }} />
      <main id="main" className="note">
        <Opening />
        <Problem />
        <Gap />
        <Product />
        <UsersNow />
        <WhyNow />
        <Money />
        <Team />
        <Close />
      </main>
      <Footer sources={SOURCES} base="https://saekhi.com" />
    </>
  );
}

/**
 * The live waitlist count, or null below SHOW_FROM (100) or while it can't be
 * read. Since 4 Dec 2026 it is the note's one count of people (the owner:
 * "remove numbers and just show how many people have given email for
 * waitlist"); the note states no ask, so investors write in.
 */
function useShownCount() {
  const n = useWaitlistCount();
  return n !== null && n >= SHOW_FROM ? n : null;
}

const count = (n: number) => n.toLocaleString("en-US");

function Opening() {
  const waiting = useShownCount();
  // The waitlist's figure arrives after the page has loaded, when the count
  // is read; the others are in the prerendered HTML. It joins at the end, so
  // the figures already shown keep their place, and from 820px the three
  // stand in one row (investors.css).
  const figures = [
    { key: "students", value: "43.3M", text: <>students in Indian higher education<Ref n={8} /></> },
    { key: "cost", value: "33¢", text: <>our estimate of the AI cost for one active student, for a month<Ref n={7} /></> },
    ...(waiting !== null ? [{ key: "waitlist", value: count(waiting), text: <>people have joined the waitlist</> }] : []),
  ];
  return (
    <section className="page-head note-head" aria-labelledby="note-title">
      <div className="container">
        <div>
          <p className="kick">A note for investors &middot; Pre-seed</p>
          <h1 id="note-title">Your AI that turns a goal into a plan, and a plan into&nbsp;progress.</h1>
          <p className="lede">
            I'm Abhishek. Saekhi is for college students: it turns a goal into a road, fits each day's step around everything
            else their week throws at them, teaches it and keeps it learned. It catches what comes at them from everywhere and
            keeps up when things change.
          </p>
          <div className="acts">
            <a className="btn" href={WRITE}>
              Write to me <span aria-hidden="true">&rarr;</span>
            </a>
            <a className="btn line" href="#problem">
              Read the note
            </a>
          </div>
        </div>
        <DayBand className="max-w-[560px]" />
        <dl className="qa note-figures">
          {figures.map((f) => (
            <div key={f.key}>
              <dt>{f.value}</dt>
              <dd>{f.text}</dd>
            </div>
          ))}
        </dl>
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
    <section id="problem" className="after" aria-labelledby="problem-title">
      <div className="container">
        <SectionHead id="problem-title" title="A student's week doesn't go to plan." />
        <ol className="ledger">
          {parts.map((p) => (
            <li key={p.title}>
              <h3>{p.title}</h3>
              <p>{p.body}</p>
            </li>
          ))}
        </ol>
        <p className="mt-12 max-w-[36em] text-[clamp(20px,1.8vw,25px)] font-medium leading-[1.4] md:mt-16">
          Every planner assumes you already have your life together: you type everything in, plan ahead and keep it up to date.
          When the week is chaos, the planner is wrong by Wednesday and you stop opening it.
        </p>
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
    <section className="after" aria-labelledby="gap-title">
      <div className="container grid gap-14 lg:grid-cols-2 lg:items-center lg:gap-20">
        <div>
          <SectionHead id="gap-title" title={<>Chatbots wait to be asked. Planners wait to be filled&nbsp;in.</>} />
          <div className={`mt-6 space-y-4 ${BODY}`}>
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
          </div>
        </div>

        {/* The map: a white sheet with a hairline cross. Each tool that waits
            is a hollow square; Saekhi, the one that keeps up, a filled one in
            the study fill's deep tone. */}
        <figure>
          <div className="note-map">
            <div aria-hidden="true" className="absolute inset-x-0 top-1/2 border-t" />
            <div aria-hidden="true" className="absolute inset-y-0 left-1/2 border-l" />
            <span className="axis left-3 top-3">&uarr; Knows your week</span>
            <span className="axis bottom-10 left-3">&darr; Generic</span>
            <span className="axis bottom-3 left-3">&larr; Waits for you</span>
            <span className="axis bottom-3 right-3 text-right">Keeps up on its own &rarr;</span>
            <ul>
              {MAP.map((m) => (
                <li
                  key={m.name}
                  className="absolute flex -translate-x-1/2 -translate-y-1 flex-col items-center gap-2 whitespace-nowrap text-center"
                  style={{ left: `${m.x}%`, top: `${m.y}%` }}
                >
                  <i aria-hidden="true" className={m.us ? "spot us" : "spot"} />
                  <span className="flex flex-col items-center gap-1 bg-surface px-1.5 pb-0.5">
                    <b className={m.us ? "text-[13.5px] font-semibold leading-none sm:text-[15px]" : "text-[13.5px] font-medium leading-none sm:text-[15px]"}>
                      {m.name}
                      {m.ref && <Ref n={m.ref} />}
                    </b>
                    <span className={m.us ? "hidden text-xs leading-tight text-foreground sm:block" : "hidden text-xs leading-tight text-faint sm:block"}>
                      {m.note}
                    </span>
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
      </div>
    </section>
  );
}

function Product() {
  const verbs = [
    {
      title: "Catches it.",
      body: "Share, select or screenshot anything in any app, scan a page, or just say it. Saekhi finds the dates and times on its own, and “remind me to call Mum at 6” becomes a task with a time. A photo of the timetable becomes their week.",
    },
    {
      title: "Plans it.",
      body: "A plan for today built around what's due: one thing next instead of forty, and reminders that ring and can be answered Done or Later straight from the notification. When there's too much, it says what can wait, and a calendar widget keeps the day on the home screen.",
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
  return (
    <section id="product" className="after" aria-labelledby="product-title">
      <div className="container">
        <SectionHead id="product-title" title="Catch it. Plan it. Keep up." />
        {/* One ledger: what works now, then what is being built and what comes next. */}
        <ul className="ledger">
          {verbs.map((v) => (
            <li key={v.title}>
              <h3>
                {v.title}
                <Status />
              </h3>
              <p>{v.body}</p>
            </li>
          ))}
          <li>
            <h3>
              Saekhi Horizon
              <Status state="building" />
            </h3>
            <p>
              Our cloud AI, off until a student turns it on: answers in depth, a road from any goal in their own words, reshaped
              around their week. Saekhi's engine checks every draft against the week before it is kept.
            </p>
          </li>
          <li>
            <h3>
              Re-planning
              <Status state="next" />
            </h3>
            <p>Re-planning the whole day when one thing moves.</p>
          </li>
        </ul>

        <div className="wall">
          <Plate name="todo" on="rose" head="Caught and planned." alt="Things to do: Hand in the essay, due today at 7 pm; a line from a lecture planned for 7:05 pm.">
            The essay due at 7, and a line from a lecture to come back to at 7:05. <Status end />
          </Plate>
          <Plate
            on="sky"
            className="note-drawn"
            head="Planned around the day."
            drawn={
              <Phone className="w-[max(46%,236px)]">
                <PlanScreen />
              </Phone>
            }
          >
            A morning brief at the time they chose, and the day in order. Drawn in the app's own style. <Status end />
          </Plate>
          <Plate name="review" on="mint" head="Back before it fades." alt="A review card with its answer and four grades, each showing when the card comes back.">
            What they learned returns just before they'd forget it. <Status end />
          </Plate>
        </div>
      </div>
    </section>
  );
}

function UsersNow() {
  const waiting = useShownCount();
  return (
    <section className="after" aria-labelledby="users-title">
      <div className={waiting !== null ? "container grid gap-12 lg:grid-cols-[auto_1fr] lg:gap-24" : "container"}>
        {/* Arrives after load, when the count is read: there is no number to prerender. */}
        {waiting !== null && (
          <div>
            <p className="font-display text-[clamp(88px,11vw,160px)] leading-[0.9] tabular-nums">{count(waiting)}</p>
            <p className="mt-5 flex items-center gap-3 text-muted-foreground">
              <i aria-hidden="true" className="inline-block h-[7px] w-[7px] rounded-[1.5px] bg-pastel-mint-ink" />
              on the waitlist
            </p>
          </div>
        )}
        <div>
          <SectionHead id="users-title" title="Students, every day." />
          <div className={`mt-6 max-w-2xl space-y-4 ${BODY}`}>
            <p>
              Students open Saekhi every day in a private Android beta. Back in September, I described Saekhi by its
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
          </div>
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
        <SectionHead id="now-title" title="This couldn't have worked two years ago." />
        <dl className="qa">
          {reasons.map(({ title, body }) => (
            <div key={title}>
              <dt>{title}</dt>
              <dd>{body}</dd>
            </div>
          ))}
        </dl>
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
        <SectionHead id="money-title" title="Free where it costs us nothing." />
        <ol className="ledger">
          {steps.map(({ title, body }) => (
            <li key={title}>
              <h3>{title}</h3>
              <p>{body}</p>
            </li>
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
        <SectionHead id="team-title" title="Built by someone who lived it." />
        <div className="mt-14 max-w-3xl border-t pt-8">
          <div className="flex items-center gap-4">
            <span aria-hidden="true" className="grid h-14 w-14 shrink-0 place-items-center rounded-full border bg-surface font-display text-xl">
              AJ
            </span>
            <div>
              <h3 className="text-[clamp(26px,2.4vw,32px)] leading-[1.1]">Abhishek Jhajhria</h3>
              <p className="mt-1 text-muted-foreground">Founder</p>
            </div>
          </div>
          <div className={`mt-6 space-y-4 ${BODY}`}>
            <p>
              I'm a recent graduate, and I've lived this: classes, deadlines and exam prep all at once, and now a 9-to-7 job on
              top. I built Saekhi myself on nights and weekends, using AI tools to work at the pace of a small team: a Rust core,
              the Android app and a browser extension. Recently I shipped the assistant, reminders you answer
              from the notification, tasks from what you say, and keeping anything from any app.
            </p>
            <p className="text-foreground">
              I go full time the day this round closes. We'll work remotely, with no office, so the money goes into the product.
            </p>
          </div>
        </div>

        <dl className="qa">
          {[
            ["Manoj Nehra", "Advisor. IIT Kharagpur graduate."],
            ["Sonu Nimiwal", "Advisor. IIT Kharagpur graduate, assistant professor."],
          ].map(([name, role]) => (
            <div key={name}>
              <dt>{name}</dt>
              <dd>{role}</dd>
            </div>
          ))}
        </dl>

        <p className="kick mt-16 md:mt-24">The gaps I can't fill alone: the first hire, and the three after it</p>
        <ol className="ledger">
          {hires.map(([who, why]) => (
            <li key={who}>
              <span>{who}</span>
              <p>{why}</p>
            </li>
          ))}
        </ol>
      </div>
    </section>
  );
}

function Close() {
  return (
    <section className="join" aria-labelledby="close-title">
      <div className="container">
        <h2 id="close-title" className="note-close">
          If this is a problem you'd want to help solve, I'd love to talk.
        </h2>
        <div className="mt-10">
          <a className="btn" href={WRITE}>
            hello@saekhi.com <span aria-hidden="true">&rarr;</span>
          </a>
        </div>
        <p className="mt-10 font-display text-[clamp(28px,2.6vw,36px)] leading-none text-muted-foreground">Abhishek</p>
      </div>
    </section>
  );
}
