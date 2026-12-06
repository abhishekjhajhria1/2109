# fonts

The app's own three faces, packaged with the extension so the popup, the
waiting list and the fading page are set in the same type as the phone
(24 Sep 2026). Copied byte for byte from `app/fonts/`; if the app's faces
change, copy them again rather than editing these.

| File | Face | Licence |
|---|---|---|
| `Fraunces.ttf` | Fraunces, variable (`opsz`, `wght`, `SOFT`, `WONK`) | SIL Open Font License 1.1 |
| `IBMPlexSans.ttf` | IBM Plex Sans, variable (`wght`) | SIL Open Font License 1.1 |
| `IBMPlexMono-Regular.ttf`, `IBMPlexMono-Medium.ttf` | IBM Plex Mono 400, 500 | SIL Open Font License 1.1 |

**Packaged, not fetched.** An extension page cannot load a font from the web
(the CSP and MV3 both refuse it), which is why the popup used system stacks
until now. A file inside the extension's own package is not the web, and
`@font-face` in `popup.css` reads it with a relative url.

**The licences travel with the faces.** `OFL-IBMPlexSans.txt` sits here
since 6 Dec 2026 (ADR-0191), from google/fonts' `ofl/ibmplexsans/`, and
`app/fonts/` carries an `OFL-*.txt` for each of its families. Fraunces and
IBM Plex Mono here still owe theirs before a store listing: add each from the
font's own repository.

Only extension pages use these. The content script's UI on other people's pages
keeps the system face: injecting fonts into every site a reader visits would
cost every one of those pages, for a toast.
