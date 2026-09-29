//! Noticing a drift, only on the places the reader names (ADR-0099).
//!
//! The reader says where they drift - `youtube.com`, `reddit.com` - and after
//! how long they want to be told. The browser times one sitting on those
//! places and asks [`crate::session::Session::drift_notice`] whether to speak;
//! this module holds the three rules underneath that answer:
//!
//! - what a **place** is ([`place`]): a host, normalised, so what the reader
//!   typed and what the tab says can be compared at all;
//! - whether a tab's host **is** one ([`matches`]): the place or a subdomain of
//!   it, and nothing looser - `notyoutube.com` is not `youtube.com`;
//! - what is **said** ([`say`]): what is about to be lost first, in the
//!   reader's tone, and never a total, a streak or a judgement of the person.
//!
//! # Nothing here reads a clock or keeps a minute
//!
//! How long the sitting has run is an argument, the way ADR-0073 made health
//! data an argument: it arrives, is compared with the reader's threshold, and
//! is gone. No op records it, and nothing here could.

use crate::op::Tone;

/// The most places a reader can name. A list longer than this is not "where I
/// drift", it is the internet.
pub const MOST_PLACES: usize = 12;

/// The shortest and longest wait a reader can choose, in minutes.
pub const FEWEST_MINUTES: u32 = 10;
/// See [`FEWEST_MINUTES`].
pub const MOST_MINUTES: u32 = 120;

/// The wait when a reader has not chosen one.
pub const DEFAULT_MINUTES: u32 = 30;

/// Longest host we accept - the DNS limit is 253, and nobody drifts there.
const LONGEST: usize = 64;

/// What the reader wrote, as a place: a lowercase host with no scheme, no
/// path, no port and no `www.`, or `None` if it is not one.
///
/// Forgiving about what people paste (`https://www.YouTube.com/feed`), strict
/// about what comes out: letters, digits, hyphens and dots, at least one dot,
/// no empty label. `localhost` and bare words are refused - a place is
/// somewhere on the web.
pub fn place(input: &str) -> Option<String> {
    let mut s = input.trim().to_ascii_lowercase();
    if let Some(at) = s.find("://") {
        s = s[at + 3..].to_owned();
    }
    // Everything from the first path, query or fragment character on.
    if let Some(end) = s.find(['/', '?', '#']) {
        s.truncate(end);
    }
    // Credentials, then a port.
    if let Some(at) = s.rfind('@') {
        s = s[at + 1..].to_owned();
    }
    if let Some(colon) = s.find(':') {
        s.truncate(colon);
    }
    let s = s.trim_end_matches('.');
    let s = s.strip_prefix("www.").unwrap_or(s);
    if s.is_empty() || s.len() > LONGEST || !s.contains('.') {
        return None;
    }
    let labels_ok = s.split('.').all(|label| {
        !label.is_empty()
            && !label.starts_with('-')
            && !label.ends_with('-')
            && label.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-')
    });
    labels_ok.then(|| s.to_owned())
}

/// Whether a tab's `host` is the `place`: the same host, or one of its
/// subdomains. `m.youtube.com` is `youtube.com`; `notyoutube.com` is not.
pub fn matches(place: &str, host: &str) -> bool {
    let host = host.trim_end_matches('.').to_ascii_lowercase();
    host == place
        || host.len() > place.len()
            && host.ends_with(place)
            && host.as_bytes()[host.len() - place.len() - 1] == b'.'
}

/// A notice for one sitting, as [`crate::session::Session::drift_notice`]
/// composes it.
#[derive(Clone, Debug, PartialEq)]
pub struct Notice {
    /// The sentence.
    pub said: String,
    /// The concept it leads with, when one is slipping - where a click goes.
    pub concept: Option<crate::ids::ConceptId>,
    /// The reader's own name for the place, as they wrote it.
    pub place: String,
}

/// What the reader's attention is costing, as the core can prove it - the
/// thing a notice leads with.
#[derive(Clone, Debug, PartialEq)]
pub enum Stake {
    /// A concept they knew is slipping, and this many due cards would hold it.
    Slipping {
        /// Its name, from the lexicon.
        name: String,
        /// Due cards about it. Zero is still worth saying: one review of
        /// anything on it would help.
        cards: usize,
    },
    /// Nothing is slipping, but cards are due.
    Due {
        /// How many.
        cards: usize,
        /// Roughly how long, as the queue estimates it.
        minutes: u32,
    },
    /// Nothing is at stake. The time is theirs, and the notice says only the
    /// time, because the reader asked to be told.
    Nothing,
}

/// The notice, in words.
///
/// **Leads with what is about to be lost**, never with the minutes: the
/// minutes are why the notice came, the stake is why it is worth closing the
/// tab. [`Tone::Roast`] may be rude about the feed and never about the person,
/// the rule every other sentence the companion writes keeps. No totals, no
/// "again", no counting of sittings - each notice stands alone.
pub fn say(place: &str, minutes: u32, stake: &Stake, tone: Tone) -> String {
    let time = if minutes >= 60 {
        let hours = minutes / 60;
        let rest = minutes % 60;
        match (hours, rest) {
            (1, 0) => "An hour".to_owned(),
            (1, r) => format!("An hour and {r} minutes"),
            (h, 0) => format!("{h} hours"),
            (h, r) => format!("{h} hours and {r} minutes"),
        }
    } else {
        format!("{minutes} minutes")
    };
    let cards = |n: usize| if n == 1 { "1 card".to_owned() } else { format!("{n} cards") };
    match stake {
        Stake::Slipping { name, cards: 0 } => match tone {
            Tone::Plain => format!("{name} is slipping. {time} on {place} so far."),
            Tone::Warm => {
                format!("{name} is starting to fade - a few minutes on it would hold it. {time} on {place} so far.")
            }
            Tone::Roast => {
                format!("{name} is quietly leaving your head while {place} gets its {time}.")
            }
        },
        Stake::Slipping { name, cards: n } => {
            let n = cards(*n);
            match tone {
                Tone::Plain => {
                    format!("{name} is slipping - {n} would hold it. {time} on {place} so far.")
                }
                Tone::Warm => {
                    format!("{name} is starting to fade, and {n} would hold it. {time} on {place} - maybe a good place to stop?")
                }
                Tone::Roast => {
                    format!("{time} on {place}. Meanwhile {name} is leaving, and {n} would stop it.")
                }
            }
        }
        Stake::Due { cards: n, minutes: m } => {
            let n = cards(*n);
            match tone {
                Tone::Plain => format!("{time} on {place}. {n} due, about {m} minutes."),
                Tone::Warm => {
                    format!("{time} on {place}. {n} are waiting whenever you are ready - about {m} minutes.")
                }
                Tone::Roast => {
                    format!("{time} on {place}. {n} due, {m} minutes. The feed will still be there after.")
                }
            }
        }
        Stake::Nothing => {
            match tone {
                Tone::Plain => format!("{time} on {place}. Nothing is slipping."),
                Tone::Warm => {
                    format!("{time} on {place}. Nothing is slipping - if this is a rest, it is yours.")
                }
                Tone::Roast => {
                    format!("{time} on {place}. Nothing is slipping, so this one is on you.")
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_place_is_the_host_whatever_was_pasted() {
        assert_eq!(place("youtube.com").as_deref(), Some("youtube.com"));
        assert_eq!(
            place("  https://www.YouTube.com/feed?x=1#top ").as_deref(),
            Some("youtube.com")
        );
        assert_eq!(place("http://user:pw@reddit.com:443/r/all").as_deref(), Some("reddit.com"));
        assert_eq!(place("news.ycombinator.com/").as_deref(), Some("news.ycombinator.com"));
        assert_eq!(place("x.com.").as_deref(), Some("x.com"));
    }

    #[test]
    fn a_word_that_is_not_a_host_is_no_place() {
        for bad in
            ["", "   ", "youtube", "localhost", "you tube.com", "-bad.com", "a..com", "é.com"]
        {
            assert_eq!(place(bad), None, "{bad:?}");
        }
        assert_eq!(place(&format!("{}.com", "a".repeat(70))), None);
    }

    #[test]
    fn a_subdomain_matches_and_a_lookalike_does_not() {
        assert!(matches("youtube.com", "youtube.com"));
        assert!(matches("youtube.com", "m.youtube.com"));
        assert!(matches("youtube.com", "WWW.YouTube.com."));
        assert!(!matches("youtube.com", "notyoutube.com"));
        assert!(!matches("youtube.com", "youtube.com.evil.test"));
        assert!(!matches("reddit.com", "youtube.com"));
    }

    #[test]
    fn it_leads_with_what_is_about_to_be_lost() {
        let slipping = Stake::Slipping { name: "Ratios".into(), cards: 3 };
        for tone in [Tone::Plain, Tone::Warm, Tone::Roast] {
            let said = say("youtube.com", 34, &slipping, tone);
            assert!(said.contains("Ratios"), "{said}");
            assert!(said.contains("3 cards"), "{said}");
            assert!(said.contains("34 minutes on youtube.com"), "{said}");
        }
        assert!(say("youtube.com", 34, &slipping, Tone::Plain).starts_with("Ratios"));
    }

    #[test]
    fn it_never_counts_the_reader() {
        // No total, no streak, no "again", no "today alone" - each notice
        // stands alone (ADR-0099 section 6).
        for stake in [
            Stake::Slipping { name: "Ratios".into(), cards: 1 },
            Stake::Slipping { name: "Ratios".into(), cards: 0 },
            Stake::Due { cards: 12, minutes: 6 },
            Stake::Nothing,
        ] {
            for tone in [Tone::Plain, Tone::Warm, Tone::Roast] {
                let said = say("reddit.com", 45, &stake, tone).to_lowercase();
                for word in ["again", "streak", "total", "this week", "today alone", "waste"] {
                    assert!(!said.contains(word), "{said:?} says {word:?}");
                }
            }
        }
    }

    #[test]
    fn an_hour_is_said_as_one() {
        assert!(say("x.com", 60, &Stake::Nothing, Tone::Plain).starts_with("An hour on x.com"));
        assert!(say("x.com", 75, &Stake::Nothing, Tone::Plain)
            .starts_with("An hour and 15 minutes"));
        assert!(say("x.com", 125, &Stake::Nothing, Tone::Plain)
            .starts_with("2 hours and 5 minutes"));
        assert!(say("x.com", 1, &Stake::Due { cards: 1, minutes: 1 }, Tone::Plain)
            .contains("1 card due"));
    }
}
