//! Checks the small model's training and test sentences against the core
//! (ADR-0180): every call a line teaches must be one `understood::read`
//! reads, and every time it teaches - a move's, a reminder's - one the
//! intention reader turns into a day. A line the core would refuse teaches
//! the model to say something useless.
//!
//!     cargo run -p brain-core --example understood_check < train.jsonl
//!
//! Prints each refused line and exits non-zero if there were any.

use brain_core::understood::{read, Reading};
use std::io::BufRead;

fn main() {
    // Monday 12 Oct 2026, 10:00 in India: every time taught is still ahead.
    let monday_ten = brain_core::time::Timestamp::from_millis(1_791_779_400_000);
    let (mut lines, mut refused) = (0, 0);
    for line in std::io::stdin().lock().lines() {
        let line = line.expect("stdin is text");
        if line.trim().is_empty() {
            continue;
        }
        lines += 1;
        let value: serde_json::Value = serde_json::from_str(&line).expect("each line is JSON");
        let name = value["call"].as_str().expect("a call");
        let mut args: Vec<(String, String)> = value["args"]
            .as_object()
            .expect("args")
            .iter()
            .map(|(k, v)| (k.clone(), v.as_str().expect("string args").to_owned()))
            .collect();
        args.sort();
        let body: Vec<String> =
            args.iter().map(|(k, v)| format!("{k}:<escape>{v}<escape>")).collect();
        let call = format!("call:{name}{{{}}}", body.join(","));
        let said = value["said"].as_str().expect("a sentence");
        let problem = match (name, read(&call, said)) {
            ("none", None) => None,
            ("none", Some(_)) => Some("a none that reads as something".to_owned()),
            (_, None) => Some("refused".to_owned()),
            (_, Some(u)) => match u.reading {
                Reading::Deed(brain_core::deed::Heard::Move(_)) | Reading::Remember(_) => {
                    let said = match &u.reading {
                        Reading::Remember(s) => s.clone(),
                        _ => u.read_as.clone(),
                    };
                    match brain_core::intentions::read(&said, monday_ten, 330) {
                        Some(i) if i.day.is_some() => None,
                        _ => Some(format!("no day in \u{201c}{said}\u{201d}")),
                    }
                }
                Reading::Question(q) => brain_core::about::read(&q)
                    .is_none()
                    .then(|| format!("question not read: {q}")),
                _ => None,
            },
        };
        if let Some(problem) = problem {
            refused += 1;
            println!("{problem}: {line}");
        }
    }
    println!("{lines} lines, {refused} refused");
    if refused > 0 {
        std::process::exit(1);
    }
}
