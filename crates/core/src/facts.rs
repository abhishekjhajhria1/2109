//! Facts in what a reader hands over: a screenshot, a photo, a PDF (plan step
//! M33, ADR-0151).
//!
//! A screenshot of a class group says *"Assignment 3 due Fri 11:59 pm, submit
//! at forms.gle/abc"*; a fee notice says *"Rs. 12,500 by 30 Nov, call
//! 98765 43210"*; an admit card says *"Roll No: 21BCS1234"*. The words are
//! already read on the phone (ML Kit). This finds the things in them a person
//! does something with, so the review can offer *Remind me*, *Open*, *Call*
//! or *Copy* beside each - and nothing more.
//!
//! # Rules, not a model
//!
//! Every fact here is found by spelling and position, the way dates are
//! (ADR-0111): a link starts with `https://`, `www.` or a host students meet
//! every week; an Indian mobile number is ten digits starting 6 to 9; an
//! amount has a currency mark; a roll number follows the words *Roll No*. The
//! same words give the same facts on every phone, and every fact can be
//! checked by eye against the line it came from.
//!
//! # What is never offered
//!
//! **One-time passwords, verification codes and card numbers** are recognised
//! only so they are left out: a line that speaks of an OTP, a PIN or a
//! password gives no facts at all, and a run of digits that passes the card
//! check is blanked before anything else reads the line. [`Facts::withheld`]
//! counts them so the review can say one was left out. A twelve-digit number
//! grouped four, four, four (how an Aadhaar number is written) is never read
//! as a phone number.
//!
//! # Nothing is kept
//!
//! Facts are read from words the review already holds, and are not stored:
//! the reader's tap (a task, a calendar entry, Keep) is what writes anything.
//! Pure and clock-free but for the instant the words are dated by.

use crate::dates::{self, FoundDate};
use crate::time::Now;

/// The most facts of one kind offered from one page.
pub const MOST: usize = 8;

/// The longest title proposed, in characters.
const LONGEST_TITLE: usize = 70;

/// What kind of page a link opens, from its address alone.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum LinkKind {
    /// A form to fill: Google Forms, Microsoft Forms, Typeform.
    Form,
    /// A call to join: Meet, Zoom, Teams.
    Meeting,
    /// A document, a sheet, slides or a shared folder.
    Document,
    /// A video.
    Video,
    /// Anything else.
    Page,
}

impl LinkKind {
    /// The boundary's word for it.
    pub const fn word(self) -> &'static str {
        match self {
            Self::Form => "form",
            Self::Meeting => "meeting",
            Self::Document => "document",
            Self::Video => "video",
            Self::Page => "page",
        }
    }
}

/// One thing in the words a person may act on.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Fact {
    /// A web address, made whole (`https://` added to a bare one).
    Link {
        /// Where it goes, always `http://` or `https://`.
        url: String,
        /// The host it really reaches - after any `user@` trick - so the
        /// review can show it.
        host: String,
        /// What it opens.
        kind: LinkKind,
    },
    /// A phone number.
    Phone {
        /// As written.
        said: String,
        /// For the dialler: `+91` and ten digits, or `+` and the digits given.
        dial: String,
    },
    /// An email address.
    Email {
        /// The address, its domain in lower case.
        address: String,
    },
    /// An amount of money.
    Amount {
        /// As written: `Rs. 12,500`.
        said: String,
        /// In the currency's hundredths: 1250000 for twelve thousand five
        /// hundred rupees.
        minor: u64,
        /// `INR`, `USD`, `EUR` or `GBP`.
        currency: &'static str,
    },
    /// A number a student is asked for again and again: an application,
    /// roll, registration or enrolment number, a PNR, a booking or order id.
    Reference {
        /// What it is, worded: `Roll number`.
        label: &'static str,
        /// The number itself.
        value: String,
    },
    /// A postal address: a line holding a six-digit PIN code.
    Address {
        /// The line, with the line before it when that one runs on into it.
        line: String,
    },
}

/// Everything found in one page of words.
#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Facts {
    /// A title for the page: its first heading-like line, when it has one.
    pub title: Option<String>,
    /// Dates and deadlines, read exactly as a note's are (ADR-0111).
    pub dates: Vec<FoundDate>,
    /// The rest, in kind order: references, links, phones, emails, amounts,
    /// addresses.
    pub facts: Vec<Fact>,
    /// One-time codes and card numbers that were left out.
    pub withheld: usize,
}

/// Reads the facts in `text`, dated `now` for words like *tomorrow*.
pub fn read(text: &str, now: Now, utc_offset_minutes: i16) -> Facts {
    let mut withheld = 0;
    let mut kept_lines: Vec<String> = Vec::new();
    for raw in text.lines() {
        let line = raw.split_whitespace().collect::<Vec<_>>().join(" ");
        if line.is_empty() {
            continue;
        }
        if is_secret(&line) {
            withheld += 1;
            continue;
        }
        let (clean, cards) = blank_cards(&line);
        withheld += cards;
        kept_lines.push(clean);
    }

    let mut references = Vec::new();
    let mut links = Vec::new();
    let mut phones = Vec::new();
    let mut emails = Vec::new();
    let mut amounts = Vec::new();
    let mut addresses = Vec::new();

    for (index, line) in kept_lines.iter().enumerate() {
        // References first, and blanked: a PNR is ten digits and would read
        // as a phone number.
        let (line, found) = take_references(line);
        push_new(&mut references, found);
        let (line, found) = take_links(&line);
        push_new(&mut links, found);
        push_new(&mut emails, emails_in(&line));
        let (line, found) = take_amounts(&line);
        push_new(&mut amounts, found);
        push_new(&mut phones, phones_in(&line));
        if let Some(address) = address_at(&kept_lines, index, &line) {
            push_new(&mut addresses, vec![address]);
        }
    }

    let dated = kept_lines.join("\n");
    let dates = dates::find_in(&[(now.instant(), dated)], utc_offset_minutes);

    let facts = [references, links, phones, emails, amounts, addresses]
        .into_iter()
        .flat_map(|kind| kind.into_iter().take(MOST))
        .collect();

    Facts { title: title_of(&kept_lines), dates, facts, withheld }
}

fn push_new(into: &mut Vec<Fact>, found: Vec<Fact>) {
    for fact in found {
        if !into.contains(&fact) {
            into.push(fact);
        }
    }
}

// ---- What is left out ---------------------------------------------------------

/// Words that mark a line as carrying a secret. Matched as whole words or
/// phrases, case-blind.
const SECRET: [&str; 10] = [
    "otp",
    "one time password",
    "one-time password",
    "verification code",
    "security code",
    "passcode",
    "password",
    "cvv",
    "pin is",
    "upi pin",
];

fn is_secret(line: &str) -> bool {
    let lower = line.to_lowercase();
    SECRET.iter().any(|word| has_word(&lower, word))
}

/// Whether `phrase` stands in `haystack` with no letter or digit on either
/// side.
fn has_word(haystack: &str, phrase: &str) -> bool {
    let mut from = 0;
    while let Some(at) = haystack[from..].find(phrase) {
        let start = from + at;
        let end = start + phrase.len();
        let before = haystack[..start].chars().next_back();
        let after = haystack[end..].chars().next();
        if !before.is_some_and(char::is_alphanumeric)
            && !after.is_some_and(char::is_alphanumeric)
        {
            return true;
        }
        from = end;
    }
    false
}

/// Blanks every run of 13 to 19 digits (spaces and hyphens allowed between)
/// that passes the Luhn check a card number carries, and counts them.
fn blank_cards(line: &str) -> (String, usize) {
    let chars: Vec<char> = line.chars().collect();
    let mut out = chars.clone();
    let mut count = 0;
    let mut i = 0;
    while i < chars.len() {
        if !chars[i].is_ascii_digit() || (i > 0 && chars[i - 1].is_alphanumeric()) {
            i += 1;
            continue;
        }
        let mut j = i;
        let mut digits = Vec::new();
        while j < chars.len()
            && (chars[j].is_ascii_digit() || chars[j] == ' ' || chars[j] == '-')
        {
            if let Some(d) = chars[j].to_digit(10) {
                digits.push(d);
            }
            j += 1;
        }
        let mut end = j;
        while end > i && !chars[end - 1].is_ascii_digit() {
            end -= 1;
        }
        if (13..=19).contains(&digits.len()) && luhn(&digits) {
            for c in &mut out[i..end] {
                *c = ' ';
            }
            count += 1;
        }
        i = j.max(i + 1);
    }
    (out.into_iter().collect(), count)
}

fn luhn(digits: &[u32]) -> bool {
    let sum: u32 = digits
        .iter()
        .rev()
        .enumerate()
        .map(|(n, &d)| {
            if n % 2 == 1 {
                let doubled = d * 2;
                if doubled > 9 {
                    doubled - 9
                } else {
                    doubled
                }
            } else {
                d
            }
        })
        .sum();
    sum % 10 == 0
}

// ---- References ---------------------------------------------------------------

/// The words before a number students are asked for, and what it is called.
/// Longest first, so *registration number* wins over *registration*.
const REFERENCES: [(&str, &str); 24] = [
    ("application number", "Application number"),
    ("application no", "Application number"),
    ("application id", "Application number"),
    ("registration number", "Registration number"),
    ("registration no", "Registration number"),
    ("registration id", "Registration number"),
    ("enrollment number", "Enrolment number"),
    ("enrolment number", "Enrolment number"),
    ("enrollment no", "Enrolment number"),
    ("enrolment no", "Enrolment number"),
    ("roll number", "Roll number"),
    ("roll no", "Roll number"),
    ("reg no", "Registration number"),
    ("transaction id", "Transaction ID"),
    ("reference number", "Reference number"),
    ("reference no", "Reference number"),
    ("ref no", "Reference number"),
    ("tracking number", "Tracking number"),
    ("tracking id", "Tracking number"),
    ("booking id", "Booking ID"),
    ("order id", "Order ID"),
    ("ticket no", "Ticket number"),
    ("pnr", "PNR"),
    ("utr", "UTR"),
];

/// Finds each reference in `line` and blanks its number.
fn take_references(line: &str) -> (String, Vec<Fact>) {
    let lower = line.to_lowercase();
    let mut out: Vec<char> = line.chars().collect();
    let mut found = Vec::new();
    // Byte offsets in `lower` match `line` only while both are the same
    // length, which holds for the ASCII labels matched here; a line whose
    // lower-casing changes length is read without references.
    if lower.len() != line.len() {
        return (line.to_owned(), found);
    }
    // Every label where it stands, the longest first at any one place.
    let mut at_place: std::collections::BTreeMap<usize, (&str, &'static str)> =
        std::collections::BTreeMap::new();
    for (label, name) in REFERENCES {
        for at in occurrences(&lower, label) {
            at_place.entry(at).or_insert((label, name));
        }
    }
    let mut taken_until = 0;
    for (label_at, (label, name)) in at_place {
        if label_at < taken_until {
            continue;
        }
        let mut at = label_at + label.len();
        // The joiners between a label and its number.
        let bytes = line.as_bytes();
        while at < bytes.len() && matches!(bytes[at], b'.' | b':' | b'#' | b'-' | b' ' | b'=') {
            at += 1;
        }
        let start = at;
        while at < bytes.len()
            && (bytes[at].is_ascii_alphanumeric() || bytes[at] == b'/' || bytes[at] == b'-')
        {
            at += 1;
        }
        let value = line[start..at].trim_end_matches(['-', '/']);
        let length = value.len();
        if (4..=24).contains(&length) && value.bytes().any(|b| b.is_ascii_digit()) {
            found.push(Fact::Reference { label: name, value: value.to_owned() });
            let first = line[..start].chars().count();
            let count = value.chars().count();
            for c in &mut out[first..first + count] {
                *c = ' ';
            }
            taken_until = start + length;
        }
    }
    (out.into_iter().collect(), found)
}

/// Where `word` stands on its own in `haystack`.
fn occurrences(haystack: &str, word: &str) -> Vec<usize> {
    let mut all = Vec::new();
    let mut from = 0;
    while let Some(at) = haystack[from..].find(word) {
        let start = from + at;
        let end = start + word.len();
        let before = haystack[..start].chars().next_back();
        let after = haystack[end..].chars().next();
        if !before.is_some_and(char::is_alphanumeric)
            && !after.is_some_and(char::is_alphanumeric)
        {
            all.push(start);
        }
        from = end;
    }
    all
}

// ---- Links ----------------------------------------------------------------------

/// Hosts a bare address is recognised by, with no `https://` or `www.`.
const BARE_HOSTS: [&str; 16] = [
    "forms.gle/",
    "bit.ly/",
    "meet.google.com/",
    "zoom.us/",
    "docs.google.com/",
    "drive.google.com/",
    "youtu.be/",
    "youtube.com/",
    "t.me/",
    "wa.me/",
    "chat.whatsapp.com/",
    "teams.microsoft.com/",
    "teams.live.com/",
    "forms.office.com/",
    "linktr.ee/",
    "classroom.google.com/",
];

/// Finds each link in `line` and blanks it, so its digits are nobody's phone.
fn take_links(line: &str) -> (String, Vec<Fact>) {
    let mut found = Vec::new();
    let mut rest = String::with_capacity(line.len());
    for (n, token) in line.split(' ').enumerate() {
        if n > 0 {
            rest.push(' ');
        }
        match link_of(token) {
            Some(fact) => {
                found.push(fact);
                rest.push_str(&" ".repeat(token.chars().count()));
            }
            None => rest.push_str(token),
        }
    }
    (rest, found)
}

fn link_of(token: &str) -> Option<Fact> {
    let trimmed = token
        .trim_start_matches(['(', '[', '<', '"', '\'', '“', '‘'])
        .trim_end_matches(['.', ',', ';', ':', '!', '?', ')', ']', '>', '"', '\'', '”', '’']);
    let lower = trimmed.to_lowercase();
    let url = if lower.starts_with("https://") || lower.starts_with("http://") {
        trimmed.to_owned()
    } else if lower.starts_with("www.") || BARE_HOSTS.iter().any(|host| lower.starts_with(host))
    {
        format!("https://{trimmed}")
    } else {
        return None;
    };
    let after_scheme = url.split_once("://").map_or("", |(_, rest)| rest);
    let authority = after_scheme.split(['/', '?', '#']).next().unwrap_or("");
    // `https://google.com@evil.example` reaches evil.example: show that.
    let host = authority
        .rsplit('@')
        .next()
        .unwrap_or("")
        .split(':')
        .next()
        .unwrap_or("")
        .to_lowercase();
    let tld = host.rsplit('.').next().unwrap_or("");
    let valid = host.contains('.')
        && tld.len() >= 2
        && tld.chars().all(|c| c.is_ascii_alphabetic())
        && host.chars().all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '-');
    if !valid {
        return None;
    }
    let path = after_scheme[authority.len()..].to_lowercase();
    let kind = kind_of(&host, &path);
    Some(Fact::Link { url, host, kind })
}

fn kind_of(host: &str, path: &str) -> LinkKind {
    let host = host.trim_start_matches("www.");
    if host == "forms.gle"
        || host == "forms.office.com"
        || host.ends_with("typeform.com")
        || (host == "docs.google.com" && path.starts_with("/forms"))
    {
        LinkKind::Form
    } else if host == "meet.google.com"
        || host == "zoom.us"
        || host.ends_with(".zoom.us")
        || host == "teams.microsoft.com"
        || host == "teams.live.com"
    {
        LinkKind::Meeting
    } else if host == "docs.google.com"
        || host == "drive.google.com"
        || host.ends_with("onedrive.live.com")
        || host.ends_with("dropbox.com")
        || host.ends_with("sharepoint.com")
    {
        LinkKind::Document
    } else if host == "youtube.com" || host == "m.youtube.com" || host == "youtu.be" {
        LinkKind::Video
    } else {
        LinkKind::Page
    }
}

// ---- Emails ---------------------------------------------------------------------

fn emails_in(line: &str) -> Vec<Fact> {
    line.split(|c: char| c.is_whitespace() || c == ',' || c == ';')
        .filter_map(|token| {
            let token = token
                .trim_start_matches(['(', '[', '<', '"', '\''])
                .trim_end_matches(['.', ')', ']', '>', '"', '\'', ':', '!', '?']);
            let (local, domain) = token.split_once('@')?;
            if domain.contains('@') || local.is_empty() {
                return None;
            }
            let local_ok =
                local.chars().all(|c| c.is_ascii_alphanumeric() || "._%+-".contains(c));
            let domain = domain.to_lowercase();
            let tld = domain.rsplit('.').next().unwrap_or("");
            let domain_ok = domain.contains('.')
                && tld.len() >= 2
                && tld.chars().all(|c| c.is_ascii_alphabetic())
                && domain.chars().all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '-')
                && !domain.starts_with('.')
                && !domain.contains("..");
            (local_ok && domain_ok)
                .then(|| Fact::Email { address: format!("{local}@{domain}") })
        })
        .collect()
}

// ---- Amounts ---------------------------------------------------------------------

/// Currency marks written before an amount, longest first, with the code.
const BEFORE: [(&str, &str); 10] = [
    ("rs.", "INR"),
    ("inr", "INR"),
    ("rs", "INR"),
    ("₹", "INR"),
    ("usd", "USD"),
    ("$", "USD"),
    ("eur", "EUR"),
    ("€", "EUR"),
    ("gbp", "GBP"),
    ("£", "GBP"),
];

/// Finds each amount in `line` and blanks it.
fn take_amounts(line: &str) -> (String, Vec<Fact>) {
    let chars: Vec<char> = line.chars().collect();
    let lower: Vec<char> = line.to_lowercase().chars().collect();
    let mut out = chars.clone();
    let mut found = Vec::new();
    if lower.len() != chars.len() {
        return (line.to_owned(), found);
    }
    let mut i = 0;
    while i < chars.len() {
        let mut matched = None;
        for (mark, code) in BEFORE {
            let mark: Vec<char> = mark.chars().collect();
            let fits = lower[i..].starts_with(&mark);
            let alphabetic = mark[0].is_alphabetic();
            let clear_before = i == 0 || !chars[i - 1].is_alphanumeric();
            if fits && (!alphabetic || clear_before) {
                matched = Some((mark.len(), code));
                break;
            }
        }
        let Some((mark_len, code)) = matched else {
            i += 1;
            continue;
        };
        let mut j = i + mark_len;
        while j < chars.len() && (chars[j] == ' ' || chars[j] == '.') && j < i + mark_len + 2 {
            j += 1;
        }
        let number_at = j;
        while j < chars.len() && (chars[j].is_ascii_digit() || chars[j] == ',') {
            j += 1;
        }
        if j < chars.len()
            && chars[j] == '.'
            && chars.get(j + 1).is_some_and(char::is_ascii_digit)
        {
            j += 1;
            while j < chars.len() && chars[j].is_ascii_digit() {
                j += 1;
            }
        }
        let number: String =
            chars[number_at..j].iter().collect::<String>().trim_end_matches(',').to_owned();
        if let Some(minor) = minor_of(&number) {
            let end = number_at + number.chars().count();
            let said: String = chars[i..end].iter().collect();
            found.push(Fact::Amount { said: said.trim().to_owned(), minor, currency: code });
            for c in &mut out[i..end] {
                *c = ' ';
            }
            i = end;
        } else {
            i += mark_len;
        }
    }
    // `500/-`, the way Indian notices write rupees.
    let text: String = out.iter().collect();
    let mut rest = text.clone();
    for (at, _) in text.match_indices("/-") {
        let digits_start = text[..at]
            .char_indices()
            .rev()
            .take_while(|(_, c)| c.is_ascii_digit() || *c == ',')
            .last()
            .map(|(n, _)| n);
        if let Some(start) = digits_start {
            let number = &text[start..at];
            let clear_before =
                !text[..start].chars().next_back().is_some_and(char::is_alphanumeric);
            if clear_before {
                if let Some(minor) = minor_of(number) {
                    found.push(Fact::Amount {
                        said: format!("{number}/-"),
                        minor,
                        currency: "INR",
                    });
                    rest.replace_range(start..at + 2, &" ".repeat(at + 2 - start));
                }
            }
        }
    }
    (rest, found)
}

/// An amount's hundredths, from `12,500` or `99.50`.
fn minor_of(number: &str) -> Option<u64> {
    let plain: String = number.chars().filter(|c| *c != ',').collect();
    if plain.is_empty() || !plain.starts_with(|c: char| c.is_ascii_digit()) {
        return None;
    }
    let (whole, part) = plain.split_once('.').unwrap_or((&plain, ""));
    if whole.len() > 12 || part.len() > 2 {
        return None;
    }
    let whole: u64 = whole.parse().ok()?;
    let part: u64 = if part.is_empty() { 0 } else { format!("{part:0<2}").parse().ok()? };
    let minor = whole.checked_mul(100)?.checked_add(part)?;
    (minor > 0).then_some(minor)
}

// ---- Phones ---------------------------------------------------------------------

fn phones_in(line: &str) -> Vec<Fact> {
    let chars: Vec<char> = line.chars().collect();
    let mut found = Vec::new();
    let mut i = 0;
    while i < chars.len() {
        let starts = chars[i] == '+' || chars[i].is_ascii_digit();
        if !starts || (i > 0 && chars[i - 1].is_alphanumeric()) {
            i += 1;
            continue;
        }
        let mut j = i;
        while j < chars.len() && (chars[j].is_ascii_digit() || " -()+".contains(chars[j])) {
            // A second plus starts a second number.
            if chars[j] == '+' && j > i {
                break;
            }
            j += 1;
        }
        let mut end = j;
        while end > i && !chars[end - 1].is_ascii_digit() {
            end -= 1;
        }
        let run: String = chars[i..end].iter().collect();
        let next_clear = !chars.get(end).is_some_and(|c| c.is_alphanumeric());
        if next_clear {
            if let Some(dial) = dial_of(&run) {
                found.push(Fact::Phone { said: run.trim().to_owned(), dial });
            }
        }
        i = j.max(i + 1);
    }
    found
}

/// The dialler's form of a written number, or nothing when it is not one.
fn dial_of(run: &str) -> Option<String> {
    let digits: String = run.chars().filter(char::is_ascii_digit).collect();
    let plus = run.starts_with('+');
    let groups: Vec<&str> =
        run.split(|c: char| !c.is_ascii_digit()).filter(|group| !group.is_empty()).collect();
    // How an Aadhaar number is written: never a phone.
    if groups.len() == 3 && groups.iter().all(|group| group.len() == 4) {
        return None;
    }
    let mobile = |rest: &str| rest.len() == 10 && rest.starts_with(['6', '7', '8', '9']);
    match digits.len() {
        10 if !plus && mobile(&digits) => Some(format!("+91{digits}")),
        11 if !plus && digits.starts_with('0') && mobile(&digits[1..]) => {
            Some(format!("+91{}", &digits[1..]))
        }
        12 if digits.starts_with("91")
            && mobile(&digits[2..])
            && (plus || groups.first() == Some(&"91")) =>
        {
            Some(format!("+{digits}"))
        }
        8..=15 if plus && !digits.starts_with("91") => Some(format!("+{digits}")),
        _ => None,
    }
}

// ---- Addresses --------------------------------------------------------------------

/// Words an Indian address line carries beside its PIN.
const PLACE_WORDS: [&str; 10] =
    ["road", "nagar", "sector", "marg", "street", "colony", "district", "pin", "near", "block"];

fn address_at(lines: &[String], index: usize, line: &str) -> Option<Fact> {
    let has_pin = line
        .split(|c: char| !c.is_ascii_digit())
        .any(|group| group.len() == 6 && !group.starts_with('0'));
    if !has_pin {
        return None;
    }
    let lower = line.to_lowercase();
    let placey = line.contains(',') || PLACE_WORDS.iter().any(|word| has_word(&lower, word));
    if !placey {
        return None;
    }
    let original = lines[index].trim();
    let joined = match index.checked_sub(1).map(|n| lines[n].trim()) {
        Some(before) if before.ends_with(',') => format!("{before} {original}"),
        _ => original.to_owned(),
    };
    Some(Fact::Address { line: joined })
}

// ---- A title ----------------------------------------------------------------------

/// The first line that reads like a heading: two to ten words with letters
/// in them, not a sentence, not a link.
fn title_of(lines: &[String]) -> Option<String> {
    lines.iter().take(6).find_map(|line| {
        let line = line.trim();
        let words = line.split_whitespace().count();
        let letters = line.chars().filter(|c| c.is_alphabetic()).count();
        let readable = (2..=10).contains(&words)
            && line.chars().count() <= LONGEST_TITLE
            && letters * 2 >= line.chars().filter(|c| !c.is_whitespace()).count()
            && !line.ends_with('.')
            && !line.contains("://")
            && !line.to_lowercase().starts_with("www.");
        readable.then(|| line.trim_end_matches(':').to_owned())
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::time::Timestamp;

    /// Wednesday 5 November 2026, 10:00 in India.
    fn now() -> Now {
        Now::at(Timestamp::from_millis(1_793_939_400_000))
    }

    fn facts(text: &str) -> Facts {
        read(text, now(), 330)
    }

    fn kinds(f: &Facts) -> Vec<&'static str> {
        f.facts
            .iter()
            .map(|fact| match fact {
                Fact::Link { .. } => "link",
                Fact::Phone { .. } => "phone",
                Fact::Email { .. } => "email",
                Fact::Amount { .. } => "amount",
                Fact::Reference { .. } => "reference",
                Fact::Address { .. } => "address",
            })
            .collect()
    }

    #[test]
    fn a_class_group_message_gives_its_deadline_and_its_form() {
        let f = facts("Assignment 3 due Fri 11:59 pm\nSubmit at forms.gle/AbC123xyz");
        assert_eq!(f.dates.len(), 1);
        assert!(f.dates[0].deadline);
        assert_eq!(
            f.facts,
            vec![Fact::Link {
                url: "https://forms.gle/AbC123xyz".into(),
                host: "forms.gle".into(),
                kind: LinkKind::Form,
            }]
        );
    }

    #[test]
    fn a_fee_notice_gives_the_amount_and_the_number_to_call() {
        let f = facts("Hostel fee Rs. 12,500 to be paid by 30 Nov.\nQueries: 98765 43210");
        assert!(f.facts.contains(&Fact::Amount {
            said: "Rs. 12,500".into(),
            minor: 1_250_000,
            currency: "INR"
        }));
        assert!(f.facts.contains(&Fact::Phone {
            said: "98765 43210".into(),
            dial: "+919876543210".into()
        }));
        assert!(f.dates.iter().any(|d| d.deadline));
    }

    #[test]
    fn rupee_amounts_are_read_in_every_common_spelling() {
        let f = facts("Fine ₹500. Late fee INR 1,50,000.50 and 250/- for the form");
        let amounts: Vec<u64> = f
            .facts
            .iter()
            .filter_map(|fact| match fact {
                Fact::Amount { minor, .. } => Some(*minor),
                _ => None,
            })
            .collect();
        assert_eq!(amounts, vec![50_000, 15_000_050, 25_000]);
    }

    #[test]
    fn an_admit_card_gives_its_numbers_and_not_a_phone() {
        let f = facts("Roll No: 21BCS1234\nApplication Number - 240411234567\nPNR 8524136790");
        assert_eq!(kinds(&f), vec!["reference", "reference", "reference"]);
        assert!(f
            .facts
            .contains(&Fact::Reference { label: "Roll number", value: "21BCS1234".into() }));
        assert!(f
            .facts
            .contains(&Fact::Reference { label: "PNR", value: "8524136790".into() }));
    }

    #[test]
    fn one_time_codes_and_cards_are_left_out_and_counted() {
        let f = facts(
            "Your OTP is 482913. Do not share it.\nCard 4111 1111 1111 1111 charged Rs 99",
        );
        assert_eq!(f.withheld, 2);
        assert!(f
            .facts
            .iter()
            .all(|fact| !matches!(fact, Fact::Phone { .. } | Fact::Reference { .. })));
        let text = format!("{:?}", f);
        assert!(!text.contains("482913") && !text.contains("4111"));
        // The amount on the card line is still read; only the card is blanked.
        assert!(f.facts.contains(&Fact::Amount {
            said: "Rs 99".into(),
            minor: 9_900,
            currency: "INR"
        }));
    }

    #[test]
    fn an_aadhaar_written_four_four_four_is_never_a_phone() {
        let f = facts("Aadhaar 9187 6543 2109");
        assert!(f.facts.is_empty(), "{:?}", f.facts);
    }

    #[test]
    fn phone_numbers_in_their_usual_indian_forms() {
        let f = facts(
            "Call +91 98765 43210 or 09876543210 or 91-8765432109. Office +44 20 7946 0958",
        );
        let dials: Vec<String> = f
            .facts
            .iter()
            .filter_map(|fact| match fact {
                Fact::Phone { dial, .. } => Some(dial.clone()),
                _ => None,
            })
            .collect();
        assert_eq!(
            dials,
            vec!["+919876543210", "+919876543210", "+918765432109", "+442079460958"]
        );
    }

    #[test]
    fn numbers_that_are_not_phones_stay_numbers() {
        // A roll number, a year range, a date, a time and a short code.
        let f = facts("2021001234 · 2025-2026 · 05-11-2026 · 10:30 · 482913");
        assert!(f.facts.is_empty(), "{:?}", f.facts);
    }

    #[test]
    fn links_are_made_whole_and_named_by_what_they_open() {
        let f = facts(
            "Join https://meet.google.com/abc-defg-hij, notes at docs.google.com/document/d/1x \
             and the lecture www.youtube.com/watch?v=xyz.",
        );
        let found: Vec<(String, LinkKind)> = f
            .facts
            .iter()
            .filter_map(|fact| match fact {
                Fact::Link { url, kind, .. } => Some((url.clone(), *kind)),
                _ => None,
            })
            .collect();
        assert_eq!(
            found,
            vec![
                ("https://meet.google.com/abc-defg-hij".into(), LinkKind::Meeting),
                ("https://docs.google.com/document/d/1x".into(), LinkKind::Document),
                ("https://www.youtube.com/watch?v=xyz".into(), LinkKind::Video),
            ]
        );
    }

    #[test]
    fn a_link_that_hides_its_host_shows_the_real_one() {
        let f = facts("Pay here https://sbi.co.in@pay-now.example/fee");
        assert_eq!(
            f.facts,
            vec![Fact::Link {
                url: "https://sbi.co.in@pay-now.example/fee".into(),
                host: "pay-now.example".into(),
                kind: LinkKind::Page,
            }]
        );
    }

    #[test]
    fn a_file_name_is_not_a_link_and_an_email_is_an_email() {
        let f = facts("Send notes.pdf to Placement.Cell@College.AC.IN by Friday");
        assert_eq!(
            f.facts,
            vec![Fact::Email { address: "Placement.Cell@college.ac.in".into() }]
        );
    }

    #[test]
    fn an_address_with_its_pin_is_offered_for_maps() {
        let f = facts("Exam centre: Block C, DPS School,\nSector 45, Gurugram 122003");
        assert_eq!(
            f.facts,
            vec![Fact::Address {
                line: "Exam centre: Block C, DPS School, Sector 45, Gurugram 122003".into()
            }]
        );
    }

    #[test]
    fn a_title_is_the_first_heading_like_line() {
        assert_eq!(
            facts("Mid-sem exam schedule\nPhysics on Monday 10 Nov at 10 am.").title.as_deref(),
            Some("Mid-sem exam schedule")
        );
        assert_eq!(facts("ok.").title, None);
    }

    #[test]
    fn the_same_words_give_the_same_facts() {
        let text = "Fee ₹2,000 by 20 Nov, pay at https://pay.college.edu, call 9876543210";
        assert_eq!(facts(text), facts(text));
    }

    #[test]
    fn nothing_in_nothing() {
        assert_eq!(facts(""), Facts::default());
    }
}
