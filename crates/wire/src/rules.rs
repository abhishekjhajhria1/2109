//! The reader's own rules for their days, for a surface (ADR-0183).

use super::{encode, encode_op};
use brain_core::ids::RuleId;
use brain_core::op::{OpKind, Rule};
use brain_core::rules;
use brain_core::session::Session;
use serde::Serialize;

/// A rule read from what was typed, offered as Ask offers a change to the
/// day: `{said, go, done, op}`, or `null` when the words are not a rule.
/// `rule_id` is minted by the surface (ADR-0005). **Nothing is written
/// here**: the op is appended only when the reader taps `go`.
pub fn rule_with(op_id: &str, at_ms: f64, rule_id: &str, text: &str) -> Result<String, String> {
    let Some(kind) = rules::read(text) else {
        return Ok("null".to_owned());
    };
    if rule_id.trim().is_empty() {
        return Err("a rule needs an id".to_owned());
    }
    let plain = rules::said(&kind);
    let op = encode_op(
        op_id,
        at_ms,
        OpKind::RuleSet {
            rule: RuleId::new(rule_id),
            said: text.split_whitespace().collect::<Vec<_>>().join(" "),
            kind,
        },
    )?;
    encode(&OfferDto {
        said: format!("Make it a rule? {plain}"),
        go: "Make it a rule",
        done: "Done. Your days follow it from now, until you take it away.",
        op,
    })
}

/// Builds `RuleDropped` for `rule_id`.
pub fn rule_dropped_op(op_id: &str, at_ms: f64, rule_id: &str) -> Result<String, String> {
    if rule_id.trim().is_empty() {
        return Err("which rule?".to_owned());
    }
    encode_op(op_id, at_ms, OpKind::RuleDropped { rule: RuleId::new(rule_id) })
}

/// The reader's rules: `[{id, said, plain, kind, words}]` - their own words,
/// the core's plain sentence, the kind (`no_study_after`, `no_study_before`,
/// `day_off`, `watch`), and a watch rule's words to search for.
pub fn rules(session: &Session) -> Result<String, String> {
    encode(
        &session
            .life()
            .rules()
            .map(|(id, said, rule)| RuleDto {
                id: id.as_str().to_owned(),
                said: said.clone(),
                plain: rules::said(rule),
                kind: match rule {
                    Rule::NoStudyAfter { .. } => "no_study_after",
                    Rule::NoStudyBefore { .. } => "no_study_before",
                    Rule::DayOff { .. } => "day_off",
                    Rule::Watch { .. } => "watch",
                },
                words: match rule {
                    Rule::Watch { words } => Some(words.clone()),
                    _ => None,
                },
            })
            .collect::<Vec<_>>(),
    )
}

#[derive(Serialize)]
struct OfferDto {
    said: String,
    go: &'static str,
    done: &'static str,
    op: String,
}

#[derive(Serialize)]
struct RuleDto {
    id: String,
    said: String,
    plain: String,
    kind: &'static str,
    words: Option<String>,
}

#[cfg(test)]
mod tests {
    use super::*;
    use brain_core::op::PendingOp;
    use serde_json::Value;

    const NOW: f64 = 1_793_775_600_000.0;

    #[test]
    fn a_rule_is_offered_kept_on_the_tap_and_taken_away() {
        let mut session = Session::new();
        let offer: Value = serde_json::from_str(
            &rule_with("op-r", NOW, "r-1", "never study after 11").unwrap(),
        )
        .unwrap();
        assert_eq!(offer["said"], "Make it a rule? No study after 11:00 pm.");
        assert_eq!(rules(&session).unwrap(), "[]", "offering writes nothing");

        let op = offer["op"].as_str().unwrap();
        session.record(serde_json::from_str::<PendingOp>(op).unwrap()).unwrap();
        let kept: Value = serde_json::from_str(&rules(&session).unwrap()).unwrap();
        assert_eq!(kept[0]["said"], "never study after 11");
        assert_eq!(kept[0]["kind"], "no_study_after");

        let watch: Value = serde_json::from_str(
            &rule_with("op-w", NOW, "r-2", "bring anything about the Infosys drive to Today")
                .unwrap(),
        )
        .unwrap();
        session
            .record(serde_json::from_str::<PendingOp>(watch["op"].as_str().unwrap()).unwrap())
            .unwrap();
        let both: Value = serde_json::from_str(&rules(&session).unwrap()).unwrap();
        assert_eq!(both[1]["words"], "Infosys drive");

        let drop = rule_dropped_op("op-d", NOW, "r-1").unwrap();
        session.record(serde_json::from_str::<PendingOp>(&drop).unwrap()).unwrap();
        let left: Value = serde_json::from_str(&rules(&session).unwrap()).unwrap();
        assert_eq!(left.as_array().unwrap().len(), 1);
        assert_eq!(rule_with("op-x", NOW, "r-3", "gym done").unwrap(), "null");
    }
}
