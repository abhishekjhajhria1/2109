# The introduction website

Saekhi's public face. **saekhi.com** introduces Saekhi to students; the note
for investors lives only at **investors.saekhi.com** and no page of saekhi.com
links to it (the owner, 29 Oct 2026). It is separate from `site/`, which is
the content host the app downloads syllabus bundles from (ADR-0082) and must
stay a plain file server.

Since 10 Dec 2026 the site wears **Plates** (dec-site-plates): the app's own
paper and pastel fills, framed like prints. It replaced the Pastel planner look
the same day, after the owner said that one looked "like a kid wanted it" and
asked for a mature pastel, an art piece. The tokens are the app's paper set
exactly (`crates/core/src/design/paper.rs`): ground `#FAF8F4`, sheet white,
ink `#1F2328`, and a dark set (`#1A1917` wall, `#EEEBE5` ink) under
`prefers-color-scheme: dark`. The five fills colour one kind of thing each, as
in the app - sky a class, mint study, peach exercise, butter personal, rose a
deadline - and each has a deep partner (`--sky-ink` and so on) for words on it;
every pair is 5.75:1 or better in both themes. Real screens of the app hang as
plates: a fill-coloured mat at 4:5, a keyline, and a wall label that ends in a
status (`.plate` in `src/index.css`, `Plate.tsx`). One line a section is
Bricolage (a single cut instance, below); everything else IBM Plex Sans. No
outlines, no hard shadows, no drawings, no purple, no gradients, no blur on
content. The bar is solid and sticky with no script. The home wore it
first; on 10 Dec 2026 stage two redrew the guide, For work, Privacy,
Contact, 404 and the investor note from the same set of parts in
`src/index.css` ("The plates' building blocks") and `src/components/site/`.
`scripts/look-check.mjs` ends `npm run build` and fails it on anything the
look refuses: the film's colour names, an italic, a blur, white, a raw
colour, a still from the film, Lenis, a purple. Only transform and opacity
move, and no page but the film requests a frame while idle. Before: the Pastel
planner (10 Dec), the film's black, ivory and gold (4-9 Dec), a bright
sarvam.ai-like page with liquid glass (1 Nov-3 Dec).

Later on 10 Dec 2026 the home was rebuilt as **the praised mix**
(dec-site-mix): a mix of the most praised site designs of 2026, drawn first as
an artifact the owner approved, then asked to be "more creative" - features in
tiles, some tiles see-through onto a picture behind them, and "a piece of art,
a scenery" once the visitor reaches the bottom. So the site has one kind of
picture besides the plates: **painted scenery**, made for it (below). One lake
between hills at five hours - dawn, morning, day, dusk, night - shows through
the *windows*, and every page ends on the same lake on a cheerful morning
where people read, paint, run and talk while a butler crosses the lawn with
the day on a tray (the owner: "people with Buttler taking care of everything
so they can focus on greater things"). Whether the owner likes the art is
open (q-site-scenery-art).

The home page is prerendered by React and then left alone: its script is plain
(below). The other pages are built the way
Lovable builds a site, which the owner asked for on 29 Oct 2026:
Vite, React, TypeScript, Tailwind, shadcn-style components, lucide icons and
Framer Motion; a design system of tokens first; then one section at a time,
each checked in a browser. Every one of them is **prerendered** to full HTML
at build time, so it reads completely without JavaScript (search engines, link
previews, slow phones) and React takes over the same markup.

| Page | Built from | For |
|---|---|---|
| `index.html` | `src/pages/Home.tsx`, `src/pages/home.css`, `src/entries/home.ts`, the words in `HOME`, `CHAPTERS` and `NOTES` in `src/content/home.ts` | **The home page since 10 Dec 2026** (dec-site-film-on-hold, dec-site-plates, dec-site-mix). Prerendered by React and **not hydrated**: `src/entries/home.ts` is plain and only in development draws the page with React first. The bar scrolls away (`Nav stick={false}`) and **the day strip** sticks instead: five times of one day (8:12 am Catches it to 9:30 pm Keeps up), each a link to its chapter, the one in view marked (`aria-current`, an underline moved by transform). **The hero**: the headline very large, and the *Tomorrow* sheet on the real core (`src/film/tomorrow.js`): three example rows are in the HTML, typed rows join them and the examples go first at five. **Five chapters**, one per time of the strip, each a bento: one big tile with a real screen (or two drawn notifications), two small tiles, and one *window* onto the lake at that hour with the chapter's line from `BEATS` on a paper label. **The night band**, *The thinking happens on your phone.* (one day after a full and a short night, then what each signal reads and does, with heart rate and location named as not read - every line checked against the code, dec-site-show-signals; the privacy plate and the promises). **Everything, as a wall** (`Wall.tsx`): one tile per group of `EVERYTHING`, every item listed, each tile as wide as its words, a painted horizon at its foot in its own fill, two of them windows; the last tile is Building now and Next. On a phone the wall is one row that swipes sideways a group at a time, with Previous and Next buttons, a count (*1 of 10*) and the arrow keys (`startWall` in `src/entries/home.ts`); without a script the row still scrolls. **Whose day**, as three tabs (In college, For an exam, At work; arrow keys; all three panels show without a script). Fair questions. **Join**: a *Today* sheet whose row ticks only when the waitlist answers yes |
| `film.html` | itself, with `src/entries/film.js`, `src/film/*` and `src/content/film.ts` | **On hold at /film since 10 Dec 2026** (dec-site-film-on-hold), untouched except `noindex` and a canonical to `/film`, and the waitlist code, which moved to `src/lib/waitlist-form.js` so both pages use one. The scroll film in black, ivory and gold that was the home page from 4 to 9 Dec (dec-site-model-film): seven pre-rendered shots (`public/assets/film-2/`, about 19 MB) drawn on a canvas as the visitor scrolls, which lagged on ordinary phones. Not in the sitemap |
| `investors/index.html` | `src/pages/Investors.tsx`, `src/pages/investors.css` | The note for investors, served at the root of **investors.saekhi.com**, in Plates since 10 Dec 2026, with its own bar and foot: the numbers in plain columns; the problem, the money and the hires as ledger rows; the map on a sheet, Saekhi the one filled square; the product as a wall of three plates (things to do on rose, the drawn plan on sky, a review card on mint), each label ending in its status; the live waitlist count once it passes 100 (`src/lib/waitlist.ts`). Kept out of search (`noindex`, and `robots.txt`) and never linked from saekhi.com |
| `work.html` | `src/pages/Work.tsx`, `src/pages/work.css`, the words in `src/content/work.ts` | **For engineers and managers** (19 Nov 2026), a long editorial read with no glass or frost (the owner asked for nothing app-like), in Plates since 10 Dec 2026: the head beside the work-day plate on sky, three sourced numbers as one line; tick what slipped in your week, each slip a paper slip that shows what Saekhi does about it and its status (the tally counts only what works now); the cost and how it is built as ledger rows; everything the beta does, every group of `EVERYTHING` explained for a working person (`EXPLAIN`), then Building now and Next; the 65 roadmaps as an index with an All / Engineers / Managers choice beside the roadmaps plate on mint, generated from `content/` by `scripts/roadmaps.mjs` into `src/content/roadmaps.gen.ts` (the build refuses a stale one); the waitlist on a mint band. Linked from the bar and the foot of every page |
| `guide.html` | `src/pages/Guide.tsx`, `src/pages/guide.css` | Everything Saekhi does, in Plates since 10 Dec 2026, each verb in the fill the home gave it: the whole list, counted (`Everything.tsx`, from `EVERYTHING`), with a status on what is not in the beta; the evening that plans around how you are (`Rhythm.tsx`: a choice for each question, the plan redrawn on a sky plate, framer-motion only for the re-plan); the home-screen widgets on the home's band of fills (`HomeScreen.tsx`); getting back on track, the kept note on butter (`BackOnTrack.tsx`); every question (`Faq.tsx`); then how to use each part (`Prose`, words in `src/content/pages.ts`, Building now switches marked) |
| `privacy.html` | `src/pages/Privacy.tsx` | The privacy policy the Play listing points at, beside the privacy plate on peach. Every switch not yet in the beta carries a Building now mark (10 Dec 2026) |
| `contact.html` | `src/pages/Contact.tsx` | One address, `hello@saekhi.com`; the waitlist, the beta and ideas |
| `404.html` | `src/pages/NotFound.tsx` | Served for any path that is not a file |

## Where things are

- `src/index.css` and `tailwind.config.ts` - **the design system**. Every
  colour, gradient, shadow and motion value is a token there; components name
  tokens, never raw values. Change the look there.
- `src/content/` - **the words**. `home.ts` holds every claim on the home page
  (the steps, the day, the notifications, **`EVERYTHING`** - the one list of
  what the beta does, which the page counts - Coming, the promises, the
  questions, the sources) so it can be checked against the `positioning`
  skill in one read;
  `pages.ts` holds the guide and the privacy policy word for word.
- `src/components/site/` - the parts every page shares: `Nav` and `Footer`
  (the home page's bar and foot - one foot, word for word, on every page),
  `Page` (the label, headline, line, the one thing to do if the page has
  one, and a plate beside them if it has one, that open a page; and `Prose`
  for a long page with its contents), `Plate` (`Plate`, `Shot`, `fill`,
  `KIND`: a screen of the app hung as a print on its kind's fill), `Choice`
  (one choice among a few, a radiogroup of the app's pill buttons), `Logo`
  (`Mark`, the S), `Phone` (a phone's screen drawn in code, so a screen in it
  can move: rounded corners and a keyline, sized in `cqw`; `StatusBar` and
  `AppNav` draw what goes inside it), `Screens` (a notification, and the
  morning plan), `Section` (`SectionHead` and the numbered `Ref` to a
  source), and in `Page.tsx` the `DayBand` (the five fills at the widths of
  a day, under every page head), `Window` (a tile that is a window onto the
  painted lake at one hour) and `Wall` (the home's wall of everything).
  `src/components/ui/` - `Button` (an ink
  pill, or an outlined one) and `Status` (Works now, Building now or Next,
  with a small square: `.st`).
- The faces are Bricolage Display (`src/fonts/bricolage-display.woff2`, one
  31 KB instance of Bricolage Grotesque cut from `app/fonts` with fontTools:
  `fonttools varLib.instancer BricolageGrotesque.ttf opsz=96 wdth=80
  wght=640:760`, then `pyftsubset` to Latin plus the rupee and euro signs,
  WOFF2) and IBM Plex Sans 400, 500 and 600 from `@fontsource`;
  `scripts/prerender.mjs` preloads Bricolage and Plex 400 on every page.
  The film at /film imports its own Newsreader and Geist.
- `waitlist.js` (beside `worker.js`) - the waitlist, below. The home page's
  form and the film's post to it through one module, `src/lib/waitlist-form.js`. `src/lib/waitlist.ts`, the
  React side the earlier home page used, is now used only by the investor
  note, for the live count; `waitlist-form.js` keeps its contract (an email,
  nothing else).
- `src/components/home/` - the guide's sections (they were the React home
  page's until 22 Nov 2026); `src/pages/` - the pages.
- **A trap** (the React home page, 30 Oct - 1 Nov 2026): do not delay a
  section's `import()` to hydrate it later. A section whose lazy chunk is
  still pending when `LazyMotion`'s features arrive gets a context update
  before it has hydrated; React throws error #421, deletes the prerendered
  HTML and shows nothing until the chunk loads - nine sections vanished for
  four seconds. The same race happened on a plain cold load with one
  `LazyMotion` around the page. A page that lazy-loads a section must give
  it its own `LazyMotion` inside its own Suspense boundary. No page does
  today: the guide loads its sections with the page.
- **A trap:** `cn()` (tailwind-merge) reads `accent-word` and `hl-sweep`-like
  classes starting `accent-` as the CSS `accent-color` utility and keeps only
  the last; build the highlighter's class string by hand.
- **A trap:** `index.css` gives every `p` `text-wrap: pretty`, and `text-wrap` is
  a shorthand that resets `text-wrap-mode` - so a `whitespace-nowrap` set on a
  parent does not reach a `p` inside it. Put it on the `p` (`[&>p]:whitespace-nowrap`).
- `src/entries/` - one client entry per page. `boot.ts` is what every page
  runs: hydration, and opening a `<details>` a link points into. Since 10
  Dec 2026 nothing waits for a script to be seen (the rise-in on scroll is
  gone) and the page scrolls as the browser scrolls it: Lenis, the mouse
  wheel's glide, asked for an animation frame sixty times a second for as
  long as a page was open (601 in 10 idle seconds on every page). The film
  at /film keeps its own. Both `boot.ts` and `home.ts` call
  `startScenery()` (`src/lib/scenery.ts`), one way for every page, which
  wakes the windows (below). `src/entry-server.tsx` and `scripts/prerender.mjs`
  - the prerender, which waits for every lazy section so each page is
  complete HTML.
- **How it is kept smooth** is in `docs/store/website-prompt.md` (Feel): what
  was measured, what cost frames, and the rule that an effect is only kept if
  it costs nothing to redraw while scrolling.
- **A trap:** glass needs to see the page behind it. A `view-transition-name`,
  a `filter` (even `blur(0)`), an `opacity` below 1 or a mask on any ancestor
  makes that ancestor a *backdrop root*, and a pane of glass inside sees only
  what is inside the root - the nav came out clear as a window (1 Nov 2026)
  until the nav's `view-transition-name` and the hero's leftover
  `filter: blur(0)` went. Animate glass's ancestors with transform alone.
- **A trap for checking it:** headless Chromium's default software compositor
  draws `backdrop-filter: blur()` badly or not at all, so a screenshot shows
  the glass clear when it is fine. Launch with
  `--use-gl=angle --use-angle=swiftshader --enable-unsafe-swiftshader` to see
  it as a phone does - but do not measure frame times that way, because that
  renders the blur in software and every frame looks slow.
- **A trap for checking it:** in this headless Chromium,
  `Input.synthesizeScrollGesture` with `gestureSourceType: "touch"` does not
  scroll the page at all (`scrollY` stays 0), so a "no long frame while
  scrolling by touch" result from it means nothing; stage two's 390 touch
  runs were like that (10 Dec 2026). Drag with `Input.dispatchTouchEvent`
  (`touchStart`, several `touchMove`, `touchEnd`) and read `scrollY` after,
  to see the page really moved.
- **A trap for speed:** a long section below the first screen has
  `lazy-section` (`content-visibility: auto`), so the browser lays it out
  and paints it only as it comes near. Without it on the React home page's
  newer sections the first load spent a second laying out the whole page:
  Lighthouse mobile (measured) went from 71-77 to 94-95 when it was added.
  Add it to any new long section below a page's header - then scroll the
  page at 4x CPU throttle and watch for a long animation frame: two heavy
  sections laid out in the same frame cost 50-80 ms mid-scroll on the home
  and on For work (10 Dec 2026), so the home's *The thinking happens on your
  phone* and every section of For work are laid out with the page instead.
  So are the home's chapters and its wall, for the next reason.
- **How a window works** (`Window.tsx`, `src/lib/scenery.ts`): the tile has
  `overflow: hidden` and `clip-path: inset(0 round 22px)`, and the picture
  inside it is an `<img>` that covers the tile - a still crop, which is all
  a window is without a script or with less motion asked for. While the
  tile is within half a screen of the view, `scenery.ts` adds `.live` and
  the picture becomes `position: fixed`: it fills the screen and holds still,
  and the clip-path still cuts it to the tile, so the tile moves over a
  scene that does not. Further away `.live` comes off, so no more than a
  couple of screen-sized pictures exist at once. Nothing animates; the
  browser loads the pictures itself (`loading="lazy"`).
- **A trap:** a `transform`, `filter`, `perspective`, `contain: paint`,
  `content-visibility` or `will-change: transform` on **any ancestor** of a
  window makes that ancestor the box a fixed picture is fixed to, and the
  window becomes a crop that scrolls with the page. That is why a section
  holding a window is never a `lazy-section`, and why nothing that holds one
  may be moved by transform.
- **A trap, measured:** on a wide screen the wall's plain tiles are laid out
  only as they near the screen (`.wt:not(.win)`, `content-visibility:
  auto`): blocking time on the home's load went from 85 to 57 ms with it.
  On a phone, where the wall is one sideways row as tall as its tallest
  tile, every tile is laid out at once instead. A skipped tile counts at a
  guessed height until it is drawn, and the tallest tile is 1076 px at 360
  wide but 801 px at 600, so no one guess fits and the row would grow or
  shrink under the reader mid-swipe. Drawing them all costs about 15 ms of
  blocking time on load at 390 (47 to 62 ms, 4x CPU throttle, median of 9).
- **The painting at the end of every page** is in the foot (`Footer.tsx`):
  the paper with the links, then `.scene`, the painting, `position: sticky;
  bottom: 0; height: 100svh` inside the footer and under the paper. As the
  visitor reaches the end, the paper slides up off the painting and the page
  ends on the whole picture, with one line on it: *Tomorrow morning, taken
  care of.* No script. **A trap, avoided on purpose:** the first plan stuck
  the whole footer to the bottom behind the page, which makes the painting
  count as on screen from the first paint - `loading="lazy"` would fetch it
  at once and it could become the page's largest paint - and a tall foot
  (the investor note's Sources) would put its own links out of reach. Sticky
  inside the footer, the painting is on screen only at the end, the browser
  loads it lazily, and the links always scroll into view.
- **A trap, measured:** an animation on a shape *inside* an SVG runs on the
  main thread and redraws its whole layer every frame. The glass student the
  React home page had (deleted 4 Dec 2026) kept a 4x-slowed phone's main
  thread three quarters busy that way. Anything that loops moves a whole
  `<svg>` layer instead.
- **A trap:** a CSS animation on an SVG element replaces its `transform`
  attribute for as long as it runs. Put the attribute on a `<g>` and animate
  the child, or the shape jumps to the corner.
- **A trap:** a 3D layer with `will-change` is redrawn whole every frame
  something inside it moves; on phones that cost frames and bought nothing.
- **A trap:** a `hidden` attribute does not hide an element with a display
  utility (`grid`, `flex`): the class wins. Set the class too.
- **A trap:** a component that measures its group must find the group from
  its own element (its `parentElement`), not from a ref the group hands it.
  React attaches a parent's ref *after* its children's layout effects run,
  so on the first render the ref is still empty (1 Nov 2026, a glass lens
  under a tab, since deleted).
- **A trap for speed:** never read a size (`offsetWidth`,
  `getBoundingClientRect`) inside a section the browser is skipping
  (`content-visibility`): it lays the whole section out just to answer.
  Three components doing that from their observers were three 60-70 ms tasks
  on a throttled load (1 Nov 2026). Ask
  `checkVisibility({ contentVisibilityAuto: true })` first, which answers
  without laying anything out, and measure as the group nears the screen.
- `public/` - files served as they are: icons, the share image, `mark.svg`, the
  app's screenshots, `robots.txt`, `sitemap.xml`.

## The promo video

`promo/promo.html` is a 15-second vertical video (1080 x 1920) for social
media: the glass student swamped by what's due, handing it to Saekhi, the day
landing in Today, the 6 pm nudge answered Done, and the headline with the
waitlist. Everything it shows is in the beta today. Open the file in a browser
to watch it play; render it with

```bash
node scripts/render-promo.cjs promo/saekhi-promo.mp4   # needs ffmpeg; about 4 minutes
node scripts/render-promo.cjs --stills 1.6,6.9,10.4,14.9   # stills to check a change
```

Every frame is `render(t)` at an exact time, so the video is smooth however
slow the machine. The `.mp4` is not committed (git-ignored); it has no sound,
so music is added in the app it is posted from.

## Look at it

```bash
cd website
npm ci
npm run dev                       # http://localhost:5173, live while you edit
npm run build && npm run preview  # the real build, prerendered, at :4173
```

## Publish it

It runs on Cloudflare's free plan. Files are served free and without limit;
only a run of `worker.js` counts toward the free 100,000 a day, and
`wrangler.jsonc` runs it for pages alone (`/assets/` and the icons skip it),
so that is about 100,000 page loads a day, not 5,000.

1. **The domain on Cloudflare.** `saekhi.com` is registered at GoDaddy (the
   owner, 28 Oct 2026). Add it to the Cloudflare account (free plan) and, in
   GoDaddy, replace its name servers with the two Cloudflare gives. Custom
   domains and Email Routing both need Cloudflare to run the DNS. The domain
   itself can move to Cloudflare Registrar once the 60 days after
   registration have passed, if renewing there is cheaper.
2. **Deploy.** Either by hand -

   ```bash
   cd website
   npx wrangler login
   npx wrangler deploy               # builds first, then publishes dist/ as the Worker `saekhi`
   ```

   \- or, better, in the dashboard: *Workers & Pages*, *Create*, import this
   repository, name the Worker **`saekhi`** (the `name` in `wrangler.jsonc`)
   and set the **root directory to `website`**. Leave the build command
   empty: the deploy command, `npx wrangler deploy`, builds first. The
   chosen branch deploys on every push; other branches can get preview
   addresses. Until the website reaches `master`, that branch is the one it
   lives on.
3. **Domains.** On the Worker, *Settings, Domains & Routes*, add three custom
   domains: `saekhi.com`, `www.saekhi.com` (which `worker.js` moves to
   `saekhi.com`) and `investors.saekhi.com`.
4. **Email.** Turn on **Email Routing** for the zone and send
   `hello@saekhi.com` to the owner's inbox. **Until 3 and 4 are done, the
   address on every page bounces** and the share image's
   `https://saekhi.com/assets/og.png` does not resolve.

Pages are linked as `/guide`, `/privacy` and `/contact`: Cloudflare serves
`guide.html` at `/guide` and redirects the `.html` address there, so a
link with `.html` costs a visitor a redirect. Old `.html` links still work.

`wrangler dev` serves the real thing locally; send a `Host:` header
(`curl -H "Host: investors.saekhi.com" localhost:8787/`) to see each host.

**The one script**, `worker.js`, decides by host. On `investors.saekhi.com`
the root serves `investors/index.html`, `/assets/` and the icons are shared
with the main site, and any other path redirects to the same path on
`saekhi.com`, except `GET /api/waitlist`, the count the note shows. On
`saekhi.com`, `/investors/` redirects to the investors host, so the note is
never a page of the introduction. On any other host (a `workers.dev` preview)
it serves the files, the note at `/investors/`, and the two `/api/` routes. `npm run test:worker` checks every
case; CI runs it with the build.
`www.saekhi.com` redirects to `saekhi.com`.

## The waitlist

The owner, 1 Nov 2026: "we need an waitlist count so when we are on
playstore and app store we can mail our waitlist". One table in **Cloudflare
D1**, written by `waitlist.js` through the `WAITLIST` binding in
`wrangler.jsonc`:

| Route | What it does |
|---|---|
| `GET /api/waitlist` | `{ ok, count }`, cached 30 seconds |
| `POST /api/waitlist` | Join with `email` alone (since 2 Dec 2026, ADR-0188). `platform` (`android` or `iphone`) and `beta` are still accepted from a page cached from before, never required. JSON from the page, or a plain form post without scripts, which comes back to `/?waitlist=<position>#join`. Answers `{ ok, position, count, already }`; joining again keeps your place |
| `GET /api/waitlist/export` | Everyone, as CSV, with `Authorization: Bearer <WAITLIST_ADMIN_TOKEN>`; without that secret set, the route does not exist |

- **Kept:** the address and when. People who joined before 2 Dec 2026 also
  gave the phone and the beta wish, which stay with their row. No name, IP
  address, location or cookie. The privacy page says so ("The waitlist on
  this website").
- **To read it:** the Cloudflare dashboard, *Storage & Databases*, *D1*,
  `saekhi-waitlist`, *Console*: `SELECT email, joined_at FROM waitlist`. No
  email is sent to anyone when someone joins.
- **Guarded by:** an origin check (only this site's pages may post), a
  hidden field that anything filling it in is told *yes* and kept nowhere,
  a 2 KB body limit, and the HTML standard's email pattern. A spreadsheet
  formula in an address is defused in the CSV.
- **The table makes itself** on the first request. A table made before 2 Dec
  2026 (when the phone was required) is rebuilt once on its first request,
  every row and place kept, in one D1 batch (`LOOSEN` in `waitlist.js`).
- **The database** is `saekhi-waitlist`, id `0acf0a04-a8aa-462a-97b1-f65cffb96c54`
  in `wrangler.jsonc`. The first deploy from master made it (Wrangler 4.45 and
  later create a named D1 binding that has no id); the id was added on 2 Dec
  2026 because Cloudflare's builds of every other branch run `wrangler
  versions upload`, which refuses a D1 binding without one. If the binding is
  ever missing, the form says it could not reach the list and offers to send
  the same thing by email - nothing typed is lost.
- **The investor note shows the count**, and no other page does: only from
  `SHOW_FROM` (100, since 4 Dec 2026, the owner: "Show it From 100+ and it'll
  grow if we'll have more waitlist") in `src/lib/waitlist.ts`. Below that it
  shows no number at all. The investors host answers `GET /api/waitlist`
  itself, so the note reads the count from its own address; joining and the
  export are only on `saekhi.com`.
- **To get the list:** the dashboard's D1 console
  (`SELECT email, platform, beta FROM waitlist`), or
  `npx wrangler d1 execute saekhi-waitlist --remote --command "SELECT ..."`,
  or the export route once `npx wrangler secret put WAITLIST_ADMIN_TOKEN` is
  set: `curl -H "Authorization: Bearer $TOKEN" https://saekhi.com/api/waitlist/export -o waitlist.csv`.
- **Tested:** `npm run test:worker` runs the routes against `node:sqlite`
  standing in for D1 (51 checks with the host routing, /api/story and the rebuild of an old table).

## Whose day the film shows

`GET /api/story` (`story.js`) answers `{ who, why }`: `student` (`campus`),
`work` (`office`) or `student` (`default`). The film at /film tells that
visitor's day with the words in `src/content/film.ts`; since 10 Dec 2026 the
home page no longer asks, and only `src/entries/film.js` calls it. Since 4 Dec 2026 the
site picks and leans to students (dec-site-no-chooser): there is no chooser
on the page.

- **It reads one thing:** `request.cf.asOrganization`, the name of the
  network Cloudflare passes with every request. A university or institute
  network means a student; a company's own network means someone at work; a
  home or mobile provider, a cloud, a VPN or nothing at all means a
  student's day.
- **The city is not used** (since 4 Dec 2026, when the list of office cities
  went): a city says nothing about who someone is.
- **Nothing is kept:** nothing asked, stored or logged, and the answer is
  `private, no-store`. The privacy page says so ("What this website looks
  at").
- **Tested** by `npm run test:worker`, one case per kind of network.

## Where everything comes from

- **The S** - `public/favicon.png`, `public/apple-touch-icon.png`,
  `public/assets/mark.svg`, `public/assets/og.png` and
  `src/components/site/mark.ts`, which every page draws from - is written by
  `tools/make-logo.cjs` (ADR-0144). Run `node tools/make-logo.cjs` after
  changing the mark.
- **The screens** are the plates, below: the app itself, cut from its own
  camera's goldens. The older photographs in `public/assets/shots/` went on
  10 Dec 2026 with the drawn phone's `Shot`, which nothing used any more. A
  screen that moves or shows a notification (`Screens.tsx`, and the guide's
  evening and widgets) is drawn in code in the app's own type and colours
  instead.
- **The plates** (found, ask, evening, path and privacy on the home page;
  workday and roadmaps on For work; todo and review on the investor note;
  privacy again on the privacy policy; today is cut too, but nothing hangs it
  yet) are crops of the app's committed goldens
  (`app/test/shots/golden/*-pixel-{light,dark}-100.png`), cut by
  `python3 website/scripts/plates.py` into `public/assets/plates/` as WebP,
  light and dark, 15-66 KB each, loaded lazily except the first-screen plate
  on For work and on the privacy policy. Run it again when the goldens
  change and look at every plate: a crop right for one golden can cut a row
  in the next.
- **The scenery** is painted for the site by `node scripts/scenery.mjs`
  (run from `website/`, by hand, output committed, like `plates.py`): seeded
  value noise draws the ridges, far ridges fade into the sky, the lake
  mirrors the sky and the hills with ripples, and fine grain stops banding;
  the SVG is painted by Playwright's Chromium and `scripts/scenery.py`
  (Pillow) encodes it. Into `public/assets/scenery/`: `dawn`, `morning`,
  `day`, `dusk` and `night`, each `-wide` (1600x1000) and `-tall`
  (810x1440), 12-24 KB each, for the windows; `morning-butler-wide`
  (1600x1000, and `-2400`) and `morning-butler-tall` (1080x1920), 23-46 KB,
  for the foot of every page; each AVIF and WebP. The palettes are the
  site's fills. **`scenery.py` refuses a picture with purple in it** (more
  than half a percent of pixels at hue 250-335 degrees with real saturation)
  - a painted dusk drifts there without anyone choosing it, and the app's
  own landscape did. The same ridge function writes
  `src/content/horizons.gen.ts`, the horizons at the foot of the wall's
  tiles, so the tiles and the scenery are one landscape.
- **The fonts** are Bricolage and IBM Plex Sans on the pages (the film at
  /film keeps Newsreader and Geist), all under the SIL Open Font License 1.1
  (`src/fonts/OFL-*.txt`), self-hosted, so a visit tells nobody else
  anything.
- **The colours** are the app's paper tokens, copied into `src/index.css` as
  HSL triplets; change them there when the app's change.

## The rule for words

Everything on the site must be true today. Three words, never "Coming"
(dec-site-states): **Works now** (in the beta; `EVERYTHING` in
`src/content/home.ts` is that list and its count), **Building now** (built or
being built, not in an installable build: `BUILDING`), **Next** (planned, not
started: `COMING`). A number has a source in the page's footnotes. **Nothing
Building now or Next gets a date.** When a feature ships, move its line; when
something stops being true, change the page in the same commit. Whether Works
now means in the APK or seen on an installed phone is open
(q-site-works-now, 10 Dec 2026).
`docs/store/website-prompt.md` is the knowledge file: the story, the design
system and the mistakes not to repeat.

**Still to fill in** (each is visible on the page in square brackets):

- the investor note: a yes from each advisor named there before it is sent
  to anyone (since 4 Dec 2026 it states no user count and no ask, the
  owner's call);
- the privacy policy: the minimum age.
