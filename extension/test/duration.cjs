// How long a video runs, read off a page.
//
//   node extension/test/duration.cjs
//
// The number this finds goes into `CaptureSaved.seconds` and from there into the
// inbox's "4h 20m waiting", which exists because a count of unread items tells
// nobody whether tonight is realistic (ADR-0006). Before ADR-0066 a forty-five
// minute lecture was filed as a six minute read, because `words` on a video page
// is its description and channel name. So this is arithmetic a reader is shown,
// and every branch of it has to be right.
//
// `extract.js` is an ES module, loaded here with a dynamic import. Only the two
// duration functions are exercised: faking a document well enough to drive the
// whole of `extract` would mostly be testing the fake, and these two are where
// the parsing lives and where it can actually be wrong.

"use strict";

const path = require("path");
const { pathToFileURL } = require("url");

let failures = 0;
let checks = 0;
function check(label, got, want) {
  checks++;
  const ok = got === want;
  if (ok) console.log(`  ok    ${label}`);
  else {
    console.log(`  FAIL  ${label} — got ${JSON.stringify(got)}, wanted ${JSON.stringify(want)}`);
    failures++;
  }
}

/** The smallest document `findSeconds` can read: meta tags, JSON-LD, a video. */
function page({ meta = {}, ld = null, video = undefined } = {}) {
  const metas = Object.entries(meta).map(([selector, content]) => ({
    selector,
    getAttribute: () => content,
  }));

  const scripts = (ld === null ? [] : [ld]).map((body) => ({
    textContent: typeof body === "string" ? body : JSON.stringify(body),
  }));

  return {
    querySelector(selector) {
      if (selector === "video") {
        return video === undefined ? null : { duration: video };
      }
      return metas.find((m) => m.selector === selector) ?? null;
    },
    querySelectorAll(selector) {
      return selector.includes("ld+json") ? scripts : [];
    },
  };
}

(async () => {
  const src = path.join(__dirname, "..", "src", "lib", "extract.js");
  const { isoSeconds, findSeconds } = await import(pathToFileURL(src).href);

  console.log("how long a video runs\n");

  // ---- the ISO 8601 durations every video page publishes ----

  check("hours, minutes and seconds", isoSeconds("PT1H2M10S"), 3730);
  check("minutes and seconds", isoSeconds("PT45M"), 2700);
  check("seconds alone", isoSeconds("PT90S"), 90);
  check("an hour alone", isoSeconds("PT2H"), 7200);
  check("fractional seconds round", isoSeconds("PT1M30.4S"), 90);
  check("surrounding space is not a failure", isoSeconds("  PT30S  "), 30);

  check("a zero-length duration is no duration", isoSeconds("PT0S"), null);
  check("a bare PT says nothing", isoSeconds("PT"), null);
  check("plain digits are not ISO 8601", isoSeconds("3730"), null);
  check("nor is prose", isoSeconds("about an hour"), null);
  // A video measured in days is not a video, and letting `P3D` through as
  // 259,200 would put three days into somebody's evening backlog.
  check("a duration in days is refused rather than converted", isoSeconds("P3D"), null);
  check("nothing at all", isoSeconds(""), null);

  // ---- where a page puts it ----

  check(
    "itemprop duration, as ISO 8601",
    findSeconds(page({ meta: { 'meta[itemprop="duration"]': "PT45M" } })),
    2700,
  );
  check(
    "og:video:duration, which is plain seconds",
    findSeconds(page({ meta: { 'meta[property="og:video:duration"]': "2700" } })),
    2700,
  );
  check(
    "JSON-LD, the other format everybody uses",
    findSeconds(page({ ld: { "@type": "VideoObject", duration: "PT12M30S" } })),
    750,
  );
  check(
    "JSON-LD that arrives as an array",
    findSeconds(page({ ld: [{ "@type": "WebPage" }, { duration: "PT5M" }] })),
    300,
  );
  check(
    "a loaded player, when the page said nothing",
    findSeconds(page({ video: 612.6 })),
    613,
  );

  // ---- and where it does not ----

  check("a page that says nothing says null", findSeconds(page()), null);
  check(
    "a player that has not loaded its metadata yet",
    findSeconds(page({ video: NaN })),
    null,
  );
  // Live has no length. `Infinity` rounded into a number would be the single
  // worst entry a backlog total could acquire.
  check("a live stream has no duration to give", findSeconds(page({ video: Infinity })), null);
  check("a zero-length player", findSeconds(page({ video: 0 })), null);
  check(
    "malformed JSON-LD is skipped, not thrown",
    findSeconds(page({ ld: "{ this is not json" })),
    null,
  );
  check(
    "an empty meta tag falls through to the next place",
    findSeconds(page({ meta: { 'meta[itemprop="duration"]': "" }, video: 120 })),
    120,
  );

  // ---- order: what the publisher declared beats what the player loaded ----
  //
  // The player is correct once it has loaded and absent until then; the meta tag
  // is correct from the first frame. On a page carrying both they agree, and
  // when they disagree the declared one is the one that was written on purpose.
  check(
    "the declared duration wins over the player",
    findSeconds(page({ meta: { 'meta[itemprop="duration"]': "PT45M" }, video: 10 })),
    2700,
  );

  console.log(failures ? `\n${failures} of ${checks} FAILED` : `\n${checks} checks\n\nALL PASS`);
  process.exit(failures ? 1 : 0);
})();
