// Which story the home page tells (1 Dec 2026, the owner: "user gets the one
// story as per users position ... if user is in tech or area where companies
// are then we show a corporate person ... If user is in college then
// different story"). The home page film follows a student's day, a working
// day or anyone's day (src/content/film.ts); this picks which.
//
// It reads only what every request already carries to Cloudflare: the name
// of the network's owner (request.cf.asOrganization). Since 4 Dec 2026 the
// site picks for the visitor and leans to students (dec-site-no-chooser; the
// owner: "let's make this website so users pick automatically how we will help
// them .... But let's build it more inclined towards students"): a company's
// own network means someone at work; a university, a home or mobile provider,
// a cloud, a VPN or nothing at all means a student's day. The city is not
// used to choose: a city says nothing about who someone is. Nothing is asked
// of the visitor, nothing is stored or logged, and the answer is never cached.
// There is no chooser on the page. The privacy page says all of this ("What
// this website looks at").
const CAMPUS = /universit|college|institut|\biit|\bnit\b|\biiit|\bbits\b|school|academ|education|\bernet\b|knowledge network|\bnkn\b|\bjisc\b|internet2|\.edu\b/i;
const HOME_OR_MOBILE = /\bjio\b|reliance|airtel|bharti|vodafone|\bidea\b|\bbsnl\b|\bmtnl\b|\bact\b|atria|hathway|tikona|excitel|spectra|gtpl|\bden\b|alliance broadband|netplus|comcast|verizon|t-mobile|at&t|charter|spectrum|\bcox\b|virgin|\bbt\b|\bsky\b|telefonica|orange|telekom|telecom|telstra|optus|rogers|bell canada|mobile|cellular|wireless|broadband|communications|cable|fib(er|re)|internet|networks?\b|infocomm|\bisp\b|online/i;
const CLOUD_OR_VPN = /google|amazon|\baws\b|microsoft|azure|cloudflare|digitalocean|linode|akamai|\bovh|hetzner|oracle|alibaba|tencent|vultr|\bm247\b|datacamp|nordvpn|expressvpn|proton|hosting|data ?cent|server/i;

export function storyFor(cf) {
  const org = String((cf && cf.asOrganization) || "");
  if (org && CAMPUS.test(org)) return { who: "student", why: "campus" };
  if (org && !HOME_OR_MOBILE.test(org) && !CLOUD_OR_VPN.test(org)) return { who: "work", why: "office" };
  return { who: "student", why: "default" };
}

export function story(request) {
  return new Response(JSON.stringify(storyFor(request.cf)), { headers: { "content-type": "application/json; charset=utf-8", "cache-control": "private, no-store" } });
}
