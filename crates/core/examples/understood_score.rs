//! Scores the small model through the core (ADR-0180): what the reader would
//! actually be offered. Reads the lines `tools/understood/eval.py --dump`
//! writes - each test sentence, the call it should give, and what the model
//! wrote - and reads both calls with `understood::read`, as the app does.
//!
//!     cargo run -p brain-core --example understood_score < dump.jsonl
//!
//! - **right**: the model's call reads exactly as the expected one does;
//! - **refused**: the core passed nothing on (a miss, never a wrong offer);
//! - **wrong**: the core passed on something other than what was meant -
//!   on a line that wanted nothing, a false offer.

use brain_core::understood::{read, Reading};
use std::io::BufRead;

fn main() {
    let (mut lines, mut right, mut refused, mut wrong, mut false_offers, mut nones) =
        (0, 0, 0, 0, 0, 0);
    let mut wrongs = Vec::new();
    for line in std::io::stdin().lock().lines() {
        let line = line.expect("text");
        if line.trim().is_empty() {
            continue;
        }
        lines += 1;
        let v: serde_json::Value = serde_json::from_str(&line).expect("json");
        let said = v["said"].as_str().expect("said");
        let output = v["output"].as_str().expect("output");
        let name = v["call"].as_str().expect("call");
        let mut args: Vec<(String, String)> = v["args"]
            .as_object()
            .expect("args")
            .iter()
            .map(|(k, x)| (k.clone(), x.as_str().expect("string").to_owned()))
            .collect();
        args.sort();
        let body: Vec<String> =
            args.iter().map(|(k, x)| format!("{k}:<escape>{x}<escape>")).collect();
        let wanted =
            read(&format!("call:{name}{{{}}}", body.join(",")), said).map(|u| u.reading);
        let got = read(output, said).map(|u| u.reading);
        if name == "none" {
            nones += 1;
        }
        match (&wanted, &got) {
            (_, None) if name == "none" => right += 1,
            (_, None) => refused += 1,
            (Some(w), Some(g)) if same(w, g) => right += 1,
            (_, Some(_)) => {
                wrong += 1;
                if name == "none" {
                    false_offers += 1;
                }
                wrongs.push(format!("{said:?}: wanted {name}, got {output:?}"));
            }
        }
    }
    let pct = |n: usize| 100.0 * n as f64 / lines.max(1) as f64;
    println!("{lines} lines: right {right} ({:.1}%), refused {refused} ({:.1}%), wrong {wrong} ({:.1}%)", pct(right), pct(refused), pct(wrong));
    println!("false offers on the {nones} lines that wanted nothing: {false_offers}");
    for w in wrongs {
        println!("- {w}");
    }
}

/// The same reading, with a name's words compared as the lookup compares them.
fn same(a: &Reading, b: &Reading) -> bool {
    use brain_core::deed::Heard;
    let strip = |words: &[String]| -> Vec<String> {
        words
            .iter()
            .filter(|w| !matches!(w.as_str(), "the" | "my" | "a" | "an"))
            .cloned()
            .collect()
    };
    match (a, b) {
        (Reading::Deed(Heard::Done(x)), Reading::Deed(Heard::Done(y)))
        | (Reading::Deed(Heard::Drop(x)), Reading::Deed(Heard::Drop(y)))
        | (Reading::Deed(Heard::Move(x)), Reading::Deed(Heard::Move(y))) => {
            strip(x) == strip(y)
        }
        (
            Reading::Deed(Heard::Class { attended: p, words: x }),
            Reading::Deed(Heard::Class { attended: q, words: y }),
        ) => p == q && strip(x) == strip(y),
        (
            Reading::Deed(Heard::Practised { minutes: m, words: x }),
            Reading::Deed(Heard::Practised { minutes: n, words: y }),
        ) => m == n && strip(x) == strip(y),
        _ => a == b,
    }
}
