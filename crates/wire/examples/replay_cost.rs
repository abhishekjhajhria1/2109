//! What a cold replay costs, measured natively.
//!
//! ```text
//! cargo run -p brain-wire --release --example replay_cost
//! ```
//!
//! # Why this exists beside `extension/test/cost.cjs`
//!
//! That harness is the real one: it measures the WASM the extension actually
//! runs, where the suspect - linear memory growing and copying everything each
//! time - lives. It needs `wasm-pack`, and the checked-in build under
//! `target/wasm-nodetest/` goes stale silently.
//!
//! This measures the same path natively, in seconds, with the toolchain the
//! repository already requires. It cannot confirm anything about WASM memory
//! growth and does not try to. What it does show is how much of the cost is the
//! `serde_json::Value` tree that a load builds before it decodes anything -
//! which is platform-independent, and which is the thing ADR-0005's 200ms
//! target keeps running into.
#![allow(clippy::disallowed_types, clippy::disallowed_methods)]
// An example is not the core: measuring elapsed time is the entire job, and the
// purity rule that bans a clock exists to keep it out of *projections*.

use brain_core::projection::Projection;
use brain_core::session::Session;
use std::time::Instant;

const AT: f64 = 1_757_000_000_000.0;
const DAY: f64 = 86_400_000.0;

/// A log of `n` ops, as the string a surface hands to `load`.
fn stored(n: usize) -> String {
    let mut session = Session::new();
    for i in 0..n {
        let at = AT + (i as f64) * DAY / 40.0;
        let op = brain_wire::capture_saved_op(
            &format!("op-{i}"),
            at,
            &format!("cap-{i}"),
            &format!("https://example.test/{i}"),
            &format!("Item {i}"),
            "article",
            &format!("hash-{i}"),
            440,
        )
        .expect("op");
        brain_wire::append(&mut session, &op).expect("appends");
    }
    brain_wire::export(&session, AT).expect("export");
    // `export` wraps the ops in a manifest; `load` wants the bare array, which
    // is what the extension keeps in IndexedDB.
    let archive: serde_json::Value =
        serde_json::from_str(&brain_wire::export(&session, AT).expect("export")).expect("json");
    archive["ops"].to_string()
}

fn main() {
    // Split, because "replay is slow" is not an actionable sentence. Decoding
    // and folding are different problems with different fixes, and until this
    // was measured the whole cost was being attributed to the decode.
    println!("{:>8}  {:>9}  {:>9}  {:>9}  {:>8}", "ops", "decode", "fold", "total ms", "us/op");
    for n in [1_000usize, 10_000, 25_000, 37_000, 60_000, 100_000] {
        let json = stored(n);

        // **Best of three, not one.** A single run of this varies by a quarter
        // on a laptop with a browser open, which is wide enough to report a
        // regression as an improvement. The minimum is the least noisy summary
        // of a deterministic workload: noise only ever adds.
        let mut decode = f64::MAX;
        let mut took = f64::MAX;
        for _ in 0..3 {
            let started = Instant::now();
            let ops = brain_core::migrate::decode(brain_core::SCHEMA_VERSION, &json)
                .expect("decodes");
            decode = decode.min(started.elapsed().as_secs_f64() * 1000.0);
            assert_eq!(ops.len(), n);
            drop(ops);

            let mut session = Session::new();
            let started = Instant::now();
            let replayed = brain_wire::load(&mut session, brain_core::SCHEMA_VERSION, &json)
                .expect("the log loads");
            took = took.min(started.elapsed().as_secs_f64() * 1000.0);
            assert_eq!(replayed, n, "every op must replay");
        }
        println!(
            "{n:>8}  {decode:>9.1}  {:>9.1}  {took:>9.1}  {:>8.2}",
            took - decode,
            took * 1000.0 / n as f64
        );
    }
    // Which projection the fold is actually spent in. `Projections::apply`
    // fans one op out to ten of them, so "the fold is slow" is ten different
    // possible sentences until they are timed apart.
    println!();
    println!("Where the fold goes, 100k ops:");
    let json = stored(100_000);
    let ops = brain_core::migrate::decode(brain_core::SCHEMA_VERSION, &json).expect("decodes");
    macro_rules! time_one {
        ($name:expr, $ty:ty) => {{
            let mut p = <$ty>::default();
            let started = Instant::now();
            for op in &ops {
                p.apply(op);
            }
            println!("  {:<14} {:>8.1} ms", $name, started.elapsed().as_secs_f64() * 1000.0);
        }};
    }
    time_one!("knowledge", brain_core::projection::knowledge::Knowledge);
    time_one!("library", brain_core::projection::library::Library);
    time_one!("notes", brain_core::projection::notes::Notes);
    time_one!("index", brain_core::search::Index);
    time_one!("readiness", brain_core::projection::readiness::Readiness);
    time_one!("companion", brain_core::projection::companion::Companion);
    time_one!("calibration", brain_core::projection::calibrate::Calibration);
    time_one!("meter", brain_core::projection::meter::Meter);
    time_one!("party", brain_core::projection::party::Party);
    time_one!("usage", brain_core::projection::usage::Usage);
}
