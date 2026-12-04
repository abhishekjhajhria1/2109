# The introduction website

Saekhi's public face. **saekhi.com** introduces Saekhi to students; the note
for investors lives only at **investors.saekhi.com** and no page of saekhi.com
links to it (the owner, 29 Oct 2026). It is separate from `site/`, which is
the content host the app downloads syllabus bundles from (ADR-0082) and must
stay a plain file server.

Since 4 Dec 2026 every page looks like the home page's scroll film, which the
owner approved as the last look for the website: a black ground (`#050608`),
stone for the few raised panels, ivory type, and one gold (`#f2b866`) used
only for what Saekhi has done and for the one action that matters - a gold
dot, an underline, a focus ring - while a problem or a not-yet is a hollow
ivory ring. Headlines are Newsreader at its display optical size, set light;
everything else is Geist. Buttons are ivory with black words and a 2px
corner, or an ivory hairline. Each page opens on **a still from the film**,
full bleed under a dark shade (`Page.tsx`, from
`public/assets/film-2/stills/<name>-d` and `-m`), with the page's label,
headline and line at its bottom left. The bar and the foot are the home
page's. `src/film/film.css` is the reference: `src/index.css` copies its
values. No purple anywhere, no gradients except a dark shade over a picture,
and no glass on content - the bar's blur once the page scrolls is the only
one. Dark only. Inside the drawn phones the app keeps its own paper, ink,
Saekhi blue, Fraunces and IBM Plex (`.phone-screen`, and `.app-paper` for a
piece of the app drawn outside a phone). From 1 Nov to 3 Dec 2026 the pages
were a bright page in the manner of sarvam.ai, with a cool sunrise and liquid
glass; that look is gone.

The home page is plain HTML (below). The other pages are built the way
Lovable builds a site, which the owner asked for on 29 Oct 2026:
Vite, React, TypeScript, Tailwind, shadcn-style components, lucide icons and
Framer Motion; a design system of tokens first; then one section at a time,
each checked in a browser. Every one of them is **prerendered** to full HTML
at build time, so it reads completely without JavaScript (search engines, link
previews, slow phones) and React takes over the same markup.

| Page | Built from | For |
|---|---|---|
| `index.html` | itself, with `src/entries/film.js`, `src/film/film.css`, `src/film/player.js`, `src/film/tomorrow.js` and the words in `src/content/film.ts` | **The home page since 4 Dec 2026** (dec-site-model-film), the look the owner approved as the last one for the website: a scroll film in black stone, ivory and one lamp-gold. Seven pre-rendered shots (`public/assets/film-2/`) play on one canvas as the visitor scrolls - a scale model of a student's district where the day's places ask one after another and Saekhi's line of gold light draws through the streets connecting them, then five places at full size in the hours of the day - with the words pinned to the places they belong to, an hour rail, and at each chapter's rest a button to see the same place without Saekhi. Under reduced motion, Save-Data or no scripts no frames load and the page shows stills. After the film: *What's on your mind tomorrow?*, one field where each line the visitor types is read by the real core compiled to WebAssembly (`public/brain/`, loaded only when the field is first focused; nothing typed leaves the page) and laid on the gold line at the time it names - a line that names no time is never placed on a guess; then what Saekhi is (what the beta does, counted from `EVERYTHING`), on your phone and not in a cloud, fair questions, and the waitlist form, which posts to `/api/waitlist`. Whose day the film follows: below. Plain HTML, not React: the content is in the file, so it reads without scripts; `scripts/prerender.mjs` leaves it alone. Before it the home page was a cinematic scroll in plain HTML (q-site-redo, 22 Nov 2026; its opening and foot a three.js meadow from 30 Nov, dec-site-landscape) and, before that, a React page (`Home.tsx`, removed) whose sections the guide still uses |
| `investors/index.html` | `src/pages/Investors.tsx` | The note for investors, served at the root of **investors.saekhi.com**. Kept out of search (`noindex`, and `robots.txt`) |
| `work.html` | `src/pages/Work.tsx` | **For engineers and managers** (19 Nov 2026), a long editorial read with no glass or frost (the owner asked for nothing app-like), since 4 Dec 2026 in the film's look - its own still, then black, ivory and gold: 01 tick what slipped in your week, each tick lighting what Saekhi does about it; 02 the cost, three sourced numbers on a dark band; 03 everything the beta does, every group of `EVERYTHING` explained for a working person (`EXPLAIN` in `src/content/work.ts`), then Building now and Next; 04 the 65 roadmaps as an index with an All / Engineers / Managers filter, generated from `content/` by `scripts/roadmaps.mjs` into `src/content/roadmaps.gen.ts` (the build refuses a stale one); 05 how it is built. Linked from the bar and the foot of every page |
| `guide.html` | `src/pages/Guide.tsx` | Everything Saekhi does: the whole list, counted (`Everything.tsx`, from `EVERYTHING`), the evening that plans around how you are (`Rhythm.tsx`), the home-screen widgets (`HomeScreen.tsx`), getting back on track (`BackOnTrack.tsx`), every question (`Faq.tsx`), then how to use each part (`Prose`, words in `src/content/pages.ts`) |
| `privacy.html` | `src/pages/Privacy.tsx` | The privacy policy the Play listing points at |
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
  `Page` (the still, label, headline, line and, if the page has one, the one
  thing to do, that open a page; and `Prose` for a long page with its
  contents), `Logo` (`Mark`, the S), `Phone` (an Android phone drawn in code,
  so a screen in it can move: metal rim, thin bezel, punch-hole, sized in
  `cqw`; `StatusBar`, `AppNav` and `Shot` draw what goes inside it),
  `Screens` (a notification as Android draws it, and the morning plan),
  `Section` (`SectionHead` and the numbered `Ref` to a source), `Reveal`,
  `CountUp`. `src/components/ui/` - `Button` and `Status` (works now, a gold
  dot; building now or next, a hollow ivory ring).
- The headline face is `@fontsource-variable/newsreader/opsz.css` (Newsreader
  with its optical-size axis, as the home page sets it); `scripts/prerender.mjs`
  preloads its Latin file and Geist's on every prerendered page.
- `waitlist.js` (beside `worker.js`) - the waitlist, below. The home page's
  form posts to it from `src/entries/film.js`. `src/lib/waitlist.ts`, the
  React side the earlier home page used, is imported by nothing now;
  `film.js` keeps its contract (an email, nothing else).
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
  runs: hydration, the rise-in on scroll, pausing loops off-screen and
  Lenis for the mouse wheel. `src/entry-server.tsx` and `scripts/prerender.mjs`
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
- **A trap for speed:** a long section below the first screen has
  `lazy-section` (`content-visibility: auto`), so the browser lays it out
  and paints it only as it comes near. Without it on the React home page's
  newer sections the first load spent a second laying out the whole page:
  Lighthouse mobile (measured) went from 71-77 to 94-95 when it was added.
  Add it to any new long section below a page's header.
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

## Whose day the home page shows

`GET /api/story` (`story.js`) answers `{ who, why }`: `student` (`campus`),
`work` (`office`) or `student` (`default`). The home page film tells that
visitor's day with the words in `src/content/film.ts`. Since 4 Dec 2026 the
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
- **The screens** in `public/assets/shots/` are the app itself, photographed by
  its own camera (`app/test/shots/shots.dart`) at a Pixel's size and saved as
  WebP. To refresh them: run the camera with `--update-goldens`, copy the
  `*-pixel-light-100.png` you need, resize to 900 px wide (sharp on a
  phone's screen; 540 looked soft), and **put the
  goldens back** (`git checkout -- app/test/shots`), because goldens rendered
  on Linux are not committed. A screen that moves or shows a notification
  (`Screens.tsx`, and the guide's evening and widgets) is drawn in code in
  the app's own type and colours instead.
- **The fonts** are Newsreader and Geist on the pages, and the app's own
  Fraunces and IBM Plex Sans inside the drawn phones (all four under the SIL
  Open Font License 1.1), self-hosted through `@fontsource`, so a visit
  tells nobody else anything.
- **The colours** are the film's (`src/film/film.css`), copied into
  `src/index.css`; inside the drawn phones they are the app's tokens
  (`app/lib/design/tokens.dart`, `.phone-screen` and `.app-paper` in
  `src/index.css`): change those there when the app's change.

## The rule for words

Everything on the site must be true today. A feature that is built is marked
**Live**; one that is decided but not built is **Coming**; a number has a
source in the page's footnotes. **Nothing Coming gets a date.** When a feature
ships, flip its `coming` flag in `src/content/home.ts`; when something stops
being true, change the page in the same commit.
`docs/store/website-prompt.md` is the knowledge file: the story, the design
system and the mistakes not to repeat.

**Still to fill in** (each is visible on the page in square brackets):

- the investor note: a yes from each advisor named there before it is sent
  to anyone (since 4 Dec 2026 it states no user count and no ask, the
  owner's call);
- the privacy policy: the minimum age.
