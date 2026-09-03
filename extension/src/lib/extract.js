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

/** Whether this looks like a video page rather than an article. */
function detectKind(url, doc) {
  const host = url.hostname.replace(/^www\./, "");
  if (host === "youtube.com" || host === "youtu.be" || host === "vimeo.com") {
    return "video";
  }
  if (url.pathname.toLowerCase().endsWith(".pdf")) return "pdf";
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
 * Extracts what is worth saving from a document.
 *
 * Returns `{ title, url, kind, text, words, contentHash }`. The hash is of the
 * extracted text rather than the raw HTML, so the same article reached through
 * a newsletter link, a share link and a search result hashes identically - which
 * is what makes duplicate detection work at all.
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
