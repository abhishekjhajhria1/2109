//! The bookmark exports readers arrive with (ADR-0127): Pocket, Raindrop and
//! Instapaper, and any browser's bookmarks file.
//!
//! Pure and deterministic: the text of the file in, the links out, in the
//! order the file holds them. **Nothing is fetched here or because of this** -
//! an import of four hundred links is four hundred bookmarks, and a page's
//! words are read only when the reader opens it (ADR-0115), so an import never
//! fires hundreds of requests.
//!
//! # Formats
//!
//! - **CSV with a header row** naming a `url` column, and a `title` column
//!   when there is one: Pocket (`title,url,time_added,tags,status`), Raindrop
//!   (`id,title,note,excerpt,url,folder,tags,created,...`) and Instapaper
//!   (`URL,Title,Selection,Folder,Timestamp`) all do.
//! - **The Netscape bookmark file** every browser, Raindrop and Pocket's old
//!   export write: `<A HREF="...">Title</A>`.
//!
//! A row that is not an `http` or `https` address is counted as unreadable,
//! never guessed at, and never stops the rest.

use crate::inbound;

/// The most links one import takes. A library bigger than this is imported
/// in parts, and the cut is said.
pub const MOST: usize = 5_000;

/// One link from an export.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Bookmark {
    /// The address, as the file holds it.
    pub url: String,
    /// What the file calls it, or the host when it calls it nothing.
    pub title: String,
    /// Whether it is on a site that is videos.
    pub video: bool,
}

/// What a file held.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Export {
    /// Which export it looks like: `pocket`, `raindrop`, `instapaper`,
    /// `bookmarks` (an HTML bookmarks file) or `csv`; `unknown` when it is
    /// none of them.
    pub format: &'static str,
    /// Every link, each once, in file order, at most [`MOST`].
    pub links: Vec<Bookmark>,
    /// Rows that were not a link this can keep.
    pub unreadable: usize,
    /// Links past [`MOST`], left for another import.
    pub left: usize,
}

/// Reads an export.
pub fn read(text: &str) -> Export {
    let text = text.trim_start_matches('\u{feff}');
    let (format, rows, unreadable) = if looks_like_html(text) {
        let (rows, unreadable) = html_links(text);
        ("bookmarks", rows, unreadable)
    } else {
        csv_links(text)
    };
    let mut links: Vec<Bookmark> = Vec::new();
    let mut unreadable = unreadable;
    for (url, title) in rows {
        let url = url.trim().to_owned();
        let lower = url.to_ascii_lowercase();
        if !(lower.starts_with("https://") || lower.starts_with("http://")) || url.contains(' ')
        {
            unreadable += 1;
            continue;
        }
        if links.iter().any(|b| b.url == url) {
            continue;
        }
        let title = title.split_whitespace().collect::<Vec<_>>().join(" ");
        let title = if title.is_empty() { host(&url) } else { title };
        links.push(Bookmark { video: inbound::is_video(&url), url, title });
    }
    let left = links.len().saturating_sub(MOST);
    links.truncate(MOST);
    Export { format, links, unreadable, left }
}

fn host(url: &str) -> String {
    let after = url.find("://").map_or(url, |i| &url[i + 3..]);
    let host = after.split(['/', '?', '#']).next().unwrap_or(after);
    host.trim_start_matches("www.").to_owned()
}

fn looks_like_html(text: &str) -> bool {
    let head: String = text.chars().take(2_000).collect::<String>().to_ascii_lowercase();
    head.contains("<!doctype netscape-bookmark")
        || head.contains("<dl")
        || head.contains("<a href")
        || head.contains("<html")
}

/// Every `<a href="...">title</a>`, and how many anchors had no address.
fn html_links(text: &str) -> (Vec<(String, String)>, usize) {
    let lower = text.to_ascii_lowercase();
    let mut out = Vec::new();
    let mut unreadable = 0;
    let mut from = 0;
    while let Some(at) = lower[from..].find("<a ") {
        let start = from + at;
        let Some(close) = lower[start..].find('>') else { break };
        let tag = &text[start..start + close];
        let body_from = start + close + 1;
        let body_to = lower[body_from..].find("</a>").map_or(text.len(), |i| body_from + i);
        from = body_to;
        match attribute(tag, "href") {
            Some(href) => {
                out.push((entities(&href), entities(&strip_tags(&text[body_from..body_to]))))
            }
            None => unreadable += 1,
        }
    }
    (out, unreadable)
}

/// An attribute's value, quoted with `"` or `'`, case-insensitive name.
fn attribute(tag: &str, name: &str) -> Option<String> {
    let lower = tag.to_ascii_lowercase();
    let mut from = 0;
    while let Some(at) = lower[from..].find(name) {
        let i = from + at;
        from = i + name.len();
        let before_ok = i == 0 || lower.as_bytes()[i - 1].is_ascii_whitespace();
        let rest = lower[from..].trim_start();
        if !before_ok || !rest.starts_with('=') {
            continue;
        }
        let eq = from + (lower[from..].len() - rest.len());
        let value = tag[eq + 1..].trim_start();
        let quote = value.chars().next()?;
        if quote == '"' || quote == '\'' {
            let inner = &value[1..];
            return inner.find(quote).map(|end| inner[..end].to_owned());
        }
        return value.split(|c: char| c.is_whitespace()).next().map(str::to_owned);
    }
    None
}

fn strip_tags(text: &str) -> String {
    let mut out = String::new();
    let mut inside = false;
    for c in text.chars() {
        match c {
            '<' => inside = true,
            '>' => inside = false,
            c if !inside => out.push(c),
            _ => {}
        }
    }
    out
}

fn entities(text: &str) -> String {
    text.replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&#x27;", "'")
        .replace("&apos;", "'")
        .replace("&nbsp;", " ")
        .replace("&amp;", "&")
}

/// The url and title of every row, which export it looks like, and how many
/// rows had no address.
fn csv_links(text: &str) -> (&'static str, Vec<(String, String)>, usize) {
    let mut rows = csv_rows(text).into_iter();
    let Some(header) = rows.next() else { return ("unknown", Vec::new(), 0) };
    let names: Vec<String> = header.iter().map(|h| h.trim().to_ascii_lowercase()).collect();
    let column = |name: &str| names.iter().position(|h| h == name);
    let Some(url) = column("url") else { return ("unknown", Vec::new(), 0) };
    let title = column("title");
    let format = if column("time_added").is_some() {
        "pocket"
    } else if column("excerpt").is_some() && column("folder").is_some() {
        "raindrop"
    } else if column("selection").is_some() {
        "instapaper"
    } else {
        "csv"
    };
    let mut out = Vec::new();
    let mut unreadable = 0;
    for row in rows {
        if row.iter().all(|cell| cell.trim().is_empty()) {
            continue;
        }
        match row.get(url) {
            Some(address) if !address.trim().is_empty() => {
                let name = title.and_then(|t| row.get(t)).cloned().unwrap_or_default();
                out.push((address.clone(), name));
            }
            _ => unreadable += 1,
        }
    }
    (format, out, unreadable)
}

/// RFC 4180 rows: quoted cells may hold commas, doubled quotes and newlines.
fn csv_rows(text: &str) -> Vec<Vec<String>> {
    let mut rows = Vec::new();
    let mut row: Vec<String> = Vec::new();
    let mut cell = String::new();
    let mut quoted = false;
    let mut chars = text.chars().peekable();
    while let Some(c) = chars.next() {
        if quoted {
            match c {
                '"' if chars.peek() == Some(&'"') => {
                    cell.push('"');
                    chars.next();
                }
                '"' => quoted = false,
                c => cell.push(c),
            }
            continue;
        }
        match c {
            '"' if cell.is_empty() => quoted = true,
            ',' => row.push(std::mem::take(&mut cell)),
            '\r' => {}
            '\n' => {
                row.push(std::mem::take(&mut cell));
                rows.push(std::mem::take(&mut row));
            }
            c => cell.push(c),
        }
    }
    if !cell.is_empty() || !row.is_empty() {
        row.push(cell);
        rows.push(row);
    }
    rows
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_pocket_export_is_its_links_in_order_each_once() {
        let file = "title,url,time_added,tags,status\n\
                    \"Ratios, explained\",https://example.com/ratios,1700000000,gmat,unread\n\
                    ,https://www.example.org/a,1700000001,,archive\n\
                    Again,https://example.com/ratios,1700000002,,unread\n\
                    Broken,not a link,1700000003,,unread\n";
        let export = read(file);
        assert_eq!(export.format, "pocket");
        let urls: Vec<&str> = export.links.iter().map(|b| b.url.as_str()).collect();
        assert_eq!(urls, vec!["https://example.com/ratios", "https://www.example.org/a"]);
        assert_eq!(export.links[0].title, "Ratios, explained");
        assert_eq!(export.links[1].title, "example.org", "no title: the host");
        assert_eq!(export.unreadable, 1);
        assert_eq!(export.left, 0);
    }

    #[test]
    fn raindrop_and_instapaper_are_told_apart_by_their_columns() {
        let raindrop = "id,title,note,excerpt,url,folder,tags,created\n\
                        1,A talk,,\"Line one\nline two\",https://youtu.be/x,Unsorted,,2024-01-01\n";
        let export = read(raindrop);
        assert_eq!(export.format, "raindrop");
        assert_eq!(export.links.len(), 1, "a quoted newline is not a new row");
        assert!(export.links[0].video);

        let instapaper = "URL,Title,Selection,Folder,Timestamp\r\n\
                          https://example.com/b,\"He said \"\"hi\"\"\",,Unread,1700000000\r\n";
        let export = read(instapaper);
        assert_eq!(export.format, "instapaper");
        assert_eq!(export.links[0].title, "He said \"hi\"");
    }

    #[test]
    fn a_browser_bookmarks_file_is_its_anchors() {
        let file = "<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<DL><p>\n\
                    <DT><A HREF=\"https://example.com/q?a=1&amp;b=2\" ADD_DATE=\"1\">Q &amp; A</A>\n\
                    <DT><A NAME=\"x\">No address</A>\n\
                    <DT><a href='https://example.com/c'><b>Bold</b> title</a>\n</DL>";
        let export = read(file);
        assert_eq!(export.format, "bookmarks");
        assert_eq!(export.links.len(), 2);
        assert_eq!(export.links[0].url, "https://example.com/q?a=1&b=2");
        assert_eq!(export.links[0].title, "Q & A");
        assert_eq!(export.links[1].title, "Bold title");
        assert_eq!(export.unreadable, 1);
    }

    #[test]
    fn a_file_that_is_no_export_is_nothing_and_never_a_panic() {
        for junk in ["", "\u{feff}", "just words", "a,b\n1,2\n", "<a href", "\"unclosed"] {
            let export = read(junk);
            assert!(export.links.is_empty(), "{junk:?}");
        }
        assert_eq!(read("just words").format, "unknown");
    }

    #[test]
    fn a_library_past_the_cut_is_cut_and_says_so() {
        let mut file = String::from("url\n");
        for n in 0..MOST + 3 {
            file.push_str(&format!("https://example.com/{n}\n"));
        }
        let export = read(&file);
        assert_eq!(export.links.len(), MOST);
        assert_eq!(export.left, 3);
    }
}
