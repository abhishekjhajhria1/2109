# The website prompt

A prompt for building Saekhi's introduction website with any site builder
(v0, Lovable, Claude). Written 28 Oct 2026 from the owner's answers in
`docs/memory/graph.json` (`dec-royal-education` and the decisions that refine
it, `dec-name-saekhi`, and `dec-site-assistant` for how the site presents
Saekhi). The site that was built from it is `website/`. When a fact below stops
being true, change it here first.

---

Build a one-page website for **Saekhi**, a personal assistant on the phone for
students and young professionals, at `[DOMAIN]` (likely `saekhi.com` or
`saekhi.in`).

The page has one reader: a student or young professional deciding whether to
join the beta. Investors read a separate note at investors.saekhi.com, which
the owner sends and which no page of saekhi.com links to (29 Oct 2026).

**Everything on the page must be true.** Where a number or fact is unknown, show a clearly marked placeholder like `[TRACTION - to fill]`. Never invent users, quotes, logos or press.

---

## 1. The brand

- **Name:** Saekhi, said "SAY-khee". Put the pronunciation in small type the first time the name appears. It is the founder's nickname; there is no story behind it to tell. Never invent a meaning or an origin for the name.
- **The headline:** Your AI that turns a goal into a plan, and a plan into progress. (The same on the home page and the investor note, since 30 Oct 2026, when the owner chose it over "The personal assistant that turns chaos into a plan" - *"Goal → plan → progress"*. "Less on your mind" closes the home page.) The `positioning` skill holds the one sentence and the words; this file follows it.
- **What Saekhi is, said once:** "a personal assistant". Use those words once, near the top (and in the page title and store listing); everywhere else it is just "Saekhi". The name comes first and the category explains it.
- **The assistant is called Saekhi too:** "Ask Saekhi", "Saekhi reminded me". One name for the app and its voice. In the app a reader can keep Saekhi or bring a name of their own, and that is the whole choice: never suggest or show any other name.
- **Logo:** a calligraphic S - one stroke, thin at its ends and full through its bowls - in ink on warm paper (ADR-0144). Use the app's own icon files (`website/public/favicon.png`, `website/public/apple-touch-icon.png`, `website/public/assets/mark.svg`); use it for the favicon and the Open Graph image.

## 2. The story the page tells

The page is a strategic narrative (Andy Raskin's shape): a change in the world,
who wins and who loses from it, the better place the reader can get to, what
Saekhi gives them to get there, and the evidence that it is real. The reader is
the hero; Saekhi is the guide who keeps the house running and tells the truth.
**Never name the fictional butler and AI assistant this idea comes from**,
anywhere public: one name is registered by its owner for assistant software, and
an AI company has already had to rename itself over it; the other is also a
well-known productivity app.

1. **The change.** Everything is in your pocket, and all of it is on your mind: classes, deadlines, money, placements, messages, everything you read and watch. The phone made it reachable and left you to hold it in your head, so things slip.
2. **Help was for the few.** The most capable people never did it alone: royal children had tutors for every subject, ministers have a personal assistant, chief executives have a chief of staff. Most of us have a phone full of apps, and nobody. One-to-one help works (Bloom, 1984: the average tutored student did better than 98% of a class) and has always been too costly for most people.
3. **The better place.** Less on your mind, more in it: calm, organised, and a little smarter and wiser every week.
4. **What Saekhi gives you.** Two jobs and six goals:
   - **Keeps your day:** *Get more done* and *Stay calm*.
   - **Grows your mind:** *Know the world*, *Solve problems*, *Remember what you learn*, *Grow wise*.
5. **The evidence.** What already works in the beta, the numbers, and a note from the founder.

## 3. What Saekhi does (the source of truth for all copy)

Mark every item **Live** (in the beta today) or **Coming** (being built). Show
the whole vision, but **never give a date** for anything that is coming.

**Keeps your day**

- *Get more done* - less time lost to remembering, searching and deciding.
  - Live: a plan for today around your time and what is due; say or type a task and it gets a time; reminders that ring, answered Done or Later from the notification; keep anything from any app in one tap.
  - Coming: the timetable from a photo and assignments from Google Classroom; a spending log; a placements roadmap; home-screen widgets of many kinds.
- *Stay calm* - one thing next, not forty.
  - Live: quiet reminders; Study mode (a quiet phone for a planned block); a morning brief and an evening look-back with one tap for mood; sleep, steps and screen time, each only if turned on.
  - Coming: food, water and movement beside sleep and mood; after a quiet week, one check-in and a smaller plan.

**Grows your mind**

- *Know the world* - a working knowledge of every domain, not just your syllabus.
  - Live: 83 roadmaps for exams, careers and curiosity; a library of 140+ great works, one page each; the Atlas, a map of what you know.
  - Coming: history, the arts, money, speaking, people skills and languages; the app that teaches each thing best (Duolingo, YouTube, podcasts, courses), suggested at the time you usually go.
- *Solve problems* - think clearly when something is hard.
  - Live: a path ordered by what each idea stands on; the patterns behind problems, practised a little at a time.
  - Coming: an AI tutor for speaking practice and mock interviews; study circles with friends, only if wanted.
- *Remember what you learn* - lessons, books and saved things stop slipping away.
  - Live: short recall just before you would forget (FSRS-6); what you kept comes back when today's study touches it; ask your own notes.
  - Coming: stories and recall around what you learn in other apps; what you studied, lent to your own AI app if allowed.
- *Grow wise* - knowing why, from your own record.
  - Live: every suggestion comes with its reason; a weekly look-back.
  - Coming: a daily idea from the great works; a letter each month - who you were, who you are now.

**A second brain.** Keep anything from any app: a share, a selection, the screen (Quick Settings tile or the power button), photos and scans, PDFs, bookmarks, your voice, the browser. Nothing is kept until you tap Keep.

**Who it's for.** College students first: India alone has 43.3 million (AISHE 2021-22, Ministry of Education). Then young professionals, then anyone who wants to keep growing.

**Promises (show these prominently):**
- Nothing is kept without your tap.
- Every signal (sleep, steps, screen time, which apps) is off until you turn it on, and you can turn it off.
- Your second brain lives on your phone and works offline.
- No streaks, no leaderboards, no guilt. Miss a week and nothing is lost.
- Saekhi can always say why, and says plainly when something is out of reach.

## 4. Sections, in this order

The owner's brief for the home page, 28 Oct 2026: *"make the website show what I am what I'm building why and how it will help and genuinely ease users life"*. On 29 Oct 2026: *"don't add investors tab in website that will stay on investors.saekhi.com and the website stay as an introductory website for our project"*, so **no page of saekhi.com links to the investor note**.

**Rebuilt again 30 Oct 2026, around the AI and the road** (the owner: *"add the ai angle more in it and roadmap thing to and how we will help users to complete those roadmap and help user through unorganised life by planning and teaching user through it lets do a complete redo again let's make something that makes investors say I def. Wanna be part of this ... along with the ai on device we will have an ai hosted too for providing users with answers related to users query and redesign roadmap as per users need and routine"*; then *"Goal → plan → progress"*, *"Paper + dark chapters"*). Still paper with dark chapters; the earlier rebuild of the same day (*"Paper, dark chapters"*, *"lets show how mindfull we are"*, *"add that widgets part too"*) is kept inside it. On the page, *monitor* is said as **notices, with your yes**.

1. **Hero (paper).** Opens with the problem in the student's own words - one line at a time above the headline, in italic (*"Placements next month, and nothing planned?"*, *"Starting "from Monday", for the third Monday?"*, and four more, each one Saekhi answers today) - so a student recognises themselves at first glance (the owner, 30 Oct 2026: *"can't this site be made in such a way that users understand and relates to ps in first glance and then understand our project easily"*; they chose *"Problem line above headline"* and *"Yes, 3 steps"*). Then the headline; the lede (pick a goal, the road, today's step around your routine, taught, kept learned); a Coming card for the cloud AI drafting a road from a goal in your own words. The show (`GoalToPlan.tsx`): search the roadmaps for CAT, follow CAT Quant, the road is laid, today's step lands among the day's other things with the core's own reason (*"Integers next: 41 concepts stand on it."*), it rings at 18:00, and Integers is learned - while a student walks the road beside the phone toward the flag. Every screen Live.
1b. **How Saekhi works (paper, `HowSteps.tsx`).** Straight after the hero: "Pick a goal. Saekhi does the rest." Three steps, each with a small drawing of the app: *Tell it your goal* (83 roadmaps; "Soon, just say it: Saekhi Horizon"), *It plans every day around your life*, *It keeps you going until you get there*. The hero's second button goes here.
2. **Why goals slip (paper).** "Goals don't slip for want of a plan. They slip in a messy week." The three problems, the load numbers, then the gap line answered: *Saekhi does all of it, every day, until you get there* - with eight things it does, each working today (catches, plans, lays the road, teaches, reminds, remembers, answers, gets you back), beside the chaos-to-plan show that used to be the hero. It said *Saekhi does the organising for you* until the owner said that line showed too small a scope (30 Oct 2026).
3. **How it thinks (dark).** "An AI on your phone. Horizon in the cloud, when you want it." One wide card, **On your phone** (Works now: text in screenshots and scans, speech, dates and tasks, the day planned, how fast you forget, Ask your notes - which uses no model, so it is listed as something the phone does, not called AI; free, with no account), and right under it **Saekhi Horizon** (Building now) as one block: what it will do and its design playing on a phone. A separate Horizon card above the preview was taken off the same day - the owner: *"These two cards are talking bout same thing"*. The reader's-own-key card was taken off at the owner's word (*"remove the bring your own ai key tile"*); the feature stays in the guide's list. The Horizon block (`CloudPreview.tsx`): a phone playing the design - a goal in the reader's words, a draft road, *Checked against your week*, *Keep this road*, then a step explained another way - said to be a preview, not in the app. Then *The AI understands. The engine decides*, with three reasons in the core's own words.
4. **Your road (paper).** The goal ladder; **Your path**; **It teaches, too** - the real GCD and LCM lesson as the concept sheet lays it out (explanation, *In daily life*, the diagram, *Remember it*) and its first card to try, Again to Easy; 1,906 steps carry a full lesson; *Explained again, your way* is Coming (with your own key, today). **The Atlas** sits in a dark panel, its temperatures being dark-theme colours; the recall chart; why it works.
5. **A day with Saekhi (dark, played as you scroll).** Nine moments of one Thursday beside a pinned phone. Re-planning when one thing moves is marked Coming.
6. **It plans around your life (paper, interactive).** "Your day, planned around how you are." The evening re-planned by the engine's own rules (`src/lib/plan.ts`: a short night keeps 60%, a low evening 80%, the last fortnight before an exam +30%, a rest after four hours on screens, a walk under 2,000 steps by 15:00, a break after fifty minutes), labelled an illustration; then **Careful, by design**.
7. **On your home screen (dark).** The three real widgets, the shortcuts and the two tiles, Live; a calendar widget, Coming.
8. **Back on track (paper).** The routine's record (9 of 15, *Drop Wednesday*); five ways without guilt; **Your voice**: Plain, Warm and Roast.
9. **Yours, and only yours (paper).** The five promises and Under the hood.
10. **Hi, I'm Abhishek; questions; the close (paper).** Twelve questions, with "Is Saekhi AI?" saying both AIs and "What will Saekhi Horizon see?".

**Labels and the phone (30 Oct 2026, the owner: *"instead of coming show what works now and on what we are working (the cloud ai)"*, *"Don't just name the cloud ai as it is please put some thoughts and creativity in it"*, *"Make the phone in website looks a little real ... rn the phone looks like a block with thick boundary"*).** Every feature says **Works now**, **Building now** (Horizon, with a working dot) or **Next**; "Coming" is not used. The drawn phone is an Android phone: a thin black bezel inside a metal rim, keys on the right, a punch-hole camera, glass glare and a layered shadow, all sized as shares of its own width; real screens are the app's own 900 px screenshots under a drawn status bar, and drawn app screens carry the app's own bottom bar (Today, Path, Atlas, You).


Below the first screen each section is drawn only as it comes near (`.lazy-section`, content-visibility), which kept the mobile Lighthouse score at 91 with the longer page.

**On the guide page:** "52 things Saekhi does for you, today."

**Next, not built:** the calendar widget in the app (plan M46), then perhaps a live demo with the real engine in the browser (the owner's call).

## 5. Design

**How it is built, and why.** On 29 Oct 2026 the owner asked for the site to be built *"the way or method that lovable follow"* and to be *"something cool"*: plan first, then a design system of tokens, then one section at a time, each checked in a browser, on Lovable's stack (Vite, React, TypeScript, Tailwind, shadcn-style components, lucide icons, Framer Motion). The same day they asked for it to *match our theme yet cool*: so the site wears **the app's own theme**, and the cool comes from motion and a doodled student, not from a different palette.

- **Colour: the app's tokens** (`app/lib/design/tokens.dart`), in `website/src/index.css`. Warm paper `#FAF8F4`, ink `#1F2328`, one Saekhi blue `#3451C7`; **the app's warm charcoal `#1A1917` when the phone is in dark mode** (it follows the visitor's setting). What arrives in the hero wears the app's warm colours (seen orange, ochre, green, rose); everything that becomes the plan is ink and blue.
- **Type: the app's.** Fraunces for headlines (the emotional word in italic), IBM Plex Sans for everything else. All self-hosted.
- **The S is written by a pen** when a page opens (the mask follows the letter's own line, from `tools/make-logo.cjs`).
- **The student.** A doodle in ink lines: messy hair, a Saekhi-blue hoodie, a backpack by the desk. **No name and no gender**; the page calls the reader "you". The owner chose a doodle with details over a pure stick figure. Drawn in SVG (`Doodle.tsx`, `Scenes.tsx`), so it is a few kilobytes, sharp at any size and themed by tokens: paper fills and ink lines by day, chalk lines on charcoal by night.
- **One scene per section** (the owner chose scenes, plus a walk, over one continuous figure):
  - **Hero:** the student at a desk with six scraps of paper whirling round the head (a WhatsApp bubble, an email, a screenshot, a torn notice, something said, the portal), eyes darting, lines wobbling. Each scrap is *Kept* and flies into the phone; when the last lands, the student leans back, calm, and an ink line draws itself under "plan".
  - **Plans change:** 1 a.m., eyes drooping, a clock racing, a phone with nothing new.
  - **Everywhere:** the head turns after each thing going round it, until the eyes spin.
  - **Too much:** four things juggled fine; a fifth arrives and everything falls (Cowan's "about four").
  - **How it works:** the student peeks at the phone: curious, then reading, then relieved.
  - **A day:** a small student walks down the timeline as the reader scrolls, and stops when they stop.
  - **Close:** asleep at the desk, phone face down, Zs rising.
- **The rules for motion:** every animation acts out one true thing; each plays when it comes into view and can be played again; nothing runs off-screen; only transform and opacity move; the line wobble runs on wide screens only; **reduced motion shows every scene as a still drawing**, and without scripts every page is complete.
- **Still refused:** robot, brain or sparkle icons; emoji; stock photos; rangoli borders, diyas, temple clip-art; glass on content.
- **Feel** (the owner, 29 Oct 2026: *"extremely smooth and fluid ... like a quality product with tons of hours invested"*). Measured, not guessed: frame times while scrolling the whole page on a CPU slowed 2x and 4x, effects switched off one at a time to find what costs.
  - **What cost frames, and what replaced it:**
    - blurred glow layers became plain radial gradients;
    - the frosted nav became a solid one;
    - the film grain and the line-wobble filter on the student are gone;
    - shadows are smaller.
  - **Motion is spent only where it's seen:**
    - loops pause off-screen;
    - every scene plays once and stops on a frame that tells its story;
    - scraps stop drifting once they have flown.
  - **The details:**
    - a mouse wheel glides (Lenis; touch keeps the phone's own scrolling);
    - pages crossfade into each other, with the nav held still (cross-document view transitions), and a page starts loading the moment a finger or click lands on its link (speculation rules, conservative);
    - the nav steps aside while you read and returns when you scroll up, with a progress hairline and a pill under the section you are in;
    - the hero arrives in order, the headline word by word;
    - buttons lean a few pixels towards the mouse and spring back, and sink when pressed;
    - a soft light follows the mouse across a card;
    - questions open and close smoothly where the browser can;
    - everything below the first screen hydrates section by section after the hero (React selective hydration), so the first screen answers a tap sooner.
  - **Result (29 Oct 2026):**
    - laptop with the CPU slowed 2x: slow frames while scrolling fell from about 60% to about 20%;
    - Lighthouse mobile, home page: performance 93-94; accessibility, best practices and SEO 100.
    - The phone figure in this headless, software-drawn browser swings by ten points between identical runs, so it is not claimed. **Check on a real phone after each deploy.**

- **Fast and accessible.** Prerendered HTML; about 100 KB of compressed JavaScript on the home page, the motion engine loaded after first paint. Lighthouse (mobile, 29 Oct 2026, after the work on feel): home performance 93-94, investor note 96; accessibility, best practices and SEO 100 (the investor note's SEO is low on purpose: `noindex`). WCAG AA contrast, one H1 per page, alt text, keyboard focus rings, and "Coming" said in words.

## 6. Copy rules

- Plain words, short sentences, sentence case. Speak to the reader as "you".
- Call Saekhi by name, never "he", "she" or "it". Saekhi is a guide and an assistant, never a servant: no "at your service", no "your wish is my command". Whether the word "butler" is used is the owner's call (`positioning`).
- **Use verbs Saekhi can back:** plans, reminds, keeps, brings back, quiets, tells you why. Not "does it for you", "handles everything" or "AI assistant": the edge is that Saekhi knows *your* day and what *you* learned, not that it chats.
- **Promise practice, not miracles.** Saekhi *helps* you become smarter, calmer and wiser, a little every day. Never claim it raises IQ, makes you a genius, or guarantees grades. (A brain-training company paid the US FTC $2 million in 2016 for claims like that.) Never claim Saekhi matches a human tutor; Bloom's finding is why the help matters, not what Saekhi delivers.
- No exclamation marks, no emoji, no "revolutionary", "AI-powered", "unlock your potential" or "supercharge".
- Every number has a source link; every unknown is a visible `[placeholder]`.
- No fake testimonials, user counts, investor logos or press quotes.

## 7. Deliverable

- `website/`: a Vite project, prerendered at build, published as a Cloudflare Worker's static assets with `worker.js` deciding by host (`website/README.md`).
- The beta sign-up is an email to `hello@saekhi.com` until there is a form endpoint. Under it: "We use your email only to send your beta invite."
- Each page has its own title, description, Open Graph and Twitter tags and a canonical link; the home page carries JSON-LD (Organization and SoftwareApplication); `sitemap.xml` and `robots.txt` leave the investor note out.

## 8. Mistakes not to repeat

Each of these happened on this site before 29 Oct 2026:

- **An essay instead of a page.** Eleven sections and 2,500 words. Students skim and investors give a page two minutes: one idea per section, the long words folded away.
- **A headline with no picture.** The page said "turns chaos into a plan" and showed nothing of the kind. The hero now *is* the headline.
- **Too quiet, then too foreign.** The app's calm rules on a landing page read like a document; the dark "midnight" fix that followed did not look like Saekhi. The answer was the app's own theme, made alive with motion and the student.
- **Overclaiming.** "Learns what usually slips", "screenshot read into reminders" marked Coming when it was Live, an IIT placement timeline invented for a picture. Every time shown is from the source; every feature is Live or Coming as the code has it.
- **Guessing pronouns.** Never "he" or "she" for the founder; the name, or the first person.
- **Investor material on the introduction.** saekhi.com is for students; the investor note is sent, never linked.
