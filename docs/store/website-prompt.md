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

**Rebuilt again 1 Nov 2026, in the manner of sarvam.ai, with a waitlist.** The owner: *"Make the website looks like sarvam ai website please redo everything Please be a little creative check internet and make it more like sarvam ai and other websites we use may glass morphism and liquid glass elements also we need an waitlist count so when we are on playstore and app store we can mail our waitlist"*. Before that, the same day: *"website have too much content and theme is also not tha great it looks like complete ai slop"*, *"About 6 sections"*, *"Make it like a website that is representing a new product that resolves problem that people don't have solution to ... Adding more in depth application or use of ai"*. Everything else Saekhi does - the evening that plans around how you are, the widgets, back on track, every question, the full list - is on the guide.

1. **Hero (`Hero.tsx`).** Centred over a cool first light, as sarvam.ai centres its promise over its glow: a fine ornament (Horizon's sun over the line); the student's problem one line at a time between two hairlines (*"Placements next month, and nothing planned?"* and five more, each one Saekhi answers today); the headline **"From where you are to where you're going."** (the owner's favourite line, 1 Nov 2026: "keep it ... Maybe we can use similar version in top section too") - *where you are* on a dotted trail, the line under *where you're going* drawing itself in; under it *"Your AI that turns a goal into a plan, and a plan into progress."* and one plain sentence; *Join the waitlist*, the one button (the owner, 1 Nov 2026: "remove the try it button just keep the join waitlist"); the waitlist count (only from 50).
2. **Try it (`Try.tsx`, `Playground.tsx`).** In place of a 3D sun the owner turned down (*"Something else that will become interacting elements of mobile app"*): four of the app's moments as glass panes you can use - add the CN quiz found in a WhatsApp message to Thursday; tap the mic and "say" *Remind me to call Mum at 7*; answer the 6 pm ring Done or Later; show and grade a card brought back - round the app's Today screen, which changes as you tap. A line from *where you are* to *where you're going* fills with each tap. Nothing tapped is kept, and it says so. Then the ways in slide past as glass chips: *Hand Saekhi anything, from any app*.
3. **See it work (`Showcase.tsx`).** "One assistant for the goal and the day." One framed panel with four tabs, as sarvam.ai shows its products: *Your road* ("The whole road, a step a day."; the goal-to-plan show, `GoalToPlan.tsx`), *Your day* (the diary with the times, the real Things to do screen, a date found in a message, the ring at 18:00; re-planning says Next), *Learn and keep* (the real GCD and LCM card to try, the real Today screen), *Horizon* (Building now, its design playing on a phone, said to be a preview). The first three say Works now.
4. **The gap (`Gap.tsx`).** "Everything you use does one part. Nothing joins them up." The fair table: calendar, chatbot, course app, Saekhi. Every Saekhi tick works today.
5. **How it works (`HowSteps.tsx`).** "Pick a goal. Saekhi does the rest." Three numbered panels in sarvam.ai's manner - the open one wide, the others folded to their number - moving on by themselves until the reader picks one; then "And every day, it…", eight lines.
6. **Inside Saekhi (`Engine.tsx`).** A night-blue panel: "AI where it understands. Maths where it decides." The pipeline to play with (a message, a photo of a notice, something said: read, understand, plan, explain); then three columns - on your phone, Saekhi's engine, by the numbers (83 roadmaps, 1,906 steps with a lesson, 200 reviews before it tunes itself, 0 ads or trackers) - and Saekhi Horizon, Building now.
7. **The note.** Abhishek's note word for word, set as sarvam.ai sets a customer's words: one quiet panel, the opening in the headline face.
8. **Questions**, six, and a link to the rest.
9. **The waitlist (`Join.tsx`, `Waitlist.tsx`).** Under the same first light: *Less on your mind. More in it.* An email, Android or iPhone, and on Android a box for the free beta now. "You're on the list, #N." If the list cannot be reached, the same details go by email - nothing typed is lost. How it is kept: `website/README.md`, *The waitlist*; the privacy page, *The waitlist on this website*.

**Labels and the phone** (30 Oct 2026, still so): every feature says **Works now**, **Building now** (Horizon) or **Next** - since 1 Nov as small chips with a dot. The drawn phone is an Android phone sized in `cqw`; real screens are the app's own 900 px screenshots.

## 5. Design

**How it is built.** The way Lovable builds a site (the owner, 29 Oct 2026): plan first, a design system of tokens, one section at a time checked in a browser, on Vite, React, TypeScript, Tailwind, shadcn-style components, lucide icons and Framer Motion.

**How it looks, since 10 Dec 2026: Plates** (dec-site-plates). The owner called the first pastel site childish - *"mature pastel form the website looks like a kid wanted it but we'd like to show an art pecie"* - and handed over the choice: *"just make user love our project any theme any website type will work ...check reddit"*. So the site wears the app's own paper, and the app's real screens hang on it like prints in a gallery: the home page since 10 Dec 2026, and every other page since stage two redrew it from the same parts the same day.

- **Colour** (`website/src/index.css`): exactly the app's tokens (`crates/core/src/design/paper.rs`), light and dark. Ground `#FAF8F4`, ink `#1F2328`, a white sheet, a sunk paper for fields and the foot, hairlines. No accent colour: the one button is ink. Five muted fills, one per kind of thing in a day - sky a class, mint study, peach exercise, butter personal, rose a deadline - each with a deep partner of its own hue for the word on it (5.75:1 or better). A fill always stands for its kind; it never decorates. No purple, violet, indigo, lavender or magenta.
- **Type:** Bricolage Grotesque for the one sentence a section, at the app's own setting, cut to one 31 KB instance (weights 640-760, no optical-size axis, no italic); IBM Plex Sans for every other word.
- **The plates:** crops of the app's own committed goldens (`website/scripts/plates.py`), light and dark, each on a 4:5 mat of its kind's fill with a short ink rule and a wall label that ends in *Works now* or *Building now*. Two to a row on a wide screen, the second hung lower.
- **The day as ornament:** the decoration is a day - the five fills side by side at the widths of a sample day (the band under each page's head), and on the home page the day strip, five times of one day that the page is told through.
- **The home is the praised mix** (dec-site-mix, 10 Dec 2026): a mix of the most praised site designs of 2026, drawn first and approved (*"Cool update the website"*), then made *"more creative"* on the owner's words: *"list maybe in tiles were we're showing things we can add bg astheticaly draw maybe we can show some or make some tiles transparent and show a bg behind it and when users have scrolled all the way down then we can show a bg that is too a peice of art a scenery or something else"*. So: a sticky day strip; five chapters as bentos (one big tile with a real screen, two small, one window); everything the beta does as a wall of tiles, each as wide as its words, which on a phone swipes sideways a group at a time; whose day as tabs; a waitlist row that ticks only when the list says yes.
- **Painted scenery, the one picture that is not the app** (`website/scripts/scenery.mjs`): one lake between hills at dawn, morning, day, dusk and night, painted from the site's fills and refused by the script if any purple creeps in. Some tiles are **windows** onto it - the scene holds still while the tile moves over it - and every page ends on the same lake on a cheerful morning: people reading, painting, running and talking while a butler crosses the lawn with the day on a tray (the owner: *"Always morning and cheerful something that shows people with Buttler taking care of everything so they can focus on greater things"*). The word *butler* is used only in that painting's alt text, to describe what is painted; Saekhi is never called one. The owner said yes to it on 10 Dec 2026 (*"Painting yes, make it live"*).
- **Depth is paper:** a sheet on the page, a mat, a margin. No shadows, no blur, no glass, no gradients, no drawings; the scenery is a painting behind the paper, never under words without a paper label.
- **Motion:** nothing moves on its own. The day strip's underline follows the chapter in view, a waitlist tick scales in when the list says yes, and a window's picture holds still as the page moves (a fixed picture, not an animation). Nothing waits for a script to be seen. The page scrolls as the browser scrolls it: the wheel's glide (Lenis) asked for a frame sixty times a second and was removed on 10 Dec 2026. Reduced motion and no scripts each get the whole page, finished: the windows are still crops, the example day is in the HTML, and all three whose-day panels show.
- **Still refused:** eyebrow pills, mono capitals, three equal tiles, staggered fade-ups, highlighter, gradient text; robot, brain or sparkle pictures; emoji; stock photos; logos of companies that have not said yes; fake numbers; counts that tick up.
- **The guard:** `website/scripts/look-check.mjs` (at the end of `npm run build`) refuses what the look refuses (the film's colour names, an italic, a blur, white, a raw colour, a purple, a transition on a colour).
- **Measured** (10 Dec 2026, this container, no GPU): see `feat-website` in the memory graph for the numbers before and after the glide went. Check on a real phone after each deploy.

The scroll film that was the home page from 4 to 9 Dec is on hold at `/film`, in its own black, ivory and gold, untouched (dec-site-film-on-hold).

## 6. Copy rules

- Plain words, short sentences, sentence case. Speak to the reader as "you".
- Call Saekhi by name, never "he", "she" or "it". Saekhi is a guide and an assistant, never a servant: no "at your service", no "your wish is my command". Whether the word "butler" is used is the owner's call (`positioning`); since 10 Dec 2026 it appears only in the alt text of the painting the owner asked for, which shows one.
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
- **Glass that sees nothing** (1 Nov 2026). A `view-transition-name` on the nav and a `filter: blur(0)` left by an animation made "backdrop roots", and the glass inside them came out clear. Nothing that holds glass may carry a filter, a mask, an opacity below 1 or a view-transition name.
- **A notebook nobody asked to keep** (30 Oct-1 Nov 2026). Handwriting, tape and highlighter read as a gimmick within two days; the owner asked for "something cool and new", then for sarvam.ai's manner. Charm comes from what the product does on the page, not from costume.
