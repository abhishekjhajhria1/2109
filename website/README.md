# The introduction website

Saekhi's public face: what the app is, for students and for investors. Static
HTML and CSS with a few lines of script, no build step and no framework. It is
separate from `site/`, which is the content host the app downloads syllabus
bundles from (ADR-0082) and must stay a plain file server.

| Page | For |
|---|---|
| `index.html` | The home page: what Saekhi is, who is building it and why (a letter from Abhishek), what Saekhi does (catch, plan, keep up, then grow), one messy day with Saekhi, the ways in, promises, what works today and what's next |
| `guide.html` | Getting started: everything the beta does, and where to find it |
| `investors/index.html` | The pitch, at **investors.saekhi.com** (and `saekhi.com/investors/`): a note from the founder - one night in placement week, the gap between AI and a student's day, what Saekhi does, who uses it, why now, the team, and the $500k budget line by line. Kept out of search (`noindex`) |
| `privacy.html` | The privacy policy, from `docs/store/privacy-policy.md` |
| `contact.html` | One address, `hello@saekhi.com`, for the beta, investors and ideas |
| `404.html` | Served for any path that is not a file |

## Look at it

```bash
cd website
python3 -m http.server 8000      # then open http://localhost:8000
```

Opening `index.html` straight from disk works too, except that a browser may
refuse the fonts from a `file://` page.

## Publish it

```bash
cd website
npx wrangler deploy               # a Worker called `saekhi`, assets only
```

Then, in Cloudflare, give the Worker the domain once it is bought
(`saekhi.com`) **and `investors.saekhi.com` too**, as two custom domains on
the same Worker, and turn on **Email Routing** for `hello@saekhi.com`,
forwarding to the owner's inbox. **Until both are done, the address on every
page bounces** and the share image's `https://saekhi.com/assets/og.png` does
not resolve. `.assetsignore` keeps this README, the config and the script off
the site.

**The one script**, `worker.js`, is what makes the subdomain work: on
`investors.saekhi.com` the root serves `investors/index.html`, `/assets/` and
the icons are shared with the main site (the investors page refers to them as
`../assets/`, which is `/assets/` at that root), and any other path redirects
to the same path on `saekhi.com`. On every other host it only serves files.

## Where everything comes from

Nothing here is drawn by hand, so nothing here is out of date for long:

- **The S**, in every page, `favicon.png`, `apple-touch-icon.png`,
  `assets/mark.svg` and `assets/og.png`, is drawn by `tools/make-logo.cjs`
  (ADR-0144). A page marks the paths it wants with `data-mark="ink"` or
  `data-mark="nib"` and the generator rewrites their `d`; run
  `node tools/make-logo.cjs` after changing the mark.
- **The screens** in `assets/shots/` are the app itself, photographed by its own
  camera (`app/test/shots/shots.dart`) at a Pixel's size, light and dark, and
  saved as WebP. To refresh them: run the camera with `--update-goldens`, copy
  the `*-pixel-{light,dark}-100.png` you need, resize to 540 px wide, and **put
  the goldens back** (`git checkout -- app/test/shots`), because goldens
  rendered on Linux are not committed.
- **The fonts** in `assets/fonts/` are the app's own `app/fonts/` (Fraunces and
  IBM Plex, both under the SIL Open Font License 1.1), converted to WOFF2
  unchanged. They are served from here rather than from a font service, so a
  visit tells nobody else anything.
- **The colours** are the app's calm look (`app/lib/design/tokens.dart`).

## The rule for words

Everything on the site must be true today. A feature that is built is marked
**Live**; one that is decided but not built is **Coming**; a number has a
source in the page's footnotes. **Nothing Coming gets a date.** When a feature
ships, move its tag (on the home page, a Coming row is `class="soon"`); when
something stops being true, change the page in the same commit.

Saekhi is called "a personal assistant" once, in the hero; everywhere else it is
just Saekhi, and never "he", "she" or "it". The idea of a fictional butler and
AI assistant is behind the page, and their names are never on it.
`docs/store/website-prompt.md` holds the rest of the rules and the story the
page tells.

**Still to fill in** (each is visible on the page in square brackets):

- `investors/index.html`: the number of campuses and the daily-user target the
  round aims for, and a yes from each advisor named there before the page is
  sent to anyone;
- `privacy.html`: the minimum age.

The header and the footer are repeated in the five main pages; change them
together. The investors page has its own header (its sections, and *Talk to
us*) and links back with `../`.
