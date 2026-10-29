// Which host serves what: the investor note only on investors.saekhi.com,
// the introduction on saekhi.com. Run with `npm run test:worker`.
import worker from "../worker.js";
const env = { ASSETS: { fetch: async (r) => new Response("asset:" + new URL(r.url).pathname) } };
const cases = [
  ["https://saekhi.com/", "asset:/"],
  ["https://saekhi.com/guide.html", "asset:/guide.html"],
  ["https://saekhi.com/assets/og.png", "asset:/assets/og.png"],
  ["https://saekhi.com/investors/", "301 https://investors.saekhi.com/"],
  ["https://saekhi.com/investors", "301 https://investors.saekhi.com/"],
  ["https://www.saekhi.com/investors/index.html", "301 https://investors.saekhi.com/"],
  ["https://www.saekhi.com/", "301 https://saekhi.com/"],
  ["https://www.saekhi.com/guide.html?x=1", "301 https://saekhi.com/guide.html?x=1"],
  ["https://saekhi.example.workers.dev/investors/", "asset:/investors/"],
  ["https://investors.saekhi.com/", "asset:/investors/"],
  ["https://investors.saekhi.com/index.html", "asset:/investors/"],
  ["https://investors.saekhi.com/assets/home-abc.js", "asset:/assets/home-abc.js"],
  ["https://investors.saekhi.com/favicon.png", "asset:/favicon.png"],
  ["https://investors.saekhi.com/guide.html", "301 https://saekhi.com/guide.html"],
  ["https://investors.saekhi.com/privacy.html?x=1", "301 https://saekhi.com/privacy.html?x=1"],
];
let ok = 0;
for (const [u, want] of cases) {
  const r = await worker.fetch(new Request(u), env);
  const got = r.status === 301 ? `301 ${r.headers.get("location")}` : await r.text();
  const pass = got === want;
  ok += pass;
  console.log(pass ? "pass" : "FAIL", u, "->", got);
}
console.log(`${ok}/${cases.length}`);
process.exit(ok === cases.length ? 0 : 1);
