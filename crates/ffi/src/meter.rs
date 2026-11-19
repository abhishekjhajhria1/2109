//! The meter (ADR-0160): what each call across the boundary cost, measured
//! where the phone runs it.
//!
//! Every answer the app asks for goes through one function, `answering`, so
//! one stopwatch there times every call a surface makes: how many times it
//! was asked, how long it took in all, and its slowest single run. The app
//! reads the table with `brain_costs` and can show it on the phone, so "is
//! the core fast enough on a cheap phone with a year of ops" is a number read
//! off the device rather than an argument.
//!
//! # Why a clock is allowed here and nowhere in the core
//!
//! ADR-0005 bans the clock from the core because a projection that reads it
//! is no longer a pure function of the log. Nothing here reaches a
//! projection: the timings sit beside the session on the handle, are never
//! written to the log, and no answer is computed from them. This is the
//! boundary measuring itself.
#![allow(clippy::disallowed_types, clippy::disallowed_methods)]

use std::collections::BTreeMap;
use std::time::Instant;

/// What one named call has cost since the handle was opened or last reset.
#[derive(Clone, Copy, Default, Debug, PartialEq, Eq)]
pub struct Cost {
    /// How many times it was called.
    pub calls: u64,
    /// The time all of those calls took, in microseconds.
    pub total_us: u64,
    /// The slowest single call, in microseconds.
    pub max_us: u64,
}

/// The costs of every call on one handle.
#[derive(Default, Debug)]
pub struct Meter {
    costs: BTreeMap<String, Cost>,
}

/// A stopwatch started.
pub struct Started(Instant);

/// Starts a stopwatch.
pub fn start() -> Started {
    Started(Instant::now())
}

impl Meter {
    /// Notes that `what` ran from `started` until now.
    pub fn note(&mut self, what: &str, started: &Started) {
        let micros = u64::try_from(started.0.elapsed().as_micros()).unwrap_or(u64::MAX);
        self.add(what, micros);
    }

    /// Notes one run of `what` that took `micros`.
    pub fn add(&mut self, what: &str, micros: u64) {
        let cost = self.costs.entry(what.to_owned()).or_default();
        cost.calls += 1;
        cost.total_us = cost.total_us.saturating_add(micros);
        cost.max_us = cost.max_us.max(micros);
    }

    /// Forgets everything measured, so the next table is of what follows.
    pub fn reset(&mut self) {
        self.costs.clear();
    }

    /// The table as JSON, the costliest call first:
    /// `[{"call":"day_with","calls":3,"total_us":4210,"max_us":1630}]`.
    pub fn json(&self) -> String {
        let mut rows: Vec<(&String, &Cost)> = self.costs.iter().collect();
        rows.sort_by(|a, b| b.1.total_us.cmp(&a.1.total_us).then_with(|| a.0.cmp(b.0)));
        let rows: Vec<serde_json::Value> = rows
            .into_iter()
            .map(|(call, cost)| {
                serde_json::json!({
                    "call": call,
                    "calls": cost.calls,
                    "total_us": cost.total_us,
                    "max_us": cost.max_us,
                })
            })
            .collect();
        serde_json::Value::Array(rows).to_string()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_costliest_call_comes_first_and_the_slowest_run_is_kept() {
        let mut meter = Meter::default();
        meter.add("today", 300);
        meter.add("day_with", 900);
        meter.add("day_with", 2_100);
        let rows: Vec<serde_json::Value> = serde_json::from_str(&meter.json()).expect("json");
        assert_eq!(rows[0]["call"], "day_with");
        assert_eq!(rows[0]["calls"], 2);
        assert_eq!(rows[0]["total_us"], 3_000);
        assert_eq!(rows[0]["max_us"], 2_100);
        assert_eq!(rows[1]["call"], "today");
    }

    #[test]
    fn a_reset_forgets_what_was_measured() {
        let mut meter = Meter::default();
        meter.add("today", 300);
        meter.reset();
        assert_eq!(meter.json(), "[]");
    }
}
