---
name: landing-page
description: How saekhi.com's home page is structured and judged so that a visitor understands Saekhi in five seconds and an investor leaves convinced - the hero that carries the whole message and a call to action, the live demo of the real engine as the product shot, honest proof only, one job per section and nothing said twice, the order of the story, the polish that reads as credibility, and the checks before calling it done. Researched 1 Dec 2026 from award-listed and admired product sites (Linear, Granola, Raycast, Superhuman, Tiimo), landing-page roasts, and what early-stage investors say they look for. Use whenever adding, removing, reordering or rewriting a section of website/index.html, or when asked to make the site clearer, more convincing, more professional, or to impress investors.
---

# The home page

The owner's bar (1 Dec 2026): *"VCs must be flabbergasted when they visit
website for our users."* The page is for users; investors judge it as users
do, and then ask one more question - *is this as far along as the deck says?*
Every rule below serves both readers.

Load with it: `positioning` (every word), `web-3d-world` (the scene),
`taste` (whether a thing should exist), `frontend-design` and
`impeccable/reference/craft-floor.md` (the floor).

## What the research says (1 Dec 2026)

| Finding | Source, and how much to trust it |
|---|---|
| The hero must carry the headline, the one-line what, and the main action: roughly half of visitors never scroll | landing-page roasts (dev.to "I roasted 50 landing pages", roastgpt) - practitioner opinion |
| Describing the product instead of the reader's outcome is the most common hero mistake | same |
| The admired product sites make the product the hero artefact: Linear's issue view, Granola's notes, Tiimo's screenshots | read directly, 1 Dec 2026 |
| Visitors who touch an interactive demo convert several times better; ungated demos placed high do best | Navattic, Userpilot, Arcade - vendors, directional only |
| Investors use the site to check the company is real and as far along as claimed: what it does, a product that looks real, early traction such as a waitlist, the people behind it | agency and VC blogs (WaveUp, Startup Grind, Pear) - informed opinion |
| Fake-sounding testimonials, vague "trusted by thousands", dead buttons, typos and unfinished parts read as amateur | roasts and HubSpot / Unbounce guides |
| One CTA, repeated; a secondary that lowers the bar (Granola "Download" + "View pricing"; Superhuman "Try" + "Learn more") | read directly |
| 57% of viewing time is above the fold, 74% in the first two screens; people rarely pass the third | NN/g eyetracking, 2018, 120 people - research |
| The best SaaS landing pages run about 250-725 words; "3-4 key features (not 12)"; "if you can show it, don't say it" | Unbounce benchmark via Landingi; dev.to roasts - directional |

Reddit itself could not be read from this session (blocked, as in Nov 2026);
the roasts above are mostly drawn from Reddit "roast my landing page" threads.

## The story, top to bottom

**The look since 1 Dec 2026 is the owner's reference picture**
(`docs/memory/research/site-reference/owner-reference-2026-11-30.jpg`, notes
in `docs/memory/research/2026-12-01-site-reference.md`): one world behind
the whole page, the hero is the picture, every section sits on its sky in
white type, the one white block is the demo, and the footer is laid out the
way the picture is. **The content is minimal** (the owner, the same day:
*"make sure site is minimal and luce"*): seven parts, about 640 words. The
research and the scorecard are in
`docs/memory/research/2026-12-01-site-minimal.md`.

| # | Section | Its one job |
|---|---|---|
| 1 | **Hero** (the picture) | The problem in the reader's words, what Saekhi is in one line, *Join the waitlist* and *Try it in your browser*, and one line of facts (free beta, offline, no account, no ads). One screen; scrolling lifts the camera into the sky |
| 2 | **Try it** | The product shot, straight after the hero: the real engine (`public/brain/`, the core's `intentionRead`) sorts the reader's own words into their next five days, in the browser, on the page's one white block. Runs a sample by itself when it comes into view |
| 3 | **What Saekhi does** | The one sentence, then **four scenes** (`src/cinema/scenes.js`): it catches (three things arrive from three apps and become kept things, their dates lit), it plans (a day with fixed blocks and tasks placed in the gaps, the next thing and why), it keeps up (something runs late, the rest moves, a busy reply is sent, what can wait goes to tomorrow), it helps you improve (a roadmap lighting up, a card that comes back, the forgetting curve). Each plays when on screen and loops while it stays; the problems and the contents follow the role; Reduce Motion shows the last frame. Then **five smaller scenes** for the groups the four do not show (it reads it for you, it speaks up at the right time, it answers from what you kept, it looks after the rest, it stays yours), then the nine groups of the 73 with their pixel icons (`src/content/pixels.ts`, used on every page), each linking to its place on `/guide` (added 1 Dec 2026, the owner: "Add animations and more elements so the landing page explain everything") |
| 4 | **Promises** | Four: nothing without your yes, it stays on your phone, it says why, no streaks |
| 5 | **Questions** | Seven, fixed in the page; nothing appended by script |
| 5b | **The story goes on** | Three chapter cards (guide, work, privacy), each the page's pixel scene (`src/cinema/pixelworld.js`) small, with Saekhi's eaglet doing the carrying; each page then ends on the next chapter, so the site reads as one story (1 Dec 2026) |
| 6 | **Close** | One line and the form |
| 7 | **Footer** | The picture: the name and a line top-left, the links top-right, the cloud over the hill below; the cloud scatters on a tap |

The bar carries the one action (**Join**) from the first frame, beside the
role switch and the light.

**Before adding a section, it has to beat one of these seven for its place.**
The page got to 18 screens by adding one good thing at a time; each was fine
on its own and together they buried the demo. The depth lives elsewhere:
the working day and the roadmaps on `/work`, the full inventory on `/guide`,
the road and the evidence in the investor note.

A section that does not do a job nobody else does is cut. Cut on 30 Nov and
1 Dec: *Who it's for*, the trust strip, the numbers strip, the marquee of
slips (decoration), *Want to see your own week?* (the bar's switch does it),
the four static verb cards (the role-aware problem cards say it better).
Cut later on 1 Dec, to make the page minimal: *Why it matters* (mood after a
hero that says it), *How it works* (the hero's sentence as three cards),
*Three weeks* and *A working day* (six screens of pinned scroll; the role
switch and `/work` carry them), *73 things* (now a link), *Compared* (the FAQ
asks the same), *Where it is going* (investor material) and five appended
questions.

## Rules

- **The hero is never empty of an action.** The button is there from the
  first frame, not only at the end of the scroll story.
- **Show, don't claim.** The demo is the strongest thing on the page: it is
  the real core, it works, and it is private. Say so in one line under it.
- **Honest proof only.** There are no users' quotes, ratings or logos yet;
  do not imitate them. Proof is what can be checked: the count of working
  features, the free beta, the research with sources, the demo itself.
  When the closed test produces real quotes, they go under the demo.
- **The people.** Investors look for a named founder. The founder's name is
  in the footer and the structured data; a photo and a line from them is the
  owner's call (asked 1 Dec 2026). The investor note stays off saekhi.com
  (the owner, 29 Oct 2026).
- **Nothing twice.** Before adding a section, find the one it repeats.
- **No template tells** (`frontend-design`): no tracked capital eyebrows, no
  dot-joined meta strings, no coloured phrase inside a headline, no hard
  edges between the 3D scene and the page, no flat grey cards.
- **Polish is credibility.** Every button works, every link resolves, text
  selection, focus rings and the caret carry the palette, nothing overflows
  at 360 wide, both lights read.

## Before calling it done

Build (`npm run build`), the worker test (`npm run test:worker`), then in a
built preview (`npx vite preview`; the demo needs the built site): every
section at 1440 and 390, day and night; type into the demo and check what it
places against what the words say; tab through the page; no errors in the
console; no sideways scroll. Then say what was not checked (motion at real
frame rate, real phones).
