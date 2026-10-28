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

The page has two readers at once:
- students and young professionals deciding whether to join the beta;
- early-stage investors deciding whether to take a meeting.

**Everything on the page must be true.** Where a number or fact is unknown, show a clearly marked placeholder like `[TRACTION - to fill]`. Never invent users, quotes, logos or press.

---

## 1. The brand

- **Name:** Saekhi, said "SAY-khee". Put the pronunciation in small type the first time the name appears. It is the founder's nickname; there is no story behind it to tell. Never invent a meaning or an origin for the name.
- **The headline:** The personal assistant that turns chaos into a plan. (The same on the home page and the investor note. "Less on your mind" closes the home page.) The `positioning` skill holds the one sentence and the words; this file follows it.
- **What Saekhi is, said once:** "a personal assistant". Use those words once, near the top (and in the page title and store listing); everywhere else it is just "Saekhi". The name comes first and the category explains it.
- **The assistant is called Saekhi too:** "Ask Saekhi", "Saekhi reminded me". One name for the app and its voice. In the app a reader can keep Saekhi or bring a name of their own, and that is the whole choice: never suggest or show any other name.
- **Logo:** a calligraphic S - one stroke, thin at its ends and full through its bowls - in ink on warm paper (ADR-0144). Use the app's own icon files (`website/favicon.png`, `website/apple-touch-icon.png`, `website/assets/mark.svg`); use it for the favicon and the Open Graph image.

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

The owner's brief for the home page, 28 Oct 2026: *"make the website show what I am what I'm building why and how it will help and genuinely ease users life"*.

1. **Hero: what Saekhi is.** The logo, the kicker "For college students - Android beta", the headline, one sentence with "personal assistant" in it, two buttons (**Join the Android beta**, **Why I'm building it**), the pronunciation, and the real *Things to do* screen with a line caught from a lecture.
2. **Who I am, and why.** "Hi, I'm Abhishek." A short first-person letter: a recent graduate whose college was juggling, now with a 9-to-7 job on top; the problem in its three parts with sources (placement week at IIT Bombay, Cowan, Deloitte); why planners and chat apps don't fix it; and what Saekhi is for. Signed. No invented personal anecdotes: only what the owner has said.
3. **What Saekhi does.** "Catch it. Plan it. Keep up." Four steps (catches, plans, keeps up, then helps you grow), each with Live and Coming items and the real screen beside it.
4. **How it helps.** "One messy day, with Saekhi." A timeline of a real-feeling day: the morning brief, a shortlist screenshot kept and turned into a reminder, a reminder that rings, the interview moving (re-planning, Coming), Study mode, the evening look-back.
5. **Hand it anything.** The eight ways in.
6. **Five promises.**
7. **What works today, and what's next.** The honest ledger, with the 15 daily students.
8. **FAQ.** Can Saekhi do things for me? Is it a chatbot? Is it free? Does it read my messages? Who is it for? Which phones? How do you say Saekhi?
9. **For investors.** 43.3 million students; a link to the note.
10. **Close.** "Less on your mind, starting today." and the beta button.
11. **Footer.** Privacy policy, contact `hello@saekhi.com`, "Made in India".

## 5. Design

- **Calm, warm, editorial.** It must not look like an AI startup or a festival poster:
  - no neon, no glowing orbs, no purple gradients;
  - no robot, brain or sparkle icons;
  - no stacks of glass cards;
  - no rangoli borders, diyas or temple clip-art.
- **Palette:**
  - Light: a warm paper background (around `#FAF8F4`), near-black ink text (around `#1F2328`), quiet greys, and **one** blue only for actions (around `#3451C7`). These are the app's own colours.
  - Dark mode: a warm charcoal background (around `#1A1917`) with the same single accent.
- **Type:** a serif for headlines (Fraunces) and a clean sans for body (IBM Plex Sans), the app's own faces. Generous line height, lines no wider than about 68 characters.
- **Motion:** gentle fade and rise on scroll, and none at all when the visitor has asked for reduced motion.
- **Mobile first:** most visitors arrive on Android phones.
  - Fast: under 100 KB of JavaScript, Lighthouse 95+.
  - Accessible: WCAG AA contrast, real headings, alt text, works with a keyboard; "Coming" is said in words to a screen reader, not only drawn as a ring.

## 6. Copy rules

- Plain words, short sentences, sentence case. Speak to the reader as "you".
- Call Saekhi by name, never "he", "she" or "it". Saekhi is a guide and an assistant, never a servant: no "at your service", no "your wish is my command", no butler.
- **Use verbs Saekhi can back:** plans, reminds, keeps, brings back, quiets, tells you why. Not "does it for you", "handles everything" or "AI assistant": the edge is that Saekhi knows *your* day and what *you* learned, not that it chats.
- **Promise practice, not miracles.** Saekhi *helps* you become smarter, calmer and wiser, a little every day. Never claim it raises IQ, makes you a genius, or guarantees grades. (A brain-training company paid the US FTC $2 million in 2016 for claims like that.) Never claim Saekhi matches a human tutor; Bloom's finding is why the help matters, not what Saekhi delivers.
- No exclamation marks, no emoji, no "revolutionary", "AI-powered", "unlock your potential" or "supercharge".
- Every number has a source link; every unknown is a visible `[placeholder]`.
- No fake testimonials, user counts, investor logos or press quotes.

## 7. Deliverable

- A static site with very little JavaScript, deployable to Cloudflare (`website/` is one, served as a Worker's static assets).
- The beta sign-up goes to `hello@saekhi.com` until there is a form endpoint. Under any form: "We use your email only to send your beta invite."
- Page title: "Saekhi - less on your mind, more in it". Write a meta description too.
- An Open Graph image (the logo on paper) and a favicon.
