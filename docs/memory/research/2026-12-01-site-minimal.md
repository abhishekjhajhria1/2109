# saekhi.com made minimal - research notes and the scorecard (1 Dec 2026)

The owner, 1 Dec 2026: *"Well please search internet and reddit anyhow and
make notes and improve website and score things as they will appear to user
and make sure site is minimal and luce with all these things...."* ("luce"
read as *lucid*: plain, clear at a glance).

## What was found

Reddit could not be read from the session: reddit.com and old.reddit.com both
refuse the fetch, and a `site:reddit.com` search returns no Reddit pages. What
follows is from the places those threads get summarised, and one piece of real
research. How much to trust each line is said beside it.

| Finding | Source | Trust |
|---|---|---|
| About 57% of viewing time is above the fold and 74% in the first two screens; people "rarely go beyond the third screenful"; "very long pages increase the risk of losing the attention of your customers" | [NN/g, Scrolling and attention (2018 eyetracking, 120 people)](https://www.nngroup.com/articles/scrolling-and-attention/) | Research. The best source here |
| The same study: the second screen gets about a third of the first screen's attention | same | Research |
| ...and a warning the other way: pages "tend to be too sparse now" - a false floor stops people scrolling at all | same | Research |
| The best-performing SaaS landing pages run about 250-725 words | [Landingi, citing Unbounce's benchmark](https://landingi.com/blog/saas-landing-pages) | Vendor benchmark, directional |
| "One URL, one offer, one button", repeated as you scroll; each extra secondary CTA lowered sign-ups | [dev.to, Landing page best practices 2026](https://dev.to/alpo190010/landing-page-best-practices-2026-what-actually-converts-from-someone-who-got-it-wrong-first-2f9e) | One founder's experience |
| "If you can show it, don't say it"; "3-4 key features (not 12)"; pages that "read like a stream of consciousness" | [dev.to, I roasted 50 landing pages](https://dev.to/belal_zahran/i-roasted-50-landing-pages-here-are-the-7-most-common-mistakes-1ede) | Practitioner opinion (sells a roast tool) |
| Roast threads repeat three complaints: "too long for me to read", "too much going on ... animations", and "do you understand what my site does?" | [Indie Hackers roast threads](https://www.indiehackers.com/post/roast-my-landing-page-89d55f0172), [Product Hunt roast](https://www.producthunt.com/p/producthunt/community-landing-page-roast-give-a-roast-get-a-roast) | Many small opinions, consistent |
| Visitors judge in about 5-10 seconds; 53% of mobile visitors leave a page slower than 3 s | [UX Planet, 250 SaaS pages](https://uxplanet.org/i-reviewed-250-saas-landing-pages-avoid-these-10-common-design-mistakes-a1a8499e6ee8) and the dev.to roast | Opinion; the 53% is an old Google figure, repeated everywhere |
| A three.js hero is usually the page's largest paint; paint the words in HTML first and let the 3D arrive after | [three.js forum](https://discourse.threejs.org/t/why-a-heavy-three-js-scene-tanks-pagespeed-and-it-is-not-your-javascript/94734), [Shopify on hidden LCP](https://shopify.dev/docs/storefronts/themes/best-practices/performance/dont-hide-lcp-image-behind-animations) | Practitioner guidance. saekhi.com already does this (the words are in the HTML, `world.js` is a lazy import) |

No study was found that measures section count, or a WebGL hero, against
sign-ups. "Fewer sections" is the consistent advice, not a measured result.

## Measured before and after (built site, Playwright, 1440 x 900 and 390 x 844)

| | Before | After |
|---|---|---|
| Page height, desktop | 16,235 px - 18 screens | 6,868 px - 7.6 screens |
| Page height, phone | 21,009 px - 25 screens | 8,045 px - 9.5 screens |
| Words a visitor sees | about 2,090 | about 640 (inside the 250-725 band) |
| Sections between hero and footer | 12 | 5 |
| Page script / page CSS | 530 / 542 lines | 330 / 362 lines |
| Console errors, sideways scroll at 360 | none / none | none / none |

## The scorecard: each part as a first-time visitor meets it

Scored 1-10 on one question: *does this part tell a new visitor something
they need, that nothing else on the page tells them, at a cost in scrolling
they will pay?* Then the verdict.

| Part | Score | Why | Verdict |
|---|---|---|---|
| Hero: headline, one-line what, two buttons, four facts | 9 | Carries the whole message in the first screen, where 57% of attention is | Keep. Fixed: on a phone the four facts sat on the grass and could not be read - now on one soft block, the page's own material. The count now opens the full list |
| The scroll story (sorts it, carries it) | 7 | The signature and it shows the idea; but it was 3.4 screens of scroll before anything else | Keep, shortened from 340vh to 290vh |
| Bar: role switch, Day/Night | 5 | No action in it; "Showing: Everyone" read like a filter left on | Kept; the one action added (**Join**), "Showing:" became "For:" |
| Why it matters (the load, with sources) | 4 | A sentence of mood after a hero that already says it; sources nobody but an investor reads | Cut |
| What Saekhi does (four role-aware problems) | 8 | The clearest "what does it do" on the page, in the reader's own week | Keep; the second heading cut; one link to the full list added |
| Try it (the real engine in the browser) | 9 | The product shot - shows instead of says, and works | Keep, moved up to straight after the hero |
| How it works (three steps) | 4 | Says the hero's sentence again as three cards | Cut |
| Three weeks (pinned sideways scroll) | 5 | Lovely, but three screens of scroll to say "it works for three kinds of people" - which the role switch already does | Cut |
| A working day (pinned calendar, pings, what-if) | 5 | Strong for working people; three screens, and `/work` says it at length | Cut from the home page; `/work` is in the footer |
| 73 things (the full inventory) | 5 | Real proof, but 1.3-3.2 screens of lists; "not 12 features" | Cut to one line and a link; the hero's 73 links to it too |
| Compared (a table against a calendar, a to-do app, a chatbot) | 4 | Answers the same question as the FAQ *Why not a calendar or a to-do app?* | Cut (nothing twice) |
| Promises (six) | 7 | Trust, and short | Kept as four, one row on desktop |
| Where it is going (works now / building / next) | 4 | Investor material; "works now" repeats the 73 | Cut from the home page (the investor note carries the road) |
| Fair questions (six, then six more added by script) | 6 | Answers objections, but twelve is a wall | Seven, fixed in the page: the six plus *Is it AI?*; nothing appended |
| Close and form | 9 | One line and the form | Keep |
| Footer (the hill, the name, the links) | 8 | Ends where it began | Keep |

## What was not checked

Motion at a real frame rate and real phones - the container renders WebGL in
software. Whether the shorter page converts better: there is no traffic yet to
measure, so the waitlist count before and after is the number to watch.
