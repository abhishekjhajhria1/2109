//! Keeps `include/brain.h` honest.
//!
//! The header is hand-written, which is the right call for a boundary this
//! small - but a hand-written header is a second source of truth, and a second
//! source of truth drifts. When it does, the failure is not a compile error.
//! Swift and Kotlin believe the header: declare a function that no longer
//! exists and you get a link error at best, and at worst you call a symbol
//! whose signature has quietly changed underneath you.
//!
//! So this compares the two lists and fails if either side knows about a
//! function the other does not. It does not check signatures - that would mean
//! parsing C, and the argument lists are short enough to review by eye. It
//! checks the thing that actually rots: which functions exist.

use std::collections::BTreeSet;
use std::fs;

/// Every `#[no_mangle] pub extern "C"` function in the crate.
fn exported() -> BTreeSet<String> {
    let source = fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/src/lib.rs"))
        .expect("the crate has a lib.rs");

    let mut found = BTreeSet::new();
    let mut armed = false;

    for line in source.lines() {
        let line = line.trim();

        // Only count declarations that are actually exported. A plain
        // `extern "C" fn` without `#[no_mangle]` is not in the dynamic
        // symbol table under that name, so a header declaring it would lie.
        if line == "#[no_mangle]" {
            armed = true;
            continue;
        }
        if !armed {
            continue;
        }

        if let Some(name) = line
            .strip_prefix("pub extern \"C\" fn ")
            .or_else(|| line.strip_prefix("pub unsafe extern \"C\" fn "))
            .and_then(|rest| rest.split('(').next())
        {
            found.insert(name.trim().to_owned());
        }
        armed = false;
    }

    found
}

/// Every `brain_*` name the header mentions, declaration or comment.
///
/// Comments count deliberately. A comment telling someone to call
/// `brain_string_free` is as load-bearing as the declaration, and one naming a
/// function that no longer exists sends a reader somewhere that is not there.
fn mentioned_in_header() -> BTreeSet<String> {
    let header = fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/include/brain.h"))
        .expect("the crate has a header");

    let mut found = BTreeSet::new();
    let bytes = header.as_bytes();

    for (start, _) in header.match_indices("brain_") {
        let end = bytes[start..]
            .iter()
            .position(|byte| !byte.is_ascii_alphanumeric() && *byte != b'_')
            .map(|offset| start + offset)
            .unwrap_or(header.len());

        let name = &header[start..end];
        // `brain.h`, `BRAIN_H` and the like are not functions.
        if name.len() > "brain_".len()
            && name.chars().all(|c| c.is_ascii_lowercase() || c == '_')
        {
            found.insert(name.to_owned());
        }
    }

    found
}

#[test]
fn the_header_and_the_crate_agree_on_which_functions_exist() {
    let exported = exported();
    let header = mentioned_in_header();

    assert!(
        !exported.is_empty(),
        "found no exported functions at all, which means this test is not reading what it thinks"
    );

    let missing: Vec<_> = exported.difference(&header).collect();
    assert!(
        missing.is_empty(),
        "exported but not in include/brain.h, so no Swift or Kotlin caller can reach them: {missing:?}"
    );

    let phantom: Vec<_> = header.difference(&exported).collect();
    assert!(
        phantom.is_empty(),
        "declared in include/brain.h but not exported, so a caller gets a link error: {phantom:?}"
    );
}

// ---------------------------------------------------------------------------
// REMOVED 2 Sep 2026, and it has to come back.
//
// `every_export_is_held_open_for_ios` used to live here. It read
// `app/ios/brain/keep.c` and asserted that every `brain_*` export was
// referenced in it. The Flutter app was deleted when the surfaces were taken
// back to nothing, so the file it reads no longer exists and the test could
// only fail.
//
// THE HAZARD IT GUARDED IS STILL REAL, and it is invisible until a device:
//
//   On Android the core is a shared library and every export survives. On iOS
//   it is a static archive, and a linker pulls a member out of an archive only
//   when something references a symbol in it. Dart's lookups happen at
//   runtime, so the linker sees no references at all - and without a `keep.c`
//   taking the address of each one, the app links, ships, and dies on the
//   first screen.
//
//   Adding an export and forgetting `keep.c` breaks nothing on Android,
//   nothing in a test run, and nothing on a Mac until somebody calls the new
//   function on a phone.
//
// WHEN AN iOS SURFACE IS REBUILT: restore this test in the same change as the
// pod. It was eleven lines - read the pod's `keep.c`, and assert every name in
// `exported()` appears in it as `&name,`. The old version is in
// `constellation-surfaces-removed-2026-09-02.zip`, `app/ios/brain/keep.c`.
// ---------------------------------------------------------------------------

/// The three rules in the header are the whole contract. If someone trims them
/// away as clutter, the next person to use this library leaks every reply.
#[test]
fn the_header_still_states_the_rules_a_caller_has_to_follow() {
    let header = fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/include/brain.h"))
        .expect("the crate has a header");

    for rule in ["brain_string_free", "NULL means failure", "may be NULL"] {
        assert!(header.contains(rule), "the header no longer explains: {rule}");
    }
}
