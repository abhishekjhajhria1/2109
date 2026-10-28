# The website prompt

A prompt for building Saekhi's introduction website with any site builder
(v0, Lovable, Claude). Written 28 Oct 2026 from the owner's answers in
`docs/memory/graph.json` (`dec-royal-education` and the decisions that refine
it, and `dec-name-saekhi`). When a fact below stops being true, change it here
first.

---

Build a one-page website for **Saekhi**, a phone app for college students, at `[DOMAIN]` (likely `saekhi.com` or `saekhi.in`).

The page has two readers at once:
- students deciding whether to join the beta;
- early-stage investors deciding whether to take a meeting.

**Everything on the page must be true.** Where a number or fact is unknown, show a clearly marked placeholder like `[TRACTION - to fill]`. Never invent users, quotes, logos or press.

---

## 1. The brand

- **Name:** Saekhi, said "SAY-khee". Put the pronunciation in small type the first time the name appears.
- **The story:** Saekhi is the founder's own nickname. The app carries a person's name because it is meant to feel like a person: someone who knows your day and wants you to grow. `[STORY - the founder decides whether the site says whose nickname it is; if not, leave this out.]` Never invent a meaning or an origin for the name.
- **One line:** A friend for your day, and a tutor for your life.
- **The assistant is called Saekhi too:** "Ask Saekhi", "Saekhi reminded me". One name for the app and its voice.
- **Logo:** a calligraphic S - one stroke, thin at its ends and full through its bowls - in ink on warm paper (ADR-0144). Use the app's own icon files (`site/favicon.png`, `site/apple-touch-icon.png`, `extension/icons/128.png`) or leave an SVG slot for it; use it for the favicon and the Open Graph image.

## 2. What Saekhi is (the source of truth for all copy)

**The motto.** Saekhi helps you grow a little smarter and wiser every day. Six things, each with what Saekhi actually does for it:

1. **Know the world.** A working knowledge of every domain, not just your syllabus: history and world affairs, science and how things work, books and ideas, the arts, money and careers. *How:* one short idea a day from a library of 140+ great works and 50+ learning roadmaps, picked from what you care about, and Saekhi mentions other fields now and then so your world keeps widening.
2. **Solve problems.** Think clearly when something is hard. *How:* the patterns behind problems (reasoning, maths, the classic problem types), practised a little at a time, and Saekhi points out when a new problem looks like one you've solved before.
3. **Stay calm.** Clear-headed under exams, deadlines and a phone that never stops. *How:* a day that plans itself, quiet reminders instead of a flood, Study mode that makes the phone quiet for a block you planned, and a gentle eye on sleep, movement and mood if you turn those on.
4. **Remember what you learn.** The lessons, the books you read and the things you saved stop slipping away. *How:* everything you keep turns into short recall at the moment you're about to forget it (spaced repetition), and things you saved come back when they matter.
5. **Get more done.** Less time lost to remembering, searching and deciding. *How:* classes, assignments, reminders and notes in one place; Saekhi sends you to the right app for each thing at the time you usually go.
6. **Grow wise.** Over months, knowing what matters and judging well. *How:* a look back each evening and each week, and a letter each month: who you were, who you are now, in plain words from your own record.

**Who it's for.** College students first: India alone has 43 million (AISHE 2021-22, Ministry of Education). Then young professionals, then anyone who wants to keep growing.

**How it works: two halves, equal partners.**
1. **It runs your day.**
   - Classes and assignments: from a photo of the timetable, typed or said once, or from Google Classroom.
   - Placement prep, a quick spending log, sleep, food and water, movement, mood.
   - Reminders are quiet: home-screen widgets, silent notifications, and sound only for what truly matters.
2. **It grows the person.**
   - Knowledge: history and world affairs; books, ideas and the arts; money and careers.
   - Skills: problem solving, speaking and writing, people skills, body and hands.
   - Languages.
   - You pick what to learn. Saekhi mentions other things now and then.

**It finds you the best tutors instead of replacing them.**
- Saekhi sends you to the app that teaches each thing best (Duolingo, YouTube, podcasts, Coursera) at the moment you are most likely to go.
- It learns what you did there.
- It adds what those apps don't: stories, context, and spaced recall so it stays.

**A second brain.** Keep anything from any app (a share, a screenshot, a PDF, a selected sentence), and it comes back when it matters.

**Growth you can see, never a score.**
- A map of what you know.
- Plain facts from your own record ("38 hours of French, 6 books").
- The monthly letter.

**Promises (show these prominently):**
- Nothing is kept without your tap.
- Every signal (sleep, steps, screen time, which apps) is off until you turn it on, and you can turn it off.
- Your second brain runs on your phone and works offline.
- No streaks, no leaderboards, no guilt. Miss a week and nothing is lost.
- If Saekhi can't do something, it says so.

**Status (label every feature "Live" or "Coming"):**
- **Live**, in the Android test build:
  - keep from any app, notes, PDFs and bookmark imports;
  - reminders that ring and answer Done or Later;
  - a daily plan with spaced recall;
  - a morning brief and an evening look-back;
  - opt-in sleep, steps and screen time;
  - Study mode (a quiet phone for a planned block);
  - Ask your own notes;
  - a weekly look back;
  - the map of what you know;
  - a browser extension.
- **Coming:**
  - the timetable from a photo;
  - tutor apps and connectors;
  - more widgets;
  - the AI tutor (voice practice, mock interviews);
  - stories around what you learn elsewhere;
  - the monthly letter;
  - study circles;
  - iPhone.

## 3. Sections, in this order

1. **Hero.**
   - The logo, "Saekhi" with its pronunciation, the one line, and the sub-line "Know more. Think clearly. Stay calm. Remember what you learn."
   - Two buttons: **Join the Android beta** (an email field) and **For investors** (scrolls to section 9).
   - Beside it, a simple phone frame showing Saekhi's Today screen with real-looking text:
     > Good evening. Maths at 9 tomorrow, room 204.
     > 3 cards from the book you finished, before they fade.
     > Today's idea: why Rome fell, in 3 minutes.
   - No stock photos of people.
2. **The problem.** You read, watch and study a lot, and most of it is gone in a week. The rest sits in tabs you'll never open. Exams, deadlines and a phone that never stops make it hard to stay calm, let alone grow. Give three facts with small source links:
   - Without review, memory of something new drops steeply within the first day (Ebbinghaus's forgetting curve, replicated by Murre & Dros, *PLOS ONE*, 2015).
   - 52% of people who sign up for an online course never start it (Reich & Ruipérez-Valiente, *Science*, 2019).
   - Close to half of people turn off an app's notifications at 2-5 a week (Localytics survey).
3. **What you become.** The six parts of the motto as six calm tiles: *Know the world*, *Solve problems*, *Stay calm*, *Remember*, *Get more done*, *Grow wise*. Each has one line on what it means and one line on how Saekhi does it, with "Coming" on anything not live yet.
4. **How it works.** Three columns: *Runs your day* / *Finds your tutors* / *Grows the person*, each with 3-4 short lines and a small line illustration.
5. **A day with Saekhi.** A vertical timeline: 7:30 the brief, 9:00 class reminder, 13:00 a silent nudge to eat, 18:00 "your podcast is 12 min from the end", 21:00 French at your usual time, 23:00 the look-back and one-tap mood. Show how quiet it is.
6. **Works with what you already use.** Saekhi doesn't replace your apps; it gets you to them and makes what you learn stick. Show a calm row of *categories* (language apps, video, podcasts, courses, fitness, calendar), not other companies' logos, labelled "Coming" where they are.
7. **Trust.** The five promises, set large, each with one plain sentence.
8. **Growth you can see.** A calm illustration of the map of what you know, three plain facts, and a short excerpt of the monthly letter signed "Saekhi".
9. **For investors.**
   - **Market:** 43.3 million students in Indian higher education (AISHE 2021-22), then young professionals, then everyone.
   - **Why now:** phones now run AI on the device. Students already juggle ten learning apps and nobody joins them up.
   - **The moat:**
     - a learner model that runs on the phone and knows what each person is about to forget;
     - a personal record that can explain every suggestion it makes;
     - one core shared by Android, iPhone and the browser;
     - privacy as the product.
   - **Business model:** free now; paid cloud AI and sync later (mark as "to be decided").
   - **Traction:** `[placeholders]`.
   - **Team:** `[placeholders]`.
   - **The ask and contact:** `[placeholders]`.
10. **FAQ.**
    - Is it free?
    - Does it read my messages? (No.)
    - iPhone?
    - How do you say Saekhi?
    - Does it replace Duolingo? (No, it gets you there and makes it stick.)
11. **Footer.** Privacy policy, contact `[email]`, "Made in India".

## 4. Design

- **Calm, warm, editorial.** It must not look like an AI startup or a festival poster:
  - no neon, no glowing orbs, no purple gradients;
  - no robot, brain or sparkle icons;
  - no stacks of glass cards;
  - no rangoli borders, diyas or temple clip-art.
- **Palette:**
  - Light: a warm paper background (around `#FAF8F4`), near-black ink text (around `#1F2328`), quiet greys, and **one** blue only for actions (around `#3451C7`). These are the app's own colours.
  - Dark mode: a warm charcoal background (around `#1A1917`) with the same single accent.
- **Type:** a serif for headlines (Fraunces or Source Serif) and a clean sans for body (Inter). Generous line height, lines no wider than about 68 characters.
- **Illustrations:** thin single-weight line drawings.
- **Motion:** gentle fade and rise on scroll, and none at all when the visitor has asked for reduced motion.
- **Mobile first:** most visitors arrive on Android phones.
  - Fast: under 100 KB of JavaScript, Lighthouse 95+.
  - Accessible: WCAG AA contrast, real headings, alt text, works with a keyboard.

## 5. Copy rules

- Plain words, short sentences, sentence case. Speak to the student as "you".
- Call Saekhi by name, never "he", "she" or "it". Saekhi is a friend and tutor, never a servant: no "at your service", no "your wish is my command".
- **Promise practice, not miracles.** Saekhi *helps* you become smarter, calmer and wiser, a little every day. Never claim it raises IQ, makes you a genius, or guarantees grades. (A brain-training company paid the US FTC $2 million in 2016 for claims like that.)
- No exclamation marks, no emoji, no "revolutionary", "AI-powered", "unlock your potential" or "supercharge".
- Every number has a source link; every unknown is a visible `[placeholder]`.
- No fake testimonials, user counts, investor logos or press quotes.

## 6. Deliverable

- A static site: one `index.html` with inline CSS and very little JavaScript (or Astro, if preferred), deployable to Cloudflare Pages.
- The beta form posts to `[FORM_ENDPOINT]`. Under the form: "We use your email only to send your beta invite."
- Page title: "Saekhi - grow smarter and wiser every day". Write a meta description too.
- An Open Graph image (the logo plus the one line) and a favicon.
