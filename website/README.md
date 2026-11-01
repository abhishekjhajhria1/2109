# The introduction website

Saekhi's public face. **saekhi.com** introduces Saekhi to students; the note
for investors lives only at **investors.saekhi.com** and no page of saekhi.com
links to it (the owner, 29 Oct 2026). It is separate from `site/`, which is
the content host the app downloads syllabus bundles from (ADR-0082) and must
stay a plain file server.

It wears the app's own theme - paper and ink, the app's charcoal when the
visitor's phone is dark, Fraunces and IBM Plex - and a doodled student acts
out each section. Built the way Lovable builds a site, which the owner asked
for on 29 Oct 2026:
Vite, React, TypeScript, Tailwind, shadcn-style components, lucide icons and
Framer Motion; a design system of tokens first; then one section at a time,
each checked in a browser. Every page is **prerendered** to full HTML at build
time, so it reads completely without JavaScript (search engines, link
previews, slow phones) and React takes over the same markup.

| Page | Built from | For |
|---|---|---|
| `index.html` | `src/pages/Home.tsx` | The home page, paper with dark chapters, under the headline *Your AI that turns a goal into a plan, and a plan into progress*: the hero (`GoalToPlan.tsx`: a goal followed, the road laid, today's step planned and learned), **why goals slip** with the chaos-to-plan show as its answer (`Problem.tsx`, `ChaosToPlan.tsx`), **how it thinks** (`TwoAIs.tsx`: the AI on the phone, the cloud AI marked Coming, your own key), **your road** (`Best.tsx`, `PathAtlas.tsx`, and the real lesson in `Lesson.tsx`), **a day played as you scroll** (`DayStory.tsx`), **it plans around your life** (`Rhythm.tsx`, by the engine's rules in `src/lib/plan.ts`), **on your home screen** (`HomeScreen.tsx`), **back on track** (`BackOnTrack.tsx`), promises and under the hood, Abhishek's note, questions, and the beta |
| `investors/index.html` | `src/pages/Investors.tsx` | The note for investors, served at the root of **investors.saekhi.com**. Kept out of search (`noindex`, and `robots.txt`) |
| `guide.html` | `src/pages/Guide.tsx` | Getting started: everything the beta does, counted (`Everything.tsx`, from `EVERYTHING`), and where to find it |
| `privacy.html` | `src/pages/Privacy.tsx` | The privacy policy the Play listing points at |
| `contact.html` | `src/pages/Contact.tsx` | One address, `hello@saekhi.com`, for the beta and for ideas |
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
- `src/components/site/` - the parts every page shares: `Nav`, `Footer`,
  `Logo` (the S, written by a pen), `Phone` (an Android phone drawn in code,
  so a screen in it can move: metal rim, thin bezel, punch-hole, sized in
  `cqw`; `StatusBar`, `AppNav` and `Shot` draw what goes inside it),
  `HorizonMark` (Saekhi Horizon's sun over a line), `GoalToPlan` (the hero), `ChaosToPlan` (the answer
  to why goals slip), `Doodle` (the student at the desk) and `Scenes` (the student's other scenes: 1 a.m., everywhere,
  juggling, the walk, asleep), `Screens`, `Reveal`, `CountUp`.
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
  scroll, pausing loops off-screen, Lenis for the mouse wheel, and the light
  under the mouse on cards. `src/entry-server.tsx` and `scripts/prerender.mjs`
  - the prerender, which waits for every lazy section so each page is
  complete HTML.
- **How it is kept smooth** is in `docs/store/website-prompt.md` (Feel): what
  was measured, what cost frames, and the rule that an effect is only kept if
  it costs nothing to redraw while scrolling.
- `public/` - files served as they are: icons, the share image, `mark.svg`, the
  app's screenshots, `robots.txt`, `sitemap.xml`.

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
