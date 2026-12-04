// The website's only code. Two hosts, one set of files:
//
// - investors.saekhi.com is the note for investors. Its root serves
//   investors/index.html; the built scripts, fonts and pictures under /assets/
//   are shared with the main site; any other path goes to saekhi.com.
// - saekhi.com is only an introduction to Saekhi (the owner, 29 Oct 2026), so
//   the note is not one of its pages: /investors/ there moves to the
//   investors host. www.saekhi.com moves to saekhi.com, so every page has one
//   address. Any other host (a workers.dev preview) serves the note at
//   /investors/ so it can be checked before it goes live.
//
// - /api/waitlist on saekhi.com (and a preview) is the waitlist, waitlist.js.
//   The investors host answers only its GET, the count, which the note shows
//   from 100 (src/lib/waitlist.ts); joining and the export stay on saekhi.com.
// - /api/story says whose day the home page follows, from the kind of
//   network a visit comes from (story.js). Nothing is kept.
//
// wrangler.jsonc sends /assets/ and the icons straight to the files without
// running this script; they are the same on every host.
import { waitlist } from "./waitlist.js";
import { story } from "./story.js";

const SHARED = ["/assets/", "/investors/", "/favicon.png", "/apple-touch-icon.png"];
const MAIN = ["saekhi.com", "www.saekhi.com"];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (!url.hostname.startsWith("investors.")) {
      if (MAIN.includes(url.hostname) && (url.pathname === "/investors" || url.pathname.startsWith("/investors/"))) {
        return Response.redirect("https://investors.saekhi.com/", 301);
      }
      if (url.hostname === "www.saekhi.com") {
        url.hostname = "saekhi.com";
        return Response.redirect(url.toString(), 301);
      }
      if (url.pathname === "/api/waitlist" || url.pathname.startsWith("/api/waitlist/")) {
        return waitlist(request, env, url);
      }
      if (url.pathname === "/api/story") return story(request);
      return env.ASSETS.fetch(request);
    }

    if (url.pathname === "/api/waitlist" && request.method === "GET") {
      return waitlist(request, env, url);
    }
    if (url.pathname === "/" || url.pathname === "/index.html") {
      url.pathname = "/investors/";
      return env.ASSETS.fetch(new Request(url, request));
    }
    if (SHARED.some((p) => url.pathname === p || url.pathname.startsWith(p))) {
      return env.ASSETS.fetch(request);
    }
    const home = new URL(url);
    home.hostname = url.hostname.slice("investors.".length);
    return Response.redirect(home.toString(), 301);
  },
};
