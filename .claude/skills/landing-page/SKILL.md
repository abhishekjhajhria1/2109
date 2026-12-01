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

Reddit itself could not be read from this session (blocked, as in Nov 2026);
the roasts above are mostly drawn from Reddit "roast my landing page" threads.

## The story, top to bottom

| # | Section | Its one job |
|---|---|---|
| 1 | **Hero** (the 3D hill) | The problem in the reader's words, what Saekhi is in one line, *Join the waitlist* and *Try it in your browser*, four honest facts. Visible before any scroll |
| 2 | **Why it matters** | The load, with its sources. Evidence, not mood |
| 3 | **What Saekhi does** | The one sentence, then four problems and what Saekhi does about each, in the chosen kind of week |
| 4 | **Try it** | The product shot: the real engine (`public/brain/`, the core's `intentionRead`) sorts the reader's own words into their next five days, in the browser. Runs a sample by itself when it comes into view |
| 5 | **How it works** | Three steps; only the first is the reader's |
| 6 | **Three weeks** | A student, an engineer and a manager in the same days |
| 7 | **A working day** | The calendar, the busy reply, what if; the roadmaps |
| 8 | **73 things** | The whole inventory from `EVERYTHING`, four lines per group |
| 9 | **Compared** | A fair table against a calendar, a to-do app and a chatbot |
| 10 | **Promises** | What happens to the reader's data |
| 11 | **Where it is going** | Works now, Building now, Next; never a date |
| 12 | **Questions** | The objections, answered |
| 13 | **Close** | One line and the form |
| 14 | **Footer** | The hill again, the name and the links; the cloud scatters on a tap |

A section that does not do a job nobody else does is cut. Cut on 30 Nov and
1 Dec: *Who it's for*, the trust strip, the numbers strip, the marquee of
slips (decoration), *Want to see your own week?* (the bar's switch does it),
the four static verb cards (the role-aware problem cards say it better).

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
