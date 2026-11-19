//! A spending log by tap or by saying it (ADR-0168).
//!
//! The reader says *"spent 120 on lunch"*, or taps it in, and the week
//! adds up: how much, on what kinds of thing, and - when they set one -
//! how much of a weekly budget is left and what a day can hold to stay
//! inside it. Nothing is read from a notification, an SMS or a bank
//! statement (`dec-spending-log`): only what the reader says.
//!
//! Weeks run Monday to Sunday on the reader's clock, as goals' do
//! (ADR-0167). A week counts one currency - the budget's, else the one the
//! reader logged in last; a spend in another stays in the list and out of
//! the total, rather than being added to rupees as if it were rupees.
//!
//! Every word is the core's (I-9).

use crate::butler::{local_day, weekday_of};
use crate::op::SpendKind;
use crate::projection::life::{Life, Spend};
use crate::time::Now;

/// A spend read out of a sentence, not yet written.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Heard {
    /// How much, in the currency's smallest unit.
    pub minor: u32,
    /// The currency the sentence named, if it named one.
    pub currency: Option<&'static str>,
    /// What it was on, in the reader's words.
    pub on: String,
    /// What kind of spending, from those words.
    pub kind: SpendKind,
}

/// Words that say money went out.
const SPENT: &[&str] =
    &["spent", "spend", "paid", "pay", "bought", "buy", "cost", "costs", "gave"];

/// Words that follow a number when it is time, not money: *spent 45 min on
/// guitar* is practice (ADR-0165).
const TIME: &[&str] = &[
    "min", "mins", "minute", "minutes", "m", "h", "hr", "hrs", "hour", "hours", "sec", "secs",
    "seconds", "day", "days",
];

/// Words dropped from what a spend was on.
const FILLER: &[&str] = &[
    "i", "just", "today", "on", "for", "a", "an", "the", "my", "at", "of", "to", "in", "some",
    "and", "me", "it", "got", "was", "worth",
];

/// Currency words and marks, and the code each means.
const CURRENCIES: &[(&str, &str)] = &[
    ("₹", "INR"),
    ("rs", "INR"),
    ("rs.", "INR"),
    ("inr", "INR"),
    ("rupee", "INR"),
    ("rupees", "INR"),
    ("$", "USD"),
    ("usd", "USD"),
    ("dollar", "USD"),
    ("dollars", "USD"),
    ("€", "EUR"),
    ("eur", "EUR"),
    ("euro", "EUR"),
    ("euros", "EUR"),
    ("£", "GBP"),
    ("gbp", "GBP"),
    ("pound", "GBP"),
    ("pounds", "GBP"),
];

/// Words that say which kind a spend is.
const KINDS: &[(SpendKind, &[&str])] = &[
    (
        SpendKind::Food,
        &[
            "lunch",
            "dinner",
            "breakfast",
            "food",
            "snack",
            "snacks",
            "chai",
            "tea",
            "coffee",
            "canteen",
            "mess",
            "swiggy",
            "zomato",
            "pizza",
            "burger",
            "maggi",
            "juice",
            "meal",
            "groceries",
            "grocery",
            "fruit",
            "fruits",
            "milk",
            "biryani",
            "dosa",
            "momos",
            "samosa",
            "restaurant",
            "cafe",
            "dhaba",
            "water",
        ],
    ),
    (
        SpendKind::Travel,
        &[
            "auto", "cab", "uber", "ola", "rapido", "bus", "metro", "train", "petrol", "fuel",
            "diesel", "taxi", "ticket", "tickets", "flight", "rickshaw", "toll", "parking",
            "travel",
        ],
    ),
    (
        SpendKind::Study,
        &[
            "book",
            "books",
            "notes",
            "xerox",
            "photocopy",
            "print",
            "prints",
            "printout",
            "printing",
            "stationery",
            "pen",
            "pens",
            "notebook",
            "notebooks",
            "course",
            "fees",
            "fee",
            "exam",
            "tuition",
            "coaching",
            "lab",
        ],
    ),
    (
        SpendKind::Fun,
        &[
            "movie", "movies", "film", "game", "games", "party", "netflix", "spotify",
            "concert", "outing", "trip", "bowling", "gaming", "prime", "hotstar",
        ],
    ),
    (
        SpendKind::Shopping,
        &[
            "clothes",
            "shirt",
            "tshirt",
            "jeans",
            "shoes",
            "amazon",
            "flipkart",
            "myntra",
            "meesho",
            "bag",
            "watch",
            "shopping",
            "gift",
            "headphones",
            "earphones",
            "charger",
        ],
    ),
    (
        SpendKind::Bills,
        &[
            "recharge",
            "rent",
            "wifi",
            "electricity",
            "bill",
            "bills",
            "phone",
            "internet",
            "laundry",
            "hostel",
            "gas",
            "maintenance",
        ],
    ),
    (
        SpendKind::Health,
        &[
            "medicine",
            "medicines",
            "doctor",
            "pharmacy",
            "chemist",
            "gym",
            "tablets",
            "hospital",
            "clinic",
            "dentist",
            "protein",
        ],
    ),
];

/// The most one spend may be, in whole units: a slip of the thumb is not
/// a ten-crore lunch.
const MOST_WHOLE: u64 = 10_000_000;

/// Reads `text` as a spend, or `None` when it is not one.
///
/// It is one when it says money went out (*spent, paid, bought*) or names a
/// currency, holds one amount that is not a length of time, and is not a
/// question. *"how much did I spend"* is a question, answered by
/// [`crate::about`].
pub fn heard(text: &str) -> Option<Heard> {
    let lower = text.trim().to_lowercase();
    if lower.is_empty() || lower.contains('?') || lower.split_whitespace().count() > 14 {
        return None;
    }
    // Pull currency marks away from numbers: "₹120" -> "₹ 120", "120rs" ->
    // "120 rs".
    let mut spaced = String::with_capacity(lower.len() + 8);
    let mut last: Option<char> = None;
    for c in lower.chars() {
        let mark = matches!(c, '₹' | '$' | '€' | '£');
        let after_digit = last.is_some_and(|l| l.is_ascii_digit());
        // "2k" stays one word: the k is part of the amount.
        if mark || (c.is_ascii_alphabetic() && c != 'k' && after_digit) {
            spaced.push(' ');
        }
        spaced.push(c);
        if mark {
            spaced.push(' ');
        }
        last = Some(c);
    }
    let words: Vec<String> = spaced
        .split_whitespace()
        .map(|w| w.trim_matches(|c: char| matches!(c, ',' | '!' | ':' | ';' | '"')).to_owned())
        .map(|w| w.trim_end_matches("/-").to_owned())
        .filter(|w| !w.is_empty())
        .collect();
    if words.is_empty() {
        return None;
    }
    if matches!(words[0].as_str(), "how" | "what" | "whats" | "did" | "do" | "when" | "where") {
        return None;
    }

    let mut currency: Option<&'static str> = None;
    let mut amount: Option<(usize, u64)> = None;
    for (i, word) in words.iter().enumerate() {
        if let Some((_, code)) = CURRENCIES.iter().find(|(w, _)| w == word) {
            currency.get_or_insert(code);
            continue;
        }
        let Some(minor) = amount_of(word) else { continue };
        if words.get(i + 1).is_some_and(|next| TIME.contains(&next.as_str())) {
            return None;
        }
        if amount.is_some() {
            // Two amounts is not one spend.
            return None;
        }
        amount = Some((i, minor));
    }
    let (at, minor) = amount?;
    let says_spent = words.iter().any(|w| SPENT.contains(&w.as_str()));
    if !says_spent && currency.is_none() {
        return None;
    }
    if minor == 0 || minor > MOST_WHOLE * 100 {
        return None;
    }

    let on_words: Vec<&str> = words
        .iter()
        .enumerate()
        .filter(|(i, w)| {
            *i != at
                && !SPENT.contains(&w.as_str())
                && !FILLER.contains(&w.as_str())
                && !CURRENCIES.iter().any(|(c, _)| c == w)
        })
        .map(|(_, w)| w.as_str())
        .collect();
    let on = on_words.join(" ");
    let kind = kind_of(&on_words);
    Some(Heard { minor: u32::try_from(minor).ok()?, currency, on, kind })
}

/// An amount in the smallest unit: `120` is 12000, `120.5` is 12050, `2k`
/// is 200000. `None` for a word that is not one.
fn amount_of(word: &str) -> Option<u64> {
    let (digits, times) = match word.strip_suffix('k') {
        Some(rest) => (rest, 1000),
        None => (word, 1),
    };
    let digits: String = digits.chars().filter(|c| *c != ',').collect();
    if digits.is_empty() || !digits.chars().next()?.is_ascii_digit() {
        return None;
    }
    let (whole, part) = match digits.split_once('.') {
        Some((w, p)) => (w, p),
        None => (digits.as_str(), ""),
    };
    if !whole.chars().all(|c| c.is_ascii_digit()) || !part.chars().all(|c| c.is_ascii_digit()) {
        return None;
    }
    if part.len() > 2 {
        return None;
    }
    let whole: u64 = whole.parse().ok()?;
    let part: u64 = if part.is_empty() { 0 } else { format!("{part:0<2}").parse().ok()? };
    let minor = whole.checked_mul(100)?.checked_add(part)?.checked_mul(times)?;
    Some(minor)
}

/// The kind a spend's words say, or [`SpendKind::Other`].
pub fn kind_of(words: &[&str]) -> SpendKind {
    for word in words {
        let word = word.trim_end_matches('s');
        for (kind, list) in KINDS {
            if list.iter().any(|w| *w == word || w.trim_end_matches('s') == word) {
                return *kind;
            }
        }
    }
    SpendKind::Other
}

/// An amount as a reader reads it: `₹1,240`, `₹1,24,000`, `$12.50`.
/// Rupees are grouped the Indian way; paise and cents only when there are
/// some.
pub fn money(minor: u64, currency: &str) -> String {
    let whole = minor / 100;
    let part = minor % 100;
    let digits = whole.to_string();
    let grouped = if currency == "INR" { indian(&digits) } else { thousands(&digits) };
    let symbol = match currency {
        "INR" => "₹".to_owned(),
        "USD" => "$".to_owned(),
        "EUR" => "€".to_owned(),
        "GBP" => "£".to_owned(),
        other => format!("{other} "),
    };
    if part == 0 {
        format!("{symbol}{grouped}")
    } else {
        format!("{symbol}{grouped}.{part:02}")
    }
}

fn thousands(digits: &str) -> String {
    let mut out = String::new();
    for (i, c) in digits.chars().enumerate() {
        if i > 0 && (digits.len() - i) % 3 == 0 {
            out.push(',');
        }
        out.push(c);
    }
    out
}

fn indian(digits: &str) -> String {
    if digits.len() <= 3 {
        return digits.to_owned();
    }
    let (head, last3) = digits.split_at(digits.len() - 3);
    let mut out = String::new();
    for (i, c) in head.chars().enumerate() {
        if i > 0 && (head.len() - i) % 2 == 0 {
            out.push(',');
        }
        out.push(c);
    }
    format!("{out},{last3}")
}

/// The week's spending, as the core says it.
#[derive(Clone, PartialEq, Debug)]
pub struct Week {
    /// The currency the week is counted in.
    pub currency: String,
    /// Spent this week, in that currency, in the smallest unit.
    pub total: u64,
    /// Spent last week, the same way.
    pub last_week: u64,
    /// This week by kind, most first, kinds with nothing left out.
    pub by_kind: Vec<(SpendKind, u64)>,
    /// Each day of this week, Monday first.
    pub days: [u64; 7],
    /// The weekly budget, if the reader set one in this currency.
    pub budget: Option<u64>,
    /// What is left of it, below zero when over.
    pub left: Option<i64>,
    /// The week in a sentence.
    pub said: String,
    /// A few lines under it.
    pub lines: Vec<String>,
    /// This week's spends, newest first, every currency.
    pub recent: Vec<Spend>,
}

/// The most recent spends a week lists.
const RECENT: usize = 30;

/// This week's spending.
pub fn read(life: &Life, now: Now, offset: i16) -> Week {
    let today = local_day(now.instant(), offset);
    let monday = today - weekday_of(today) as i64;
    let mut spends: Vec<&Spend> = life.spends().collect();
    spends.sort_by(|a, b| (b.at, &b.id).cmp(&(a.at, &a.id)));
    let currency = match life.budget() {
        Some((_, code)) => code.to_owned(),
        None => spends.first().map_or_else(|| "INR".to_owned(), |s| s.currency.clone()),
    };
    let budget = life.budget().filter(|(_, c)| *c == currency).map(|(m, _)| u64::from(m));

    let mut total = 0u64;
    let mut last_week = 0u64;
    let mut days = [0u64; 7];
    let mut kinds = [0u64; 8];
    let mut recent = Vec::new();
    for spend in &spends {
        let day = local_day(spend.at, offset);
        if day >= monday && day < monday + 7 {
            if recent.len() < RECENT {
                recent.push((*spend).clone());
            }
            if spend.currency == currency {
                total += u64::from(spend.minor);
                days[(day - monday) as usize] += u64::from(spend.minor);
                let k = SpendKind::ALL.iter().position(|k| *k == spend.kind).unwrap_or(7);
                kinds[k] += u64::from(spend.minor);
            }
        } else if day >= monday - 7 && day < monday && spend.currency == currency {
            last_week += u64::from(spend.minor);
        }
    }
    let mut by_kind: Vec<(SpendKind, u64)> = SpendKind::ALL
        .iter()
        .zip(kinds)
        .filter(|(_, m)| *m > 0)
        .map(|(k, m)| (*k, m))
        .collect();
    by_kind.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));

    let say = |m: u64| money(m, &currency);
    let left = budget.map(|b| b as i64 - total as i64);
    let said = match (total, budget) {
        (0, None) => "Nothing spent this week, that you logged.".to_owned(),
        (0, Some(b)) => format!("Nothing logged this week, of {} for the week.", say(b)),
        (t, None) => format!("{} spent this week.", say(t)),
        (t, Some(b)) if t <= b => {
            format!("{} of {} this week. {} left.", say(t), say(b), say(b - t))
        }
        (t, Some(b)) => format!("{} this week, {} over your {}.", say(t), say(t - b), say(b)),
    };

    let mut lines = Vec::new();
    if let Some((kind, most)) = by_kind.first() {
        if by_kind.len() > 1 || *kind != SpendKind::Other {
            lines.push(format!("Most on {}: {}.", kind.word(), say(*most)));
        }
    }
    if let Some(left) = left {
        let days_left = 7 - weekday_of(today) as i64;
        if left > 0 && days_left > 1 {
            let per_day = (left as u64 / days_left as u64) / 100 * 100;
            if per_day > 0 {
                lines.push(format!("About {} a day keeps you inside it.", say(per_day)));
            }
        }
    }
    if last_week > 0 {
        lines.push(format!("Last week: {}.", say(last_week)));
    }

    Week { currency, total, last_week, by_kind, days, budget, left, said, lines, recent }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{Op, OpKind, PendingOp};
    use crate::projection::Projection;
    use crate::time::Timestamp;

    const DAY: i64 = 86_400_000;
    // A Wednesday (day 20404 since 1970).
    const TODAY: i64 = 20_404;

    fn at(day: i64, hour: i64) -> Timestamp {
        Timestamp::from_millis(day * DAY + hour * 3_600_000)
    }

    fn op(n: usize, when: Timestamp, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), when, kind).commit(Seq::new(n as u64 + 1))
    }

    fn spent(minor: u32, on: &str, kind: SpendKind) -> OpKind {
        OpKind::Spent { minor, currency: "INR".to_owned(), on: on.to_owned(), kind }
    }

    #[test]
    fn a_spend_is_heard_in_the_ways_people_say_it() {
        let h = heard("spent 120 on lunch").unwrap();
        assert_eq!((h.minor, h.on.as_str(), h.kind), (12_000, "lunch", SpendKind::Food));
        assert_eq!(h.currency, None);

        let h = heard("paid ₹50 for auto").unwrap();
        assert_eq!((h.minor, h.on.as_str(), h.kind), (5_000, "auto", SpendKind::Travel));
        assert_eq!(h.currency, Some("INR"));

        let h = heard("Rs 1,200 recharge").unwrap();
        assert_eq!((h.minor, h.kind), (120_000, SpendKind::Bills));

        let h = heard("bought books for 450.50").unwrap();
        assert_eq!((h.minor, h.on.as_str(), h.kind), (45_050, "books", SpendKind::Study));

        let h = heard("200rs movie").unwrap();
        assert_eq!((h.minor, h.kind), (20_000, SpendKind::Fun));

        let h = heard("spent 2k on shoes").unwrap();
        assert_eq!((h.minor, h.kind), (200_000, SpendKind::Shopping));

        let h = heard("spent $12 on coffee").unwrap();
        assert_eq!((h.minor, h.currency), (1_200, Some("USD")));
    }

    #[test]
    fn time_questions_and_plain_numbers_are_not_spends() {
        assert_eq!(heard("spent 45 min on guitar"), None, "practice, not money");
        assert_eq!(heard("spent 2 hours on the essay"), None);
        assert_eq!(heard("how much did I spend this week"), None);
        assert_eq!(heard("did I spend 200 on food?"), None);
        assert_eq!(heard("move the lab report to 6"), None, "no money word");
        assert_eq!(heard("read 20 pages"), None);
        assert_eq!(heard("spent 100 and 200"), None, "two amounts");
        assert_eq!(heard("spent 0 on lunch"), None);
    }

    #[test]
    fn money_is_written_the_way_a_reader_reads_it() {
        assert_eq!(money(12_000, "INR"), "₹120");
        assert_eq!(money(124_000, "INR"), "₹1,240");
        assert_eq!(money(12_400_000, "INR"), "₹1,24,000");
        assert_eq!(money(1_250, "USD"), "$12.50");
        assert_eq!(money(123_456_700, "USD"), "$1,234,567");
        assert_eq!(money(500, "JPY"), "JPY 5");
    }

    #[test]
    fn the_week_adds_up_with_a_budget_and_what_a_day_can_hold() {
        let monday = TODAY - 2;
        let mut life = Life::default();
        life.apply(&op(
            0,
            at(monday - 10, 9),
            OpKind::SpendBudgetSet { minor: 200_000, currency: "inr".to_owned() },
        ));
        life.apply(&op(1, at(monday - 3, 13), spent(30_000, "rent share", SpendKind::Bills)));
        life.apply(&op(2, at(monday, 13), spent(12_000, "lunch", SpendKind::Food)));
        life.apply(&op(3, at(monday + 1, 9), spent(5_000, "auto", SpendKind::Travel)));
        life.apply(&op(4, at(TODAY, 11), spent(8_000, "dinner", SpendKind::Food)));
        life.apply(&op(5, at(TODAY, 11), spent(99_000, "oops", SpendKind::Other)));
        life.apply(&op(6, at(TODAY, 11), OpKind::SpendDropped { spent: OpId::new("op-5") }));

        let week = read(&life, Now::at(at(TODAY, 12)), 0);
        assert_eq!(week.total, 25_000);
        assert_eq!(week.last_week, 30_000);
        assert_eq!(week.days[0], 12_000);
        assert_eq!(week.by_kind[0], (SpendKind::Food, 20_000));
        assert_eq!(week.left, Some(175_000));
        assert_eq!(week.said, "₹250 of ₹2,000 this week. ₹1,750 left.");
        assert_eq!(
            week.lines,
            vec![
                "Most on food: ₹200.".to_owned(),
                "About ₹350 a day keeps you inside it.".to_owned(),
                "Last week: ₹300.".to_owned(),
            ]
        );
        assert_eq!(week.recent.len(), 3, "the dropped spend is gone");
        assert_eq!(week.recent[0].on, "dinner");
    }

    #[test]
    fn over_budget_and_an_empty_week_say_so_plainly() {
        let mut life = Life::default();
        assert_eq!(
            read(&life, Now::at(at(TODAY, 12)), 0).said,
            "Nothing spent this week, that you logged."
        );
        life.apply(&op(
            0,
            at(TODAY, 8),
            OpKind::SpendBudgetSet { minor: 10_000, currency: "INR".to_owned() },
        ));
        assert_eq!(
            read(&life, Now::at(at(TODAY, 12)), 0).said,
            "Nothing logged this week, of ₹100 for the week."
        );
        life.apply(&op(1, at(TODAY, 9), spent(13_000, "pizza", SpendKind::Food)));
        assert_eq!(
            read(&life, Now::at(at(TODAY, 12)), 0).said,
            "₹130 this week, ₹30 over your ₹100."
        );
    }

    #[test]
    fn a_spend_dropped_before_it_arrives_stays_dropped() {
        let mut life = Life::default();
        life.apply(&op(1, at(TODAY, 9), OpKind::SpendDropped { spent: OpId::new("op-0") }));
        life.apply(&op(0, at(TODAY, 8), spent(5_000, "tea", SpendKind::Food)));
        assert_eq!(life.spends().count(), 0);
    }
}
