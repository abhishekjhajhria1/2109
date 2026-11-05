//! Facts in a page the reader hands over - a screenshot, a photo, a PDF - and
//! what can be done with each (plan step M33, ADR-0151).
//!
//! The reading is `brain_core::facts`; this shapes it. Dates come in exactly
//! the shape the notes' found dates do (`found_dates.rs`), so a surface offers
//! them with the same rows and the same *Add to calendar*. Nothing is written:
//! the reader's tap does that, through the ordinary task and calendar paths.

use super::found_dates::{date_dto, FoundDateDto};
use super::{at, encode};
use brain_core::facts::{self, Fact};
use serde::Serialize;

/// The facts in `text`, read as of `now_ms` in the reader's own offset.
pub fn facts(text: &str, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
    let now = at(now_ms);
    let read = facts::read(text, now, utc_offset_minutes);
    encode(&FactsDto {
        title: read.title,
        dates: read
            .dates
            .iter()
            .map(|found| {
                date_dto(
                    found,
                    now,
                    "",
                    None,
                    format!("From what you shared: {}", found.line),
                    None,
                )
            })
            .collect(),
        facts: read.facts.iter().map(fact_dto).collect(),
        withheld: read.withheld,
    })
}

fn fact_dto(fact: &Fact) -> FactDto {
    match fact {
        Fact::Link { url, host, kind } => FactDto {
            kind: "link",
            said: host.clone(),
            value: url.clone(),
            label: Some(kind.word()),
            minor: None,
            currency: None,
        },
        Fact::Phone { said, dial } => FactDto {
            kind: "phone",
            said: said.clone(),
            value: dial.clone(),
            label: None,
            minor: None,
            currency: None,
        },
        Fact::Email { address } => FactDto {
            kind: "email",
            said: address.clone(),
            value: address.clone(),
            label: None,
            minor: None,
            currency: None,
        },
        Fact::Amount { said, minor, currency } => FactDto {
            kind: "amount",
            said: said.clone(),
            value: said.clone(),
            label: None,
            minor: Some(*minor),
            currency: Some(currency),
        },
        Fact::Reference { label, value } => FactDto {
            kind: "reference",
            said: value.clone(),
            value: value.clone(),
            label: Some(label),
            minor: None,
            currency: None,
        },
        Fact::Address { line } => FactDto {
            kind: "address",
            said: line.clone(),
            value: line.clone(),
            label: None,
            minor: None,
            currency: None,
        },
    }
}

#[derive(Serialize)]
struct FactsDto {
    /// A title proposed from the page, or null.
    title: Option<String>,
    dates: Vec<FoundDateDto>,
    facts: Vec<FactDto>,
    /// One-time codes and card numbers left out.
    withheld: usize,
}

/// One fact. `said` is what a row shows, `value` what an action uses (the
/// address to open, the number to dial, the text to copy).
#[derive(Serialize)]
struct FactDto {
    kind: &'static str,
    said: String,
    value: String,
    /// A link's kind (`form`, `meeting`, `document`, `video`, `page`) or a
    /// reference's name (`Roll number`).
    label: Option<&'static str>,
    minor: Option<u64>,
    currency: Option<&'static str>,
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::Value;

    #[test]
    fn a_shared_page_gives_dates_in_the_notes_shape_and_its_facts() {
        // Wednesday 5 November 2026, 10:00 in India.
        let json = facts(
            "Fee notice\nHostel fee Rs. 12,500 by 30 Nov\nPay at https://pay.college.edu\nOTP 482913",
            1_793_939_400_000.0,
            330,
        )
        .unwrap();
        let v: Value = serde_json::from_str(&json).unwrap();
        assert_eq!(v["title"], "Fee notice");
        assert_eq!(v["withheld"], 1);
        let date = &v["dates"][0];
        assert_eq!(date["note"], "");
        assert_eq!(date["deadline"], true);
        assert!(date["begins_ms"].is_i64() && date["remind"].is_array());
        assert!(date["about"].as_str().unwrap().starts_with("From what you shared: "));
        let kinds: Vec<&str> = v["facts"]
            .as_array()
            .unwrap()
            .iter()
            .map(|f| f["kind"].as_str().unwrap())
            .collect();
        assert_eq!(kinds, vec!["link", "amount"]);
        assert_eq!(v["facts"][0]["value"], "https://pay.college.edu");
        assert_eq!(v["facts"][0]["label"], "page");
        assert_eq!(v["facts"][1]["minor"], 1_250_000);
        assert_eq!(v["facts"][1]["currency"], "INR");
        assert!(!json.contains("482913"));
    }
}
