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
- **The headline:** The personal assistant that turns chaos into a plan. (The same on the home page and the investor note. "Less on your mind" closes the home page.) The `positioning` skill holds the one sentence and the words; this file follows it.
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

1. **Hero: the headline, shown.** The kicker "Android beta - for college students", the headline, one sentence with what Saekhi does, two buttons (**Join the Android beta**, **See how it works**), the pronunciation, a trust strip (15 students every day, free in the beta, works offline, nothing kept without your tap). Beside it, **chaos becomes a plan**: six things arrive from six places (WhatsApp, Gmail, a screenshot, a notice photo, your voice, the portal), each is *Kept* with one tap, flies into the phone and lands in today's plan, sorted by time. Every step of that is Live.
2. **Hand it anything.** The ways in, moving past.
3. **Sound familiar?** The problem in its three parts, as three cards with sources, then the gap: "Planners wait to be filled in. Chatbots wait to be asked. Nobody does the organizing for you."
4. **Catch it. Plan it. Keep up.** Four steps scroll past one phone that stays in view; each step carries Live and Coming items.
5. **One messy day, with Saekhi.** A timeline whose line fills as you scroll: the morning brief, a shortlist screenshot kept, a reminder answered, the interview moving (re-planning, Coming), Study mode, the evening look-back.
6. **Five promises.** A bento grid; the first, "Nothing is kept without your tap", shows the Keep sheet.
7. **Hi, I'm Abhishek.** The owner's note, word for word, signed.
8. **What works today, and what's next.** Live against Coming, and the 15.
9. **Questions.** The seven, in an accordion that opens without JavaScript.
10. **Close.** "Less on your mind. More in it." and the beta.
11. **Footer.** Guide, Privacy, Contact, `hello@saekhi.com`, the sources, "Made in India".

## 5. Design

**How it is built, and why.** On 29 Oct 2026 the owner asked for the site to be built *"the way or method that lovable follow"* and to be *"something cool"*, after the calm, editorial version read as a document rather than a product. So the site follows Lovable's method: plan first, then a design system of tokens, then one section at a time, each checked in a browser; and Lovable's stack: Vite, React, TypeScript, Tailwind, shadcn-style components, lucide icons, Framer Motion. **The website's look is now deliberately louder than the app's**; the app keeps its own quiet rules (`taste`, `glass-and-depth`), which are for the app, not for this page.

- **Style words:** cinematic, midnight, precise, alive, honest. References: Linear (dark, precise), Raycast and Arc (the product's own UI is the hero), Notion Calendar (a calm plan).
- **Colour, all tokens in `website/src/index.css`.** Dark only: midnight ink `#080A12`, warm white text `#F7F4EE`. Saekhi blue `#3451C7` for buttons, lifted to `#7B95FF` for text and glow on dark. **Colour tells the story:** what arrives wears loud colours (coral, amber, green, pink, sky, violet); everything that becomes the plan turns blue and white. The glow is a blue aurora with a coral counter-light, never generic purple.
- **Type.** Inter Tight for headlines, bold and tight; the emotional word in Fraunces italic (the app's serif); Inter for body; IBM Plex Sans inside the drawn phone, so it looks like the app. All self-hosted.
- **The phone.** The hero's phone and two of the step screens are drawn in code in the app's light theme (paper, ink, Saekhi blue), so they can move; the rest are real screenshots.
- **Motion.** Things rise in as they are seen; numbers count up; the hero plays once when it comes into view, with a replay; the day's line fills as you scroll. **Reduced motion shows every finished state at once.**
- **Still refused:** robot, brain or sparkle icons; emoji; stock photos; rangoli borders, diyas, temple clip-art; glass stacked on glass. Blur only on the nav, to keep cheap Android phones smooth.
- **Fast and accessible.** Prerendered HTML, so every page is complete before any script runs. JavaScript about 95 KB compressed on the home page, the motion engine loaded after first paint. Lighthouse (mobile) on 29 Oct 2026: home performance 88-90, investor note 95, guide 99; accessibility, best practices and SEO 100 (the investor note's SEO is low on purpose: it is `noindex`). WCAG AA contrast, one H1 per page, alt text, keyboard focus rings, and "Coming" said in words.

## 6. Copy rules

- Plain words, short sentences, sentence case. Speak to the reader as "you".
- Call Saekhi by name, never "he", "she" or "it". Saekhi is a guide and an assistant, never a servant: no "at your service", no "your wish is my command", no butler.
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
- **Too quiet.** The app's calm rules applied to a landing page made it read like a document.
- **Overclaiming.** "Learns what usually slips", "screenshot read into reminders" marked Coming when it was Live, an IIT placement timeline invented for a picture. Every time shown is from the source; every feature is Live or Coming as the code has it.
- **Guessing pronouns.** Never "he" or "she" for the founder; the name, or the first person.
- **Investor material on the introduction.** saekhi.com is for students; the investor note is sent, never linked.
