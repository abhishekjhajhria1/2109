// Pulling readable content out of a page.
//
// A density heuristic: score every candidate container by how much text sits in
// its own paragraphs, penalise the containers that are usually furniture, and
// take the winner. Roughly 60 lines, no dependency, and good enough on the
// article-shaped pages this audience reads.
//
// It is honestly worse than Mozilla's Readability.js on hard pages - single-page
// apps, heavy comment sections, aggressive paywalls. Readability is the planned
// upgrade (Apache-2.0, safe to vendor); this exists so the extension works today
// without a build step.

const FURNITURE =
  /(^|[\s_-])(nav|menu|header|footer|sidebar|aside|comment|promo|advert|share|social|related|subscribe|newsletter|cookie|banner|modal|popup|breadcrumb)([\s_-]|$)/i;

const STRIP = "script,style,noscript,iframe,svg,form,button,nav,aside,footer,header";

/** Words in a string, counting runs of non-whitespace. */
export function countWords(text) {
  const trimmed = text.trim();
  if (!trimmed) return 0;
  return trimmed.split(/\s+/).length;
}

function looksLikeFurniture(element) {
  const signals = `${element.className || ""} ${element.id || ""}`;
  return FURNITURE.test(signals);
}

/** How much readable text a container holds, ignoring its furniture. */
function score(element) {
  if (looksLikeFurniture(element)) return 0;

  const paragraphs = element.querySelectorAll("p, li, blockquote, pre");
  let total = 0;
  for (const paragraph of paragraphs) {
    if (looksLikeFurniture(paragraph)) continue;
    const words = countWords(paragraph.textContent || "");
    // Single-line paragraphs are usually captions, bylines or link lists.
    if (words >= 12) total += words;
  }
  return total;
}

/**
 * The element most likely to be the article body.
 *
 * Prefers explicit semantics when a page provides them, because a page that
 * says `<article>` is telling the truth far more often than a heuristic guesses
 * it.
 */
function findBody(doc) {
  const declared = doc.querySelector("article, main, [role='main']");
  if (declared && score(declared) > 100) return declared;

  let best = doc.body;
  let bestScore = 0;

  for (const candidate of doc.querySelectorAll("article, main, section, div")) {
    const value = score(candidate);
    // Strictly greater, so the outermost container wins a tie. Nested divs
    // score identically all the way down, and the outer one keeps more context.
    if (value > bestScore) {
      best = candidate;
      bestScore = value;
    }
  }

  return best;
}

function cleaned(element) {
  const copy = element.cloneNode(true);
  for (const junk of copy.querySelectorAll(STRIP)) junk.remove();
  for (const node of copy.querySelectorAll("*")) {
    if (looksLikeFurniture(node)) node.remove();
  }
  return copy;
}

/** The page title, preferring what the page tells sharers over its tab text. */
function findTitle(doc) {
  const meta =
    doc.querySelector("meta[property='og:title']")?.content ||
    doc.querySelector("meta[name='twitter:title']")?.content;
  const heading = doc.querySelector("h1")?.textContent;
  return (meta || heading || doc.title || "Untitled").trim();
}

/**
 * What an address alone says a thing is.
 *
 * Split out from [detectKind] so a **link** can be filed without being opened.
 * Right-clicking a lecture in a feed and choosing "Watch later" is the single
 * most common way a video is kept, and until this existed the only way to keep
 * one was to load it first - which is the opposite of watching it later.
 *
 * It answers `null` rather than `"article"` where the address says nothing.
 * A caller with a document can go on and read it; a caller with only a link
 * has to file it as a bookmark, and those are different answers.
 */
export function kindOfUrl(href) {
  let url;
  try {
    url = new URL(href);
  } catch {
    return null;
  }
  const host = url.hostname.replace(/^www\./, "");
  if (host === "youtube.com" || host === "youtu.be" || host === "vimeo.com") {
    return "video";
  }
  if (url.pathname.toLowerCase().endsWith(".pdf")) return "pdf";
  return null;
}

/** Whether this looks like a video page rather than an article. */
function detectKind(url, doc) {
  const said = kindOfUrl(url.href);
  if (said) return said;
  if (doc.querySelector("video") && score(findBody(doc)) < 150) return "video";
  return "article";
}

/** SHA-256 of a string, hex encoded. */
export async function hash(text) {
  const bytes = new TextEncoder().encode(text);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

/**
 * An ISO 8601 duration, in seconds. `PT1H2M10S` is 3730.
 *
 * The form schema.org uses, which is what every video page publishes. Only the
 * hour/minute/second part is read: a video measured in days is not a video, and
 * a `P3D` reaching the log as 259200 would be a worse answer than none.
 */
export function isoSeconds(value) {
  const m = /^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+(?:\.\d+)?)S)?$/.exec(String(value).trim());
  if (!m || (!m[1] && !m[2] && !m[3])) return null;
  const total =
    Number(m[1] ?? 0) * 3600 + Number(m[2] ?? 0) * 60 + Math.round(Number(m[3] ?? 0));
  return total > 0 ? total : null;
}

/**
 * How long a video runs, in seconds, or `null` when the page does not say.
 *
 * Four places, in order of how much they can be trusted:
 *
 * 1. `<meta itemprop="duration">` and `og:video:duration` - what the publisher
 *    declared, and the only one that is correct before the player has loaded.
 * 2. JSON-LD `VideoObject.duration` - the same claim, in the other format
 *    everybody uses.
 * 3. A `<video>` element's own `duration` - true when present, but it is `NaN`
 *    until metadata arrives and `Infinity` for a live stream, so both are
 *    refused rather than rounded into a number.
 *
 * **`null` is a perfectly good answer.** The field is optional precisely so that
 * a page which does not say produces exactly the behaviour it did before it
 * existed, rather than a guess (ADR-0066).
 *
 * Exported, with `isoSeconds`, so `test/duration.cjs` can reach them. Faking a
 * whole document well enough to drive `extract` would be testing the fake; these
 * two are where the parsing actually lives and where it can actually be wrong.
 */
export function findSeconds(doc) {
  for (const selector of [
    'meta[itemprop="duration"]',
    'meta[property="og:video:duration"]',
    'meta[property="video:duration"]',
  ]) {
    const raw = doc.querySelector(selector)?.getAttribute("content");
    if (!raw) continue;
    // og:video:duration is plain seconds; itemprop is ISO 8601.
    const seconds = /^\d+$/.test(raw.trim()) ? Number(raw.trim()) : isoSeconds(raw);
    if (seconds) return seconds;
  }

  for (const tag of doc.querySelectorAll('script[type="application/ld+json"]')) {
    let data;
    try {
      data = JSON.parse(tag.textContent || "");
    } catch {
      // A page with malformed JSON-LD is not a page worth failing a save over.
      continue;
    }
    for (const node of Array.isArray(data) ? data : [data]) {
      const seconds = node?.duration ? isoSeconds(node.duration) : null;
      if (seconds) return seconds;
    }
  }

  const element = doc.querySelector("video");
  const live = element?.duration;
  if (typeof live === "number" && Number.isFinite(live) && live > 0) {
    return Math.round(live);
  }

  return null;
}

/**
 * Extracts what is worth saving from a document.
 *
 * Returns `{ title, url, kind, text, words, seconds, contentHash }`. The hash is
 * of the extracted text rather than the raw HTML, so the same article reached
 * through a newsletter link, a share link and a search result hashes identically
 * - which is what makes duplicate detection work at all.
 *
 * `seconds` is present only for a video, and only when the page said. A reading
 * time derived from a video page's words is a number about its description, not
 * about the video - see ADR-0066.
 */
export async function extract(doc = document, href = location.href) {
  const url = new URL(href);
  const kind = detectKind(url, doc);

  const body = cleaned(findBody(doc));
  const text = (body.textContent || "").replace(/\s+/g, " ").trim();

  return {
    title: findTitle(doc),
    url: href,
    kind,
    text,
    words: countWords(text),
    seconds: kind === "video" ? findSeconds(doc) : null,
    contentHash: await hash(text || href),
  };
}

/**
 * Wraps a user's selection as a capture.
 *
 * Kept separate from `extract` because a selection is a deliberate, small,
 * high-signal act, and running page heuristics over it would be nonsense.
 */
export async function extractSelection(selectedText, doc = document, href = location.href) {
  const text = selectedText.replace(/\s+/g, " ").trim();
  return {
    title: findTitle(doc),
    url: href,
    kind: "selection",
    text,
    words: countWords(text),
    contentHash: await hash(text),
  };
}
