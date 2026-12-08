//! Every entry point that takes a handle enters the gate (ADR-0199, I-91).
//!
//! The app reads a handle on one isolate while writing it on another, and
//! the gate is all that keeps two threads from holding `&mut Brain` at once.
//! A new entry point that forgot it would compile, pass every single-threaded
//! test, and be undefined behaviour on the phone. So this reads `lib.rs` and
//! fails for any exported function taking a `Brain` that makes something of
//! the pointer before entering the gate - itself, or through `answering` -
//! unless it never touches the pointer and only hands it straight to another
//! entry point, which enters the gate reentrantly.

use std::fs;

/// Every way an entry point makes something of the raw pointer.
const TOUCHES: [&str; 6] = [
    "handle.as_mut()",
    "handle.as_ref()",
    "&mut *handle",
    "&*handle",
    "(*handle)",
    "Box::from_raw(handle",
];

#[test]
fn every_entry_point_that_takes_a_handle_enters_the_gate() {
    let source = fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/src/lib.rs"))
        .expect("the crate has a lib.rs");

    // Each exported function's name, signature and body.
    let mut functions = Vec::new();
    let mut rest = source.as_str();
    while let Some(at) = rest.find("extern \"C\" fn ") {
        let from = &rest[at + "extern \"C\" fn ".len()..];
        // A function ends at the first `}` alone at the start of a line.
        let end = from.find("\n}").map_or(from.len(), |i| i + 2);
        let whole = &from[..end];
        rest = &from[end..];
        let name = whole.split('(').next().unwrap_or_default().trim();
        let open = whole.find('{').unwrap_or(whole.len());
        functions.push((name, &whole[..open], &whole[open..]));
    }

    let mut checked = 0;
    let mut ungated = Vec::new();
    for &(name, signature, body) in &functions {
        let takes = signature.split("->").next().unwrap_or_default();
        if !takes.contains("Brain") {
            continue;
        }
        checked += 1;
        // Where the body first makes something of the pointer, if it does.
        let touches = TOUCHES.iter().filter_map(|t| body.find(t)).min();
        let entered = body.find("gate::enter()").or_else(|| body.find("answering("));
        let gated = match (entered, touches) {
            // The gate first, then the pointer.
            (Some(gate), Some(touch)) => gate < touch,
            (Some(_), None) => true,
            // Never touching the pointer itself, only handing it straight to
            // another entry point, which enters the gate (reentrantly).
            (None, None) => functions.iter().any(|&(other, _, _)| {
                other != name && body.contains(&format!("{other}(handle"))
            }),
            (None, Some(_)) => false,
        };
        if !gated {
            ungated.push(name.to_owned());
        }
    }

    assert!(checked > 150, "only {checked} entry points were found: the parse broke");
    assert!(
        ungated.is_empty(),
        "these make something of a handle before entering the gate (ADR-0199): {ungated:?}"
    );
}
