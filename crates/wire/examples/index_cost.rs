//! What the search index costs to build, and to keep up to date.
//!
//! ```text
//! cargo run -p brain-wire --release --example index_cost
//! ```
//!
//! Focused deliberately. `replay_cost` builds several 100k-op logs and takes
//! minutes, which makes it useless for comparing two versions of one function:
//! by the time the second run happens the machine is in a different state. This
//! builds one corpus and measures the two things that matter, so an A/B is two
//! adjacent runs rather than two afternoons.
#![allow(clippy::disallowed_types, clippy::disallowed_methods)]

use brain_core::projection::Projection;
use brain_core::search::Index;
use brain_core::session::Session;
use std::time::Instant;

const AT: f64 = 1_757_000_000_000.0;

fn ops_for(n: usize, shared: bool) -> Vec<brain_core::op::Op> {
    const WORDS: [&str; 12] = [
        "ratio",
        "shortcuts",
        "for",
        "the",
        "quant",
        "section",
        "a",
        "note",
        "on",
        "prime",
        "factors",
        "and",
    ];
    let mut session = Session::new();
    for i in 0..n {
        let title = if shared {
            let w = |k: usize| WORDS[(i * 7 + k * 13) % WORDS.len()];
            format!("{} {} {} {}", w(0), w(1), w(2), w(3))
        } else {
            format!("Item {i}")
        };
        let op = brain_wire::capture_saved_op(
            &format!("op-{i}"),
            AT,
            &format!("cap-{i}"),
            &format!("https://example.test/{i}"),
            &title,
            "article",
            &format!("hash-{i}"),
            440,
            None,
        )
        .expect("op");
        brain_wire::append(&mut session, &op).expect("appends");
    }
    let archive: serde_json::Value =
        serde_json::from_str(&brain_wire::export(&session, AT).expect("export")).expect("json");
    brain_core::migrate::decode(brain_core::SCHEMA_VERSION, &archive["ops"].to_string())
        .expect("decodes")
}

fn edits() -> Vec<brain_core::op::Op> {
    let mut session = Session::new();
    for k in 0..100 {
        let op = brain_wire::block_upserted_op(
            &format!("op-e{k}"),
            AT,
            "note-1",
            "block-1",
            None,
            k,
            &format!("ratio shortcuts revision {k}"),
        )
        .expect("op");
        brain_wire::append(&mut session, &op).expect("appends");
    }
    let archive: serde_json::Value =
        serde_json::from_str(&brain_wire::export(&session, AT).expect("export")).expect("json");
    brain_core::migrate::decode(brain_core::SCHEMA_VERSION, &archive["ops"].to_string())
        .expect("decodes")
}

/// Two hundred blocks written, then every one of them removed.
///
/// Deleting a note is not a rare event dressed up as one: it removes every
/// block it holds, at once, and each removal is its own op.
fn write_then_remove() -> (Vec<brain_core::op::Op>, Vec<brain_core::op::Op>) {
    let mut session = Session::new();
    let mut wrote = Vec::new();
    for k in 0..200u32 {
        let op = brain_wire::block_upserted_op(
            &format!("op-w{k}"),
            AT,
            "note-9",
            &format!("blk-{k}"),
            None,
            k,
            "ratio and proportion between two quantities",
        )
        .expect("op");
        wrote.push(op.clone());
        brain_wire::append(&mut session, &op).expect("appends");
    }
    for k in 0..200u32 {
        let op = brain_wire::block_removed_op(&format!("op-r{k}"), AT, &format!("blk-{k}"))
            .expect("op");
        brain_wire::append(&mut session, &op).expect("appends");
    }
    let archive: serde_json::Value =
        serde_json::from_str(&brain_wire::export(&session, AT).expect("export")).expect("json");
    let all =
        brain_core::migrate::decode(brain_core::SCHEMA_VERSION, &archive["ops"].to_string())
            .expect("decodes");
    let (written, removed) = all.split_at(wrote.len());
    (written.to_vec(), removed.to_vec())
}

fn best(runs: usize, mut work: impl FnMut() -> f64) -> f64 {
    (0..runs).map(|_| work()).fold(f64::MAX, f64::min)
}

fn main() {
    let edits = edits();

    for (label, shared) in [("unique tokens", false), ("shared vocabulary", true)] {
        let ops = ops_for(50_000, shared);

        let build = best(3, || {
            let mut index = Index::default();
            let started = Instant::now();
            for op in &ops {
                index.apply(op);
            }
            started.elapsed().as_secs_f64() * 1000.0
        });

        // The same corpus, then a hundred rewrites of one block.
        let rewrite = best(3, || {
            let mut index = Index::default();
            for op in &ops {
                index.apply(op);
            }
            let started = Instant::now();
            for op in &edits {
                index.apply(op);
            }
            started.elapsed().as_secs_f64() * 1000.0
        });

        println!(
            "{label:<18}  build 50k: {build:>7.1} ms   100 edits after: {rewrite:>7.1} ms"
        );
    }
    // Removals, against a corpus that grows. Same shape as the rewrite above:
    // the index finds the document to erase by scanning every document it has.
    println!();
    let (written, removed) = write_then_remove();
    for corpus in [5_000usize, 50_000] {
        let ops = ops_for(corpus, false);
        let took = best(3, || {
            let mut index = Index::default();
            for op in &ops {
                index.apply(op);
            }
            for op in &written {
                index.apply(op);
            }
            let started = Instant::now();
            for op in &removed {
                index.apply(op);
            }
            started.elapsed().as_secs_f64() * 1000.0
        });
        println!("removing 200 blocks, corpus of {corpus:>6}: {took:>8.1} ms");
    }
}
