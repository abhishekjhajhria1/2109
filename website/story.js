// Which story the home page tells (1 Dec 2026, the owner: "user gets the one
// story as per users position ... if user is in tech or area where companies
// are then we show a corporate person ... If user is in college then
// different story"). The island's page follows a student, someone at work, or
// anyone (website/proto/src/stories.js); this picks the group.
//
// It reads only what every request already carries to Cloudflare: the city
// and the name of the network's owner (request.cf.city, .asOrganization). A
// university or institute network means a student; a company's own network,
// or a city full of offices, means someone at work; a home or mobile
// provider, a cloud or a VPN tells us nothing. Nothing is asked of the
// visitor, nothing is stored or logged, and the answer is never cached. The
// page says why it chose and lets the visitor choose otherwise.
const CAMPUS = /universit|college|institut|\biit|\bnit\b|\biiit|\bbits\b|school|academ|education|\bernet\b|knowledge network|\bnkn\b|\bjisc\b|internet2|\.edu\b/i;
const HOME_OR_MOBILE = /\bjio\b|reliance|airtel|bharti|vodafone|\bidea\b|\bbsnl\b|\bmtnl\b|\bact\b|atria|hathway|tikona|excitel|spectra|gtpl|\bden\b|alliance broadband|netplus|comcast|verizon|t-mobile|at&t|charter|spectrum|\bcox\b|virgin|\bbt\b|\bsky\b|telefonica|orange|telekom|telecom|telstra|optus|rogers|bell canada|mobile|cellular|wireless|broadband|communications|cable|fib(er|re)|internet|networks?\b|infocomm|\bisp\b|online/i;
const CLOUD_OR_VPN = /google|amazon|\baws\b|microsoft|azure|cloudflare|digitalocean|linode|akamai|\bovh|hetzner|oracle|alibaba|tencent|vultr|\bm247\b|datacamp|nordvpn|expressvpn|proton|hosting|data ?cent|server/i;
const OFFICE_CITIES = ["bengaluru", "bangalore", "hyderabad", "pune", "gurugram", "gurgaon", "noida", "chennai", "mumbai", "navi mumbai", "kolkata", "ahmedabad", "san francisco", "san jose", "palo alto", "mountain view", "seattle", "new york", "london", "singapore", "berlin", "dublin", "toronto", "austin", "boston", "tel aviv", "dubai", "sydney", "tokyo"];

export function storyFor(cf) {
  const org = String((cf && cf.asOrganization) || ""), city = String((cf && cf.city) || "").toLowerCase();
  if (org && CAMPUS.test(org)) return { who: "student", why: "campus" };
  if (org && !HOME_OR_MOBILE.test(org) && !CLOUD_OR_VPN.test(org)) return { who: "work", why: "office" };
  if (OFFICE_CITIES.includes(city)) return { who: "work", why: "city" };
  return { who: "everyone", why: "default" };
}

export function story(request) {
  return new Response(JSON.stringify(storyFor(request.cf)), { headers: { "content-type": "application/json; charset=utf-8", "cache-control": "private, no-store" } });
}
