// Which story the home page tells (1 Dec 2026, the owner: "user gets the one
// story as per users position ... if user is in tech or area where companies
// are then we show a corporate person ... If user is in college then
// different story"). The home page film follows a student's day, a working
// day or anyone's day (src/content/film.ts); this picks which.
//
// It reads only what every request already carries to Cloudflare: the name
// of the network's owner (request.cf.asOrganization). A university or
// institute network means a student; a company's own network means someone
// at work; a home or mobile provider, a cloud or a VPN tells us nothing, so
// anyone. The city is not used to choose (4 Dec 2026): a city says nothing
// about who someone is - a student in Bengaluru is still a student. Nothing
// is asked of the visitor, nothing is stored or logged, and the answer is
// never cached. The page lets the visitor choose otherwise, and that choice
// stays in their own browser. The privacy page says all of this ("What this
// website looks at").
const CAMPUS = /universit|college|institut|\biit|\bnit\b|\biiit|\bbits\b|school|academ|education|\bernet\b|knowledge network|\bnkn\b|\bjisc\b|internet2|\.edu\b/i;
const HOME_OR_MOBILE = /\bjio\b|reliance|airtel|bharti|vodafone|\bidea\b|\bbsnl\b|\bmtnl\b|\bact\b|atria|hathway|tikona|excitel|spectra|gtpl|\bden\b|alliance broadband|netplus|comcast|verizon|t-mobile|at&t|charter|spectrum|\bcox\b|virgin|\bbt\b|\bsky\b|telefonica|orange|telekom|telecom|telstra|optus|rogers|bell canada|mobile|cellular|wireless|broadband|communications|cable|fib(er|re)|internet|networks?\b|infocomm|\bisp\b|online/i;
const CLOUD_OR_VPN = /google|amazon|\baws\b|microsoft|azure|cloudflare|digitalocean|linode|akamai|\bovh|hetzner|oracle|alibaba|tencent|vultr|\bm247\b|datacamp|nordvpn|expressvpn|proton|hosting|data ?cent|server/i;

export function storyFor(cf) {
  const org = String((cf && cf.asOrganization) || "");
  if (org && CAMPUS.test(org)) return { who: "student", why: "campus" };
  if (org && !HOME_OR_MOBILE.test(org) && !CLOUD_OR_VPN.test(org)) return { who: "work", why: "office" };
  return { who: "everyone", why: "default" };
}

export function story(request) {
  return new Response(JSON.stringify(storyFor(request.cf)), { headers: { "content-type": "application/json; charset=utf-8", "cache-control": "private, no-store" } });
}
