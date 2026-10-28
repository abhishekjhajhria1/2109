// The website's only code: investors.saekhi.com is the investors page.
//
// The page lives at investors/index.html, so it is also saekhi.com/investors/.
// On the investors host, its root serves that page, its stylesheet, fonts and
// pictures are the site's own (the page refers to them as ../assets/, which
// is /assets/ at that root), and any other path goes to saekhi.com.
const SHARED = ["/assets/", "/investors/", "/favicon.png", "/apple-touch-icon.png"];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (!url.hostname.startsWith("investors.")) return env.ASSETS.fetch(request);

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
