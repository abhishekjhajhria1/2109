# Launch site

A single self-contained `index.html` — no build step, no framework, no
dependencies. It mirrors the app's design system: Fraunces for display, IBM Plex
for text and numerals, graphite neutrals, and the five learning temperatures used
only where they illustrate learning state (always paired with a word, per the
app's colour rule). Light and dark follow the OS via `prefers-color-scheme`.

## Preview locally

```bash
cd site
python3 -m http.server 8000    # then open http://localhost:8000
```

Or just open `index.html` in a browser.

## Deploy (pick one — all free for a static page)

- **Cloudflare Pages / Netlify / Vercel:** point it at this `site/` directory;
  no build command, output dir `.`. Automatic HTTPS and a global CDN.
- **GitHub Pages:** push and set Pages to serve from `/site`.
- **The same VPS as the server** (`docs/runbooks/deploy-server.md`): add a Caddy
  block — `yourapp.com { root * /srv/site; file_server }` — so the marketing
  site and `api.yourapp.com` share one box.

## Before launch — wire these up

1. **Waitlist form.** It currently just clears on submit. Point the `<form>` at
   a list provider (Buttondown, ConvertKit, Mailchimp) or a future
   `/v1/waitlist` route on the Rust server.
2. **App Store / Play links.** Swap the "Get early access" buttons for store
   badges once the apps are published.
3. **OG image.** Add a `1200×630` share image and an `og:image` meta tag.
4. **Analytics (privacy-respecting).** Plausible or Cloudflare Web Analytics —
   consistent with the product's no-tracking stance.
5. **Domain + favicon.** Add a favicon that matches the nav brand mark.
