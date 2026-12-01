# The introduction website

Saekhi's public face. **saekhi.com** introduces Saekhi to students; the note
for investors lives only at **investors.saekhi.com** and no page of saekhi.com
links to it (the owner, 29 Oct 2026). It is separate from `site/`, which is
the content host the app downloads syllabus bundles from (ADR-0082) and must
stay a plain file server.

**The home page (`index.html`) has its own look since 1 Dec 2026: the owner's reference picture, a cloud of sugar cubes over a sunlit hill, described in the table below.** The React pages (the guide, /work, privacy, contact, the investor note) still wear the look described here: since 1 Nov 2026 they look the way sarvam.ai does, which the owner asked for
("Make the website looks like sarvam ai website please redo everything ...
may glass morphism and liquid glass elements"): a bright off-white page, a
light serif headline set tight (Newsreader), plain body text (Geist), dark
pill buttons, hairlines and big rounded panels - and Saekhi's own idea on
top: **first light** at the top of each page (`Sunrise.tsx`), Saekhi
Horizon's sun over the line, in cool colours - periwinkle, lavender, a little
aqua. It was saffron until the owner said "The orange is way to much ...
make the website cool not this saturated". **Liquid glass** (real blur) is
kept for what floats: the nav (which on desktop Chromium also bends the page
at its rim, an SVG lens), the panes of Try it, the tab bar, the waitlist
card. Big panels that sit still over soft light are **frosted** without a
blur (`.frost` over `.pool`), which costs nothing. Inside the drawn phones the
app keeps its own paper, ink, Fraunces and IBM Plex. Light only.

A 3D glass sun (a WebGL shader) was built and turned down on 1 Nov 2026; the
owner asked for "interacting elements of mobile app" instead, which is what
**Try it** is. Built the way Lovable builds a site, which
the owner asked for on 29 Oct 2026:
Vite, React, TypeScript, Tailwind, shadcn-style components, lucide icons and
Framer Motion; a design system of tokens first; then one section at a time,
each checked in a browser. Every page is **prerendered** to full HTML at build
time, so it reads completely without JavaScript (search engines, link
previews, slow phones) and React takes over the same markup.

| Page | Built from | For |
|---|---|---|
| `index.html` | itself, with `src/entries/cinema.js`, `src/cinema/cinema.css`, `src/cinema/world.js` and `src/cinema/daylight.js` | **The home page.** Since 1 Dec 2026 it is the owner's reference picture made into a page (`dec-site-reference`; the picture is `docs/memory/research/site-reference/owner-reference-2026-11-30.jpg`, the notes `docs/memory/research/2026-12-01-site-reference.md`): one WebGL world (three.js, from npm) on one canvas fixed behind the whole page - a cloud of sugar cubes floating over a sunlit hill of grass and daisies, the sun half behind the hill's left rim. The page opens on that picture with the words top-left; scrolling lifts the camera 45 degrees up into the sky, where every section sits in white type; near the end it comes back down to the meadow and the footer is laid out the way the picture is (name and line top-left, links top-right, the cloud below). While only sky is in view the meadow is not drawn and nothing renders until the scroll moves. The light follows the visitor's clock (Auto, Day, Night in the bar, kept on the device as `saekhi-light`, set before first paint by a line in the head); the page's sky colours come from the same table as the 3D sky (`paintSky`). Seven parts, minimal since the same day (`dec-site-minimal`): the hero, **Try it** (the core's `intentionRead` in the browser sorting the reader's words into their next five days, on the page's one white block; `public/brain/` is fetched only when it comes near; it only works in a built site, known-traps), what Saekhi does (four role-aware problems, a link to `/guide`), four promises, seven questions, the close with the waitlist form, the footer. **Join** in the bar opens the same form in a `<dialog>` sheet. One typeface, Instrument Sans, self-hosted. Lenis from npm for the scroll. A role (the bar's *For* switch) changes the four problems, the closing line and the accent. Under Reduce Motion the camera stays on the meadow and a veil fades the sky in; without WebGL the veil is the sky. Plain HTML, not React: the content is in the file, so it reads without scripts; `scripts/prerender.mjs` leaves it alone. How to work on the scene: the `web-3d-world` skill; on the page: the `landing-page` skill. Earlier versions (the pinned scroll story, the cube under build, the grey sections) are in git history and the `dec-site-*` nodes |
| `investors/index.html` | `src/pages/Investors.tsx` | The note for investors, served at the root of **investors.saekhi.com**. Kept out of search (`noindex`, and `robots.txt`) |
| `work.html` | `src/pages/Work.tsx`, `src/entries/work.js` | **For engineers and managers.** The 19 Nov 2026 editorial read, chapter for chapter and word for word (tick what slipped in your week; the cost, three sourced numbers; everything the beta does with `EXPLAIN`, then Building now and Next; the roadmaps with an All / Engineers / Managers filter, from `src/content/roadmaps.gen.ts`, which the build refuses if stale; how it is built). Since 1 Dec 2026 set in the home page's world (`dec-site-pages`): the sky, white type, the checklist on the one white block, the footer meadow. Prerendered and not hydrated: the checklist and the filter are plain script |
| `guide.html` | `src/pages/Guide.tsx`, `src/entries/page.js` | **Everything it does**: every group and every line of `EVERYTHING` (each group has an id, so the home page's group tiles link straight to it), every fair question, then how to use each part (`GUIDE_HTML`, on the white block, with its contents beside it). In the home page's world since 1 Dec 2026. The evening, widgets and back-on-track illustrations of the old guide were dropped with its look |
| `privacy.html` | `src/pages/Privacy.tsx`, `src/entries/page.js` | The privacy policy the Play listing points at, word for word from `src/content/pages.ts`, on the white block. In the home page's world since 1 Dec 2026 |
| `contact.html` | `src/pages/Contact.tsx`, `src/entries/page.js` | One address, `hello@saekhi.com`; the waitlist, the beta and ideas, as two notes on the white block. In the home page's world since 1 Dec 2026 |
| `404.html` | `src/pages/NotFound.tsx`, `src/entries/page.js` | Served for any path that is not a file. In the home page's world since 1 Dec 2026 |

## The pages around the home page (since 1 Dec 2026)

`src/components/sky/Sky.tsx` is their layout: the home page's bar (with links
to the guide, work and contact), the hour's sky behind every word, the footer
laid out like the owner's reference picture, and `PageHead`, `Prose`,
`Everything`, `Questions` and `JoinLine`. They are prerendered by
`scripts/prerender.mjs` and **not hydrated**: `src/entries/sky-page.js`
brings them to life (the light switch, the sky colours, the 3D meadow in the
footer - loaded only when the footer comes near - and smooth scrolling), and
`src/entries/work.js` adds the checklist and the roadmap filter. Styles:
`src/cinema/cinema.css` (shared with the home page) and
`src/cinema/pages.css`. Each page opens on its chapter of **Saekhi's pixel world** (`src/cinema/pixelworld.js`, the owner's word on 1 Dec 2026: "pixel art or minecraft like ... moving and carrying and doing things and saekhi helps them"): a small canvas (52 pixels high, scaled 5x or 3x with crisp edges) where people carry the day's blocks and Saekhi's eaglet (`dec-mascot-eaglet`) does the carrying - the guide's stack filed into nine bins, work's pings caught and sorted into the week while a tower of real work grows, privacy's phone that keeps what goes in and lets something out only when the switch is on, contact's letter and the heart that comes back, the 404's lost block. About 15 frames a second, only on screen, still under Reduce Motion. Each page ends with a **next chapter** card (the next page's scene, small) - guide, work, privacy, contact, back home - and the home page's last section, *The story goes on*, holds the first three; the scene carries the same `view-transition-name` on both pages, so where the browser has cross-document view transitions it grows into the next page. The 3D here is only the footer, loaded when it comes near. Saekhi's **pixel icons** (`src/content/pixels.ts`: one 12 x 12 icon per group of what Saekhi does, two frames taking turns in CSS, still under Reduce Motion; drawn with the classes `pw`, `ps`, `pg`, because a bare `w` collides with the `.w` layout class) mark the groups on the home page, the guide and work. The investor note is the one page still on the
older React look below.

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
- `src/components/site/` - the parts every page shares: `Nav`, `Footer`,
  `Logo` (the S, written by a pen), `Phone` (an Android phone drawn in code,
  so a screen in it can move: metal rim, thin bezel, punch-hole, sized in
  `cqw`; `StatusBar`, `AppNav` and `Shot` draw what goes inside it),
  `HorizonMark` (Saekhi Horizon's sun over a line), `Sunrise` (the glow at
  the top of a page, and the `Ornament` above a headline), `Hero`,
  `GoalToPlan` (a goal becoming a road and a day), `Waitlist` (the form),
  `Playground` (Try it), `Lens` (the glass that slides under a chosen tab or
  toggle, and `flyGlass`, the chip of glass that flies into Try it's Today),
  `Depth` (tilt toward the mouse), `Screens`, `Reveal`, `CountUp`,
  `Student` (the glass student who lives in the corner of the home page and
  acts out each section; sections tell it what happened through
  `src/lib/act.ts`).
- `src/fonts/newsreader-display.woff2` - the headline face, cut from
  Newsreader by `scripts/make-headline-font.py` (display optical size,
  weights 340-460, the characters the site sets): 42 KB instead of 129 KB.
  It is preloaded and set `font-display: optional`, so a slow first visit
  keeps the fallback serif instead of the headline jumping when it lands.
- `waitlist.js` (beside `worker.js`) and `src/lib/waitlist.ts` - the
  waitlist, below.
- `src/components/home/` - the home page's sections; `src/pages/` - the pages.
- **A trap:** do not delay a home section's `import()` to hydrate it later
  (tried 30 Oct 2026). A section whose lazy chunk is still pending when
  `LazyMotion`'s features arrive gets a context update before it has
  hydrated; React throws error #421, deletes the prerendered HTML and shows
  nothing until the chunk loads - nine sections vanished for four seconds.
  The same race happened on a plain cold load (1 Nov 2026) with one
  `LazyMotion` around the page, so since then each lazy section brings its
  own `LazyMotion` inside its own Suspense boundary (`section()` in
  `Home.tsx`). Keep it that way.
- **A trap:** `cn()` (tailwind-merge) reads `accent-word` and `hl-sweep`-like
  classes starting `accent-` as the CSS `accent-color` utility and keeps only
  the last; build the highlighter's class string by hand.
- **A trap:** `index.css` gives every `p` `text-wrap: pretty`, and `text-wrap` is
  a shorthand that resets `text-wrap-mode` - so a `whitespace-nowrap` set on a
  parent does not reach a `p` inside it. Put it on the `p` (`[&>p]:whitespace-nowrap`).
- `src/entries/` - one client entry per page. `boot.ts` is what every page
  runs: hydration (section by section on the home page), the rise-in on
  scroll, pausing loops off-screen, Lenis for the mouse wheel, the sheen
  on liquid glass following the mouse, a glint across each pane of glass the
  first time it is seen, and turning the nav's lens on where it
  works. `src/entry-server.tsx` and `scripts/prerender.mjs`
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
- **A trap for speed:** every home section below the first screen has
  `lazy-section` (`content-visibility: auto`), so the browser lays it out
  and paints it only as it comes near. Without it on the newer sections the
  first load spent a second laying out the whole page: Lighthouse mobile
  (measured) went from 71-77 to 94-95 when it was added. Add it to any new
  section below the hero.
- **A trap:** a lazy section must never sit inside the hero's `LazyMotion` -
  that is the #421 race above. That is why Try it is its own section, not a
  part of the hero.
- **The student** (`Student.tsx`) is not in the prerendered HTML: `Home.tsx`
  fetches it after the page has loaded and the browser is idle, so it costs
  nothing on the way to the first screen. Its role comes from the section in
  the middle of the screen (a `main > section`'s id; the hero has none and is
  `top`; the footer is `end`), and its reactions from window events sent by
  `act()` (`src/lib/act.ts`) - the hero's problem line, a chip landing in Try
  it's Today, a See it work tab, joining the list. A new section gets a line
  in `ROLES`; a section with no line keeps the hero's. Every line is the
  student's own voice and must be as true as the page: what is being built
  says so.
- **A trap:** the student's 3D is a chain of `transform-style: preserve-3d`.
  `opacity` below 1, `filter`, `overflow` or `mask` on any element in that
  chain flattens it, and the ring stops passing behind the head. Fade a layer,
  never a wrapper.
- **A trap, measured:** an animation on a shape *inside* an SVG runs on the
  main thread and redraws its whole layer every frame. The student's first
  version kept a 4x-slowed phone's main thread three quarters busy that way.
  Anything that loops moves a whole `<svg>` layer instead (the head's shake,
  each little effect is its own `<svg>`), eyes blink and dart by timer, a
  flinch is a Web Animation on the head layer, and the student holds still
  while the page scrolls and when it goes quiet.
- **A trap:** a CSS animation on an SVG element replaces its `transform`
  attribute for as long as it runs. Put the attribute on a `<g>` and animate
  the child, or the shape jumps to the corner.
- **A trap:** `Tilt` (`Depth.tsx`) makes its group a 3D layer only on a
  mouse. A 3D layer with `will-change` is redrawn whole every frame a demo
  inside it moves; on phones that cost frames and bought nothing.
- **A trap:** a `hidden` attribute does not hide an element with a display
  utility (`grid`, `flex`): the class wins. The tab panels set the class too.
- **A trap:** a component that measures its group must find the group from
  its own element (`Lens` reads its `parentElement`), not from a ref the
  group hands it. React attaches a parent's ref *after* its children's
  layout effects run, so on the first render the ref was still empty and the
  lens was missing under the opening tab until the first tap (1 Nov 2026).
- **A trap for speed:** never read a size (`offsetWidth`,
  `getBoundingClientRect`) inside a section the browser is skipping
  (`content-visibility`): it lays the whole section out just to answer.
  Three lenses doing that from their observers were three 60-70 ms tasks on
  a throttled load (1 Nov 2026). `Lens` asks
  `checkVisibility({ contentVisibilityAuto: true })` first, which answers
  without laying anything out, and measures as the group nears the screen.
- **A trap:** an animated custom property (`@property --gx`, the glint) is
  declared `inherits: false`. Inherited, every frame restyled everything
  inside the pane. And white light does not show on white glass: the glint
  carries the page's own cool tints either side of a white core.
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
`saekhi.com`. On `saekhi.com`, `/investors/` redirects to the investors host,
so the note is never a page of the introduction. On any other host (a
`workers.dev` preview) it only serves files. `npm run test:worker` checks every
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
| `POST /api/waitlist` | Join: `email`, `platform` (`android` or `iphone`), `beta` (Android only). JSON from the page, or a plain form post without scripts, which comes back to `/?waitlist=<position>#join`. Answers `{ ok, position, count, already }`; joining again keeps your place |
| `GET /api/waitlist/export` | Everyone, as CSV, with `Authorization: Bearer <WAITLIST_ADMIN_TOKEN>`; without that secret set, the route does not exist |

- **Kept:** the address, the phone, the beta wish, when. No name, IP address,
  location or cookie. The privacy page says so ("The waitlist on this
  website").
- **Guarded by:** an origin check (only this site's pages may post), a
  hidden field that anything filling it in is told *yes* and kept nowhere,
  a 2 KB body limit, and the HTML standard's email pattern. A spreadsheet
  formula in an address is defused in the CSV.
- **The table makes itself** on the first request; there is no migration.
- **The database makes itself too.** The binding has a name and no
  `database_id`: since Wrangler 4.45 a deploy creates `saekhi-waitlist` (or
  finds it) and keeps using it. If the deploy's token may not create
  databases, Wrangler deploys without the binding, and then the form says it
  could not reach the list and offers to send the same thing by email -
  nothing typed is lost. Create the database by hand then (dashboard,
  *Storage & Databases*, *D1*, name `saekhi-waitlist`) and add its id here.
- **The count on the page** shows only from `SHOW_FROM` (50) in
  `src/lib/waitlist.ts`; below that the hero says what joining gets you.
- **To get the list:** the dashboard's D1 console
  (`SELECT email, platform, beta FROM waitlist`), or
  `npx wrangler d1 execute saekhi-waitlist --remote --command "SELECT ..."`,
  or the export route once `npx wrangler secret put WAITLIST_ADMIN_TOKEN` is
  set: `curl -H "Authorization: Bearer $TOKEN" https://saekhi.com/api/waitlist/export -o waitlist.csv`.
- **Tested:** `npm run test:worker` runs the routes against `node:sqlite`
  standing in for D1 (37 checks with the host routing).

## Where everything comes from

- **The S** - `public/favicon.png`, `public/apple-touch-icon.png`,
  `public/assets/mark.svg`, `public/assets/og.png` and
  `src/components/site/mark.ts`, which every page draws from - is written by
  `tools/make-logo.cjs` (ADR-0144). Run `node tools/make-logo.cjs` after
  changing the mark.
- **The screens** in `public/assets/shots/` are the app itself, photographed by
  its own camera (`app/test/shots/shots.dart`) at a Pixel's size and saved as
  WebP. To refresh them: run the camera with `--update-goldens`, copy the
  `*-pixel-light-100.png` you need, resize to 900 px wide (sharp on a
  phone's screen; 540 looked soft), and **put the
  goldens back** (`git checkout -- app/test/shots`), because goldens rendered
  on Linux are not committed. The hero's phone and the *Plan* and *Keep up*
  screens are drawn in code in the app's own type and colours, because they
  move or show a notification.
- **The fonts** are the app's own, Fraunces and IBM Plex Sans (both under the
  SIL Open Font License 1.1), self-hosted through `@fontsource`, so a visit
  tells nobody else anything.
- **The colours** are the app's tokens (`app/lib/design/tokens.dart`),
  copied into `src/index.css`: change them there when the app's change.

## The rule for words

Everything on the site must be true today. A feature that is built is marked
**Live**; one that is decided but not built is **Coming**; a number has a
source in the page's footnotes. **Nothing Coming gets a date.** When a feature
ships, flip its `coming` flag in `src/content/home.ts`; when something stops
being true, change the page in the same commit.
`docs/store/website-prompt.md` is the knowledge file: the story, the design
system and the mistakes not to repeat.

**Still to fill in** (each is visible on the page in square brackets):

- the investor note: the number of campuses and the daily-user target the
  round aims for, and a yes from each advisor named there before it is sent
  to anyone;
- the privacy policy: the minimum age.
