//! The readable words of a web page (ADR-0115).
//!
//! A page shared to the phone was kept as its title and address, and its words
//! were kept nowhere, so the second brain could find a saved page only by its
//! title. This reads the page's HTML and answers its words, in paragraphs, which
//! `CaptureRead` then keeps.
//!
//! # Not a browser, and not trying to be
//!
//! No DOM, no CSS, no script: a page is read from its markup the way a person
//! skimming the source would. The article if the page says which part is the
//! article (`<article>`), else its main content (`<main>`), else its body - and
//! never its navigation, header, footer, asides, forms, scripts or styles. Block
//! elements end paragraphs and entities are decoded. That is most of what a
//! reader mode does, with no dependency, and the same on every surface (I-9):
//! the browser's own extractor reads a live page, and this reads its source.
//!
//! # Determinism
//!
//! A pure function of the bytes. No clock, no network - the surface fetches the
//! page and hands it over, as a recogniser hands over lines (ADR-0027).

/// The most characters of a page that are kept, cut at a paragraph. Most
/// articles fit whole; a book chapter does not, and the log is not a library
/// of books.
pub const LONGEST: usize = 60_000;

/// The words found under a region before it is preferred to the whole body.
/// An `<article>` holding a byline and nothing else is not the article.
const ENOUGH_WORDS: usize = 50;

/// What a page says.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Read {
    /// Its title, from `<title>` or, failing that, its `og:title`.
    pub title: Option<String>,
    /// Its words, in paragraphs separated by a blank line, at most [`LONGEST`]
    /// characters.
    pub text: String,
    /// How many words [`Self::text`] holds.
    pub words: u32,
}

/// Reads a page's HTML.
pub fn read(html: &str) -> Read {
    let mut reader = Reader::default();
    reader.run(html);

    let chosen = [&reader.article, &reader.main]
        .into_iter()
        .find(|region| words(region) >= ENOUGH_WORDS)
        .unwrap_or(&reader.body);
    let text = cut(&paragraphs(chosen), LONGEST);
    let words = u32::try_from(words(&text)).unwrap_or(u32::MAX);
    let title = reader
        .title
        .map(|title| collapse(&decode(&title)))
        .filter(|title| !title.is_empty())
        .or_else(|| reader.og_title.map(|title| collapse(&decode(&title))))
        .filter(|title| !title.is_empty());
    Read { title, text, words }
}

/// Elements whose words are never the page's: what surrounds the reading.
const SKIPPED: [&str; 17] = [
    "head", "nav", "header", "footer", "aside", "form", "button", "select", "option", "iframe",
    "noscript", "template", "svg", "canvas", "menu", "dialog", "figure",
];

/// Elements whose contents are not markup at all, read to their closing tag.
const RAW: [&str; 3] = ["script", "style", "textarea"];

/// Elements that never close.
const VOID: [&str; 14] = [
    "br", "hr", "img", "meta", "link", "input", "wbr", "source", "area", "base", "col",
    "embed", "param", "track",
];

/// Elements that end a paragraph.
const BLOCK: [&str; 28] = [
    "p",
    "div",
    "section",
    "article",
    "main",
    "li",
    "ul",
    "ol",
    "h1",
    "h2",
    "h3",
    "h4",
    "h5",
    "h6",
    "tr",
    "table",
    "blockquote",
    "pre",
    "dd",
    "dt",
    "dl",
    "figcaption",
    "hr",
    "address",
    "details",
    "summary",
    "body",
    "caption",
];

#[derive(Default)]
struct Reader {
    /// Open elements, innermost last, each with whether it is skipped.
    open: Vec<(String, bool)>,
    /// How many open elements are skipped.
    skipped: usize,
    articles: usize,
    mains: usize,
    in_title: bool,
    title: Option<String>,
    og_title: Option<String>,
    body: String,
    main: String,
    article: String,
}

impl Reader {
    fn run(&mut self, html: &str) {
        let mut rest = html;
        while !rest.is_empty() {
            let Some(at) = rest.find('<') else {
                self.text(rest);
                break;
            };
            self.text(&rest[..at]);
            rest = &rest[at..];

            // Comments, doctypes and CDATA: everything to their end.
            if let Some(after) = rest.strip_prefix("<!--") {
                rest = after.find("-->").map_or("", |end| &after[end + 3..]);
                continue;
            }
            if rest.starts_with("<!") || rest.starts_with("<?") {
                rest = rest.find('>').map_or("", |end| &rest[end + 1..]);
                continue;
            }

            let Some(end) = tag_end(rest) else {
                // A `<` that opens nothing is a character.
                self.text("<");
                rest = &rest[1..];
                continue;
            };
            let tag = &rest[1..end];
            let closing = tag.starts_with('/');
            let body = tag.trim_start_matches('/');
            let name: String = body
                .chars()
                .take_while(|c| c.is_ascii_alphanumeric() || *c == '-')
                .collect::<String>()
                .to_ascii_lowercase();
            // `1 < 2`: a `<` that names no element is a character, and what
            // follows it is still text.
            if name.is_empty() || !body.starts_with(|c: char| c.is_ascii_alphabetic()) {
                self.text("<");
                rest = &rest[1..];
                continue;
            }
            rest = &rest[end + 1..];

            if closing {
                self.close(&name);
                continue;
            }

            let attributes = &body[name.len()..];
            if name == "meta" {
                self.meta(attributes);
            }
            if RAW.contains(&name.as_str()) {
                // To its own closing tag, whatever is inside.
                let closer = format!("</{name}");
                rest = find_ignoring_case(rest, &closer).map_or("", |at| {
                    rest[at..].find('>').map_or("", |end| &rest[at + end + 1..])
                });
                continue;
            }
            self.open(&name, attributes, tag.ends_with('/'));
        }
    }

    fn open(&mut self, name: &str, attributes: &str, self_closing: bool) {
        if name == "br" {
            self.push("\n");
            return;
        }
        if BLOCK.contains(&name) {
            self.push("\n\n");
        }
        if name == "title" && self.title.is_none() {
            self.in_title = true;
        }
        if VOID.contains(&name) || self_closing {
            return;
        }
        let hidden = hidden(attributes);
        let skip = SKIPPED.contains(&name) || hidden;
        if skip {
            self.skipped += 1;
        }
        match name {
            "article" => self.articles += 1,
            "main" => self.mains += 1,
            _ => {}
        }
        self.open.push((name.to_owned(), skip));
    }

    fn close(&mut self, name: &str) {
        if name == "title" {
            self.in_title = false;
        }
        let Some(at) = self.open.iter().rposition(|(open, _)| open == name) else { return };
        for (open, skip) in self.open.drain(at..).collect::<Vec<_>>() {
            if skip {
                self.skipped -= 1;
            }
            match open.as_str() {
                "article" => self.articles -= 1,
                "main" => self.mains -= 1,
                _ => {}
            }
        }
        if BLOCK.contains(&name) {
            self.push("\n\n");
        }
    }

    fn text(&mut self, text: &str) {
        if text.is_empty() {
            return;
        }
        if self.in_title {
            self.title.get_or_insert_with(String::new).push_str(text);
            return;
        }
        if self.skipped > 0 {
            return;
        }
        self.push(&decode(text));
    }

    /// Text or a break, into every region it is inside.
    fn push(&mut self, text: &str) {
        if self.skipped > 0 {
            return;
        }
        self.body.push_str(text);
        if self.mains > 0 {
            self.main.push_str(text);
        }
        if self.articles > 0 {
            self.article.push_str(text);
        }
    }

    fn meta(&mut self, attributes: &str) {
        let property =
            attribute(attributes, "property").or_else(|| attribute(attributes, "name"));
        if property.as_deref() == Some("og:title") && self.og_title.is_none() {
            self.og_title = attribute(attributes, "content");
        }
    }
}

/// Where a tag that starts at `rest[0]` ends, past any quoted `>`.
fn tag_end(rest: &str) -> Option<usize> {
    let mut quote: Option<char> = None;
    for (at, c) in rest.char_indices().skip(1) {
        match (quote, c) {
            (Some(open), c) if c == open => quote = None,
            (Some(_), _) => {}
            (None, '"' | '\'') => quote = Some(c),
            (None, '>') => return Some(at),
            (None, '<') if at == 1 => return None,
            _ => {}
        }
    }
    None
}

fn find_ignoring_case(haystack: &str, needle: &str) -> Option<usize> {
    let lower = haystack.to_ascii_lowercase();
    lower.find(&needle.to_ascii_lowercase())
}

/// An element the page itself marks as not shown.
fn hidden(attributes: &str) -> bool {
    let lower = attributes.to_ascii_lowercase();
    let bare_hidden =
        lower.split(|c: char| c.is_whitespace() || c == '/').any(|word| word == "hidden");
    bare_hidden
        || attribute(&lower, "aria-hidden").as_deref() == Some("true")
        || attribute(&lower, "style")
            .is_some_and(|style| style.replace(' ', "").contains("display:none"))
}

/// The value of one attribute, quoted or not.
fn attribute(attributes: &str, name: &str) -> Option<String> {
    let lower = attributes.to_ascii_lowercase();
    let mut from = 0;
    while let Some(found) = lower[from..].find(name) {
        let at = from + found;
        from = at + name.len();
        let before_ok = at == 0 || lower[..at].ends_with(|c: char| c.is_whitespace());
        let rest = lower[at + name.len()..].trim_start();
        if !before_ok || !rest.starts_with('=') {
            continue;
        }
        // Read the value from the original, so its case survives.
        let offset = attributes.len() - rest.len() + 1;
        let value = attributes[offset..].trim_start();
        return Some(match value.chars().next() {
            Some(quote @ ('"' | '\'')) => {
                value[1..].split(quote).next().unwrap_or_default().to_owned()
            }
            _ => value
                .split(|c: char| c.is_whitespace() || c == '>')
                .next()
                .unwrap_or_default()
                .to_owned(),
        });
    }
    None
}

/// Entities, as a reader expects them: the common named ones and every number.
fn decode(text: &str) -> String {
    if !text.contains('&') {
        return text.to_owned();
    }
    let mut out = String::with_capacity(text.len());
    let mut rest = text;
    while let Some(at) = rest.find('&') {
        out.push_str(&rest[..at]);
        rest = &rest[at..];
        let end = rest.find(';').filter(|end| *end <= 10);
        let decoded = end.and_then(|end| entity(&rest[1..end]));
        match (end, decoded) {
            (Some(end), Some(c)) => {
                out.push(c);
                rest = &rest[end + 1..];
            }
            _ => {
                out.push('&');
                rest = &rest[1..];
            }
        }
    }
    out.push_str(rest);
    out
}

fn entity(name: &str) -> Option<char> {
    if let Some(number) = name.strip_prefix('#') {
        let code = match number.strip_prefix(['x', 'X']) {
            Some(hex) => u32::from_str_radix(hex, 16).ok()?,
            None => number.parse().ok()?,
        };
        return char::from_u32(code);
    }
    Some(match name {
        "amp" => '&',
        "lt" => '<',
        "gt" => '>',
        "quot" => '"',
        "apos" => '\'',
        "nbsp" => ' ',
        "ndash" => '\u{2013}',
        "mdash" => '\u{2014}',
        "hellip" => '\u{2026}',
        "lsquo" => '\u{2018}',
        "rsquo" => '\u{2019}',
        "ldquo" => '\u{201c}',
        "rdquo" => '\u{201d}',
        "laquo" => '\u{ab}',
        "raquo" => '\u{bb}',
        "middot" => '\u{b7}',
        "bull" => '\u{2022}',
        "copy" => '\u{a9}',
        "reg" => '\u{ae}',
        "trade" => '\u{2122}',
        "deg" => '\u{b0}',
        "times" => '\u{d7}',
        "divide" => '\u{f7}',
        "rarr" => '\u{2192}',
        "larr" => '\u{2190}',
        _ => return None,
    })
}

/// Runs of whitespace as one space, trimmed.
/// A document's words, as the reader keeps them (ADR-0127).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Document {
    /// Its paragraphs, each one line, at most [`LONGEST`] characters in all.
    pub paragraphs: Vec<String>,
    /// How many words they hold.
    pub words: u32,
    /// Whether the document held more than was kept.
    pub cut: bool,
}

/// The words a phone took out of a PDF, page by page (ADR-0127), as
/// paragraphs. A PDF's text comes as one line per printed line, so lines are
/// joined into paragraphs at blank lines, a word broken at a line's end by a
/// hyphen is mended, and a page break (form feed) ends a paragraph. Cut at
/// [`LONGEST`] on a paragraph, as a page is, and the cut said.
pub fn document(text: &str) -> Document {
    let text = text.replace('\r', "").replace('\u{c}', "\n\n");
    let mut paragraphs: Vec<String> = Vec::new();
    let mut current = String::new();
    for line in text.split('\n') {
        let line = collapse(line);
        if line.is_empty() {
            if !current.is_empty() {
                paragraphs.push(std::mem::take(&mut current));
            }
            continue;
        }
        if current.ends_with('-')
            && line.chars().next().is_some_and(char::is_lowercase)
            && current.chars().rev().nth(1).is_some_and(char::is_alphabetic)
        {
            current.pop();
            current.push_str(&line);
        } else {
            if !current.is_empty() {
                current.push(' ');
            }
            current.push_str(&line);
        }
    }
    if !current.is_empty() {
        paragraphs.push(current);
    }
    let whole = paragraphs.join("\n\n");
    let kept = cut(&whole, LONGEST);
    let cut_off = kept.len() < whole.len();
    let paragraphs: Vec<String> =
        kept.split("\n\n").map(str::to_owned).filter(|p| !p.is_empty()).collect();
    let words = u32::try_from(words(&kept)).unwrap_or(u32::MAX);
    Document { paragraphs, words, cut: cut_off }
}

fn collapse(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// The region's paragraphs, each collapsed, joined by a blank line. A line
/// break inside a paragraph (`<br>`) is kept as one.
fn paragraphs(region: &str) -> String {
    region
        .split("\n\n")
        .map(|paragraph| {
            paragraph
                .split('\n')
                .map(collapse)
                .filter(|line| !line.is_empty())
                .collect::<Vec<_>>()
                .join("\n")
        })
        .filter(|paragraph| !paragraph.is_empty())
        .collect::<Vec<_>>()
        .join("\n\n")
}

fn words(text: &str) -> usize {
    text.split_whitespace().count()
}

/// At most `longest` characters, cut after the last whole paragraph that
/// fits - or, when the first paragraph alone is longer, after its last whole
/// word.
fn cut(text: &str, longest: usize) -> String {
    if text.chars().count() <= longest {
        return text.to_owned();
    }
    let head: String = text.chars().take(longest).collect();
    if let Some(at) = head.rfind("\n\n") {
        return head[..at].to_owned();
    }
    head.rsplit_once(' ').map_or(head.clone(), |(head, _)| head.to_owned())
}

#[cfg(test)]
mod tests {
    #[test]
    fn a_pdfs_lines_become_paragraphs_and_a_broken_word_is_mended() {
        let doc = super::document(
            "Ratios compare two quan-\ntities of the same kind.\nThey are\n\nwritten a:b.\u{c}Next page",
        );
        assert_eq!(
            doc.paragraphs,
            vec![
                "Ratios compare two quantities of the same kind. They are".to_owned(),
                "written a:b.".to_owned(),
                "Next page".to_owned(),
            ]
        );
        assert!(!doc.cut);
        assert_eq!(doc.words, 14);
        let well_known = super::document("A well-\nKnown fact");
        assert_eq!(well_known.paragraphs, vec!["A well- Known fact".to_owned()]);
    }

    #[test]
    fn a_long_pdf_is_cut_on_a_paragraph_and_says_so() {
        let para = "word ".repeat(400);
        let text = vec![para.trim(); 40].join("\n\n");
        let doc = super::document(&text);
        assert!(doc.cut);
        assert!(doc.paragraphs.join("\n\n").chars().count() <= super::LONGEST);
        assert!(super::document("").paragraphs.is_empty());
    }

    use super::*;

    fn many(word: &str, times: usize) -> String {
        vec![word; times].join(" ")
    }

    #[test]
    fn the_article_is_read_and_what_surrounds_it_is_not() {
        let html = format!(
            "<!doctype html><html><head><title>Ratios &amp; rates | Site</title>\
             <style>p {{ color: red }}</style><script>var x = '</div>'; track();</script></head>\
             <body><nav><a href='/'>Home</a> <a>Courses</a></nav>\
             <header><h1>Site name</h1></header>\
             <article><h1>Ratios, explained</h1><p>{}</p><p>A ratio compares two \
             quantities &mdash; part to part.</p></article>\
             <aside>Related posts</aside><footer>&copy; 2026 Site</footer></body></html>",
            many("ratio", 60)
        );
        let read = read(&html);
        assert_eq!(read.title.as_deref(), Some("Ratios & rates | Site"));
        assert!(read.text.starts_with("Ratios, explained\n\nratio ratio"), "{}", read.text);
        assert!(read.text.ends_with("A ratio compares two quantities \u{2014} part to part."));
        for gone in ["Home", "Courses", "Site name", "Related posts", "2026", "track", "color"]
        {
            assert!(!read.text.contains(gone), "{gone} in {}", read.text);
        }
        assert_eq!(read.words, 2 + 60 + 9);
    }

    #[test]
    fn without_an_article_the_main_content_is_read_and_then_the_body() {
        let main = format!(
            "<body><nav>Menu</nav><main><p>{}</p></main><p>Outside</p></body>",
            many("main", 55)
        );
        assert!(read(&main).text.starts_with("main main"));
        assert!(!read(&main).text.contains("Outside"));

        let body = "<body><nav>Menu</nav><p>Just a short page.</p><footer>Foot</footer></body>";
        assert_eq!(read(body).text, "Just a short page.");
    }

    #[test]
    fn an_article_with_almost_nothing_in_it_is_not_preferred() {
        let html = "<body><article><p>By A. Writer</p></article><p>The real words are here.</p></body>";
        assert_eq!(read(html).text, "By A. Writer\n\nThe real words are here.");
    }

    #[test]
    fn hidden_things_comments_and_forms_are_never_words() {
        let html = "<body><p>Shown</p><!-- <p>a comment</p> --><div hidden>Hidden</div>\
                    <div aria-hidden=\"true\">Also hidden</div><div style=\"display: none\">Gone</div>\
                    <form><label>Email</label><button>Subscribe</button></form><p>Also shown</p></body>";
        assert_eq!(read(html).text, "Shown\n\nAlso shown");
    }

    #[test]
    fn entities_breaks_and_spacing_read_as_a_person_reads_them() {
        let html =
            "<p>Fish&nbsp;&amp;&nbsp;chips &#8377;120 &#x2014; &quot;cheap&quot; &bogus; &</p>\
                    <p>Line one<br>Line   two</p>";
        assert_eq!(
            read(html).text,
            "Fish & chips \u{20b9}120 \u{2014} \"cheap\" &bogus; &\n\nLine one\nLine two"
        );
    }

    #[test]
    fn the_title_falls_back_to_the_open_graph_title() {
        let html =
            "<head><meta property=\"og:title\" content=\"The Real Title\"></head><p>x</p>";
        assert_eq!(read(html).title.as_deref(), Some("The Real Title"));
        assert_eq!(read("<p>no title</p>").title, None);
    }

    #[test]
    fn a_long_page_is_cut_at_a_paragraph_and_counted_as_kept() {
        let paragraph = many("word", 1_000);
        let html: String = (0..20).map(|_| format!("<p>{paragraph}</p>")).collect();
        let read = read(&html);
        assert!(read.text.chars().count() <= LONGEST);
        assert!(read.text.ends_with("word"), "cut on a whole paragraph");
        assert_eq!(read.words as usize, read.text.split_whitespace().count());
        assert_eq!(read.text.split("\n\n").count(), LONGEST / (paragraph.len() + 2));
    }

    #[test]
    fn what_is_not_html_is_still_read_and_nothing_is_nothing() {
        assert_eq!(read("").text, "");
        assert_eq!(read("plain words, no tags").text, "plain words, no tags");
        assert_eq!(read("1 < 2 and 3 > 2").text, "1 < 2 and 3 > 2");
        assert_eq!(read("<p>unclosed <b>bold").text, "unclosed bold");
    }

    #[test]
    fn a_script_that_never_closes_ends_the_page() {
        assert_eq!(read("<p>before</p><script>while(1){}").text, "before");
    }
}
