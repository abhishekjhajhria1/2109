//! What another app hands over when the reader shares something to 11x
//! (ADR-0102).
//!
//! The share sheet gives a surface two strings and nothing else: the text, and
//! sometimes a subject. What they *are* - a link to keep, or words to keep - is
//! decided here, once, so the phone and anything after it cannot disagree
//! about whether "Watch this: https://youtu.be/…" is a video.
//!
//! The share itself is the explicit user action rule 4 of `AGENTS.md` asks
//! for: the reader chose 11x in the system's sheet. Nothing here fetches the
//! page, reads it or guesses beyond the two strings.

use crate::op::CaptureKind;

/// What a share turned out to be.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Inbound {
    /// A link, to keep as a capture.
    Link {
        /// The address, as shared, with trailing punctuation removed.
        url: String,
        /// What to call it: the subject when there was one, else the words
        /// around the link, else the host.
        title: String,
        /// A video for the sites that are videos; otherwise a link kept
        /// without its body, which is what a bookmark is.
        kind: CaptureKind,
    },
    /// Words with no link in them, to keep as a note.
    Text(String),
    /// Nothing worth keeping - empty, or only whitespace.
    Nothing,
}

/// Hosts whose links are videos. The suffix matches subdomains (`m.`, `www.`).
const VIDEO_HOSTS: &[&str] = &["youtube.com", "youtu.be", "vimeo.com"];

/// Reads a share.
pub fn read(text: &str, subject: &str) -> Inbound {
    let text = text.trim();
    let subject = subject.trim();
    let Some(url) = first_link(text) else {
        return if text.is_empty() { Inbound::Nothing } else { Inbound::Text(text.to_owned()) };
    };
    let around = text.replace(&url, " ");
    let around = around.split_whitespace().collect::<Vec<_>>().join(" ");
    let around = around
        .trim_matches(|c: char| matches!(c, ':' | '-' | '.' | ',' | '|') || c.is_whitespace());
    let host = host_of(&url);
    let title = if !subject.is_empty() {
        subject.to_owned()
    } else if !around.is_empty() {
        around.to_owned()
    } else {
        host.clone()
    };
    let video = is_video(&url);
    Inbound::Link {
        url,
        title,
        kind: if video { CaptureKind::Video } else { CaptureKind::Bookmark },
    }
}

/// Whether an address is on one of the sites that are videos.
pub fn is_video(url: &str) -> bool {
    let host = host_of(url);
    VIDEO_HOSTS.iter().any(|v| host == *v || host.ends_with(&format!(".{v}")))
}

/// The first `http://` or `https://` address in `text`, without the
/// punctuation a sentence puts after it.
pub fn first_link(text: &str) -> Option<String> {
    let lower = text.to_ascii_lowercase();
    let at = match (lower.find("https://"), lower.find("http://")) {
        (Some(a), Some(b)) => a.min(b),
        (Some(a), None) | (None, Some(a)) => a,
        (None, None) => return None,
    };
    let rest = &text[at..];
    let end = rest
        .find(|c: char| c.is_whitespace() || c == '<' || c == '>' || c == '"')
        .unwrap_or(rest.len());
    let url = rest[..end].trim_end_matches(['.', ',', ';', ':', '!', '?', ')', ']', '\'']);
    let scheme_end = url.find("://").map_or(0, |i| i + 3);
    (url.len() > scheme_end).then(|| url.to_owned())
}

/// The host of an address, lowercased, without `www.`.
fn host_of(url: &str) -> String {
    let after = url.find("://").map_or(url, |i| &url[i + 3..]);
    let host = after.split(['/', '?', '#']).next().unwrap_or(after);
    let host = host.rsplit('@').next().unwrap_or(host);
    let host = host.split(':').next().unwrap_or(host).to_ascii_lowercase();
    host.strip_prefix("www.").map(str::to_owned).unwrap_or(host)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_page_shared_from_a_browser_is_a_link_named_by_its_subject() {
        assert_eq!(
            read(
                "https://en.wikipedia.org/wiki/Compound_interest",
                "Compound interest - Wikipedia"
            ),
            Inbound::Link {
                url: "https://en.wikipedia.org/wiki/Compound_interest".into(),
                title: "Compound interest - Wikipedia".into(),
                kind: CaptureKind::Bookmark,
            }
        );
    }

    #[test]
    fn a_video_is_a_video_whoever_shares_it() {
        let Inbound::Link { url, title, kind } =
            read("Watch this lecture: https://youtu.be/abc123.", "")
        else {
            panic!("a link")
        };
        assert_eq!(url, "https://youtu.be/abc123");
        assert_eq!(title, "Watch this lecture");
        assert_eq!(kind, CaptureKind::Video);
        let Inbound::Link { kind, .. } = read("https://m.youtube.com/watch?v=x", "") else {
            panic!("a link")
        };
        assert_eq!(kind, CaptureKind::Video);
        let Inbound::Link { kind, .. } = read("https://notyoutube.com/v", "") else {
            panic!("a link")
        };
        assert_eq!(kind, CaptureKind::Bookmark, "a lookalike host is not a video");
    }

    #[test]
    fn a_bare_link_is_named_by_its_host() {
        let Inbound::Link { title, .. } = read("  https://www.example.com/a/b?c=d  ", "")
        else {
            panic!("a link")
        };
        assert_eq!(title, "example.com");
    }

    #[test]
    fn words_with_no_link_are_text_and_nothing_is_nothing() {
        assert_eq!(
            read("Ratio is part to part.", ""),
            Inbound::Text("Ratio is part to part.".into())
        );
        assert_eq!(read("   ", "a subject"), Inbound::Nothing);
        assert_eq!(read("see http:// here", ""), Inbound::Text("see http:// here".into()));
    }

    #[test]
    fn the_first_link_loses_the_punctuation_after_it() {
        assert_eq!(first_link("(see https://a.test/x).").as_deref(), Some("https://a.test/x"));
        assert_eq!(
            first_link("HTTPS://A.test/Path?q=1, then").as_deref(),
            Some("HTTPS://A.test/Path?q=1")
        );
        assert_eq!(first_link("no link"), None);
    }
}
