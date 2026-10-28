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

- **Name:** Saekhi, said `[PRONUNCIATION - to confirm, likely "SAKH-ee"]`. Put the pronunciation in small type the first time the name appears.
- **The story:** the name comes from *sakhī* (सखी), the Hindi and Sanskrit word for a close female friend and confidante: the one who knows your heart, keeps your secrets and tells you the truth. In Kalidasa's *Shakuntala*, Anasuya and Priyamvada are Shakuntala's *sakhīs*.
  - The same sound carries two more meanings. Kabir's couplets are called *sākhī*, from the Sanskrit for "witness". In the Sikh tradition, a *sakhi* is a story with a lesson.
  - So Saekhi is a friend who keeps an honest record of your growth and tells you stories around what you learn.
  - Tell this in two or three sentences. Don't over-explain.
- **One line:** A friend for your day, and a tutor for your life.
- **The assistant is called Saekhi too:** "Ask Saekhi", "Saekhi reminded me". One name for the app and its voice.
- **Logo:** `[LOGO - to be designed]`. Leave an SVG slot, and use it for the favicon and the Open Graph image. The old samurai-helmet mark belonged to the previous name.

## 2. What Saekhi is (the source of truth for all copy)

**The idea.** Royal families have always raised their children the same way: private tutors, a fixed daily rhythm, many languages, every domain, many skills. Saekhi gives that education to everyone. It starts with India's 43 million college students (AISHE 2021-22, Ministry of Education), then young professionals, then anyone.

**Two halves, equal partners.**
1. **It runs your day.**
   - Classes and assignments: from a photo of the timetable, typed or said once, or from Google Classroom.
   - Placement prep, a quick spending log, sleep, food and water, movement, mood.
   - Reminders are quiet: home-screen widgets, silent notifications, and sound only for what truly matters.
2. **It grows the person.**
   - Knowledge: history and world affairs; books, ideas and the arts; money and careers.
   - Skills: speaking and writing, people skills, body and hands.
   - Languages.
   - You pick what to learn. Saekhi mentions other things now and then.

**It finds you the best tutors instead of replacing them.**
- Saekhi sends you to the app that teaches each thing best (Duolingo, YouTube, podcasts, Coursera) at the moment you are most likely to go.
- It learns what you did there.
- It adds what those apps don't: stories, context, and spaced recall so it stays.
- It also has its own library: 140+ great works, one page each; 50+ learning roadmaps; and spaced repetition (FSRS-6).

**A second brain.** Keep anything from any app (a share, a screenshot, a PDF, a selected sentence), and it comes back when it matters.

**Growth you can see, never a score.**
- A map of what you know.
- Plain facts from your own record ("38 hours of French, 6 books").
- A letter from Saekhi each month: who you were, who you are now.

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
   - The logo slot, "Saekhi" with its pronunciation, the one line, and the sub-line "Run your day. Become someone. Both at once."
   - Two buttons: **Join the Android beta** (an email field) and **For investors** (scrolls to section 9).
   - Beside it, a simple phone frame showing Saekhi's Today screen with real-looking text:
     > Good evening. Maths at 9 tomorrow, room 204.
     > 10 minutes of French before bed? You usually go at 9.
     > Today's idea: why Rome fell, in 3 minutes.
   - No stock photos of people.
2. **The problem.** College is when you could become anyone, and the phone eats the time. Give three facts with small source links:
   - 52% of people who sign up for an online course never start it (Reich & Ruipérez-Valiente, *Science*, 2019).
   - Close to half of people turn off an app's notifications at 2-5 a week (Localytics survey).
   - Saving things feels like learning, but isn't.
3. **The name.** The *sakhī* story in three sentences, with सखी set large and quiet beside it. Then one line on the idea: "The education royal families give their children, for everyone."
4. **How it works.** Three columns: *Runs your day* / *Finds your tutors* / *Grows the person*, each with 3-4 short lines and a small line illustration.
5. **A day with Saekhi.** A vertical timeline: 7:30 the brief, 9:00 class reminder, 13:00 a silent nudge to eat, 18:00 "your podcast is 12 min from the end", 21:00 French at your usual time, 23:00 the look-back and one-tap mood. Show how quiet it is.
6. **Works with what you already use.** Saekhi doesn't replace your apps; it gets you to them and makes what you learn stick. Show a calm row of *categories* (language apps, video, podcasts, courses, fitness, calendar), not other companies' logos, labelled "Coming" where they are.
7. **Trust.** The five promises, set large, each with one plain sentence.
8. **Growth you can see.** A calm illustration of the map of what you know, three plain facts, and a short excerpt of the monthly letter signed "Saekhi".
9. **For investors.**
   - **Market:** 43.3 million students in Indian higher education (AISHE 2021-22), then young professionals, then everyone.
   - **Why now:** phones now run AI on the device. Students already juggle ten learning apps and nobody joins them up.
   - **The moat:**
     - a learner model that runs on the phone;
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
    - How do you say Saekhi, and what does it mean?
    - Does it replace Duolingo? (No, it gets you there and makes it stick.)
11. **Footer.** Privacy policy, contact `[email]`, "Made in India".

## 4. Design

- **Calm, warm, editorial.** It must not look like an AI startup or a festival poster:
  - no neon, no glowing orbs, no purple gradients;
  - no robot or sparkle icons;
  - no stacks of glass cards;
  - no rangoli borders, diyas or temple clip-art.
- **Palette:**
  - Light: a warm paper background (around `#F7F3EC`), near-black ink text, quiet greys, and **one** blue only for actions (around `#2F5BD3`).
  - Dark mode: a warm charcoal background with the same single accent.
- **Type:** a serif for headlines (Fraunces or Source Serif) and a clean sans for body (Inter). Generous line height, lines no wider than about 68 characters. The Devanagari सखी may appear once, large, in a light Devanagari serif such as Noto Serif Devanagari.
- **Illustrations:** thin single-weight line drawings.
- **Motion:** gentle fade and rise on scroll, and none at all when the visitor has asked for reduced motion.
- **Mobile first:** most visitors arrive on Android phones.
  - Fast: under 100 KB of JavaScript, Lighthouse 95+.
  - Accessible: WCAG AA contrast, real headings, alt text, works with a keyboard.

## 5. Copy rules

- Plain words, short sentences, sentence case. Speak to the student as "you".
- Call Saekhi by name. She is a brilliant friend and tutor, never a servant: no "at your service", no "your wish is my command".
- No exclamation marks, no emoji, no "revolutionary", "AI-powered", "unlock your potential" or "supercharge".
- Every number has a source link; every unknown is a visible `[placeholder]`.
- No fake testimonials, user counts, investor logos or press quotes.

## 6. Deliverable

- A static site: one `index.html` with inline CSS and very little JavaScript (or Astro, if preferred), deployable to Cloudflare Pages.
- The beta form posts to `[FORM_ENDPOINT]`. Under the form: "We use your email only to send your beta invite."
- Page title: "Saekhi - a friend for your day, a tutor for your life". Write a meta description too.
- An Open Graph image (the logo plus the one line) and a favicon.
