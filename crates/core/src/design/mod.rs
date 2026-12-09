//! The look's numbers and the rules they keep (ADR-0191).
//!
//! The colours, type sizes, spacing, radii, durations and springs of the
//! October look made better live here, and so do the rules over them: the hue
//! fence that keeps purple out (`rule-no-purple`) and the contrast floors that
//! keep every word readable. Those rules are logic, and rule 3 puts logic in
//! the core.
//!
//! The app keeps a copy, `app/lib/design/paper/tokens.dart`, because it paints
//! before the core opens: `WidgetsApp.color`, the loading frame and the "core
//! did not open" screen all come first. `paper_test.dart` parses
//! [`paper`]'s source and fails when the copy differs, as the extension's
//! `palette.cjs` does for the older palette. Exporting these through wire and
//! WASM waits for R3, when the extension takes the look.
//!
//! `metrics.dart` called this module "a stated debt" from September; this is
//! it, started with the slice.

pub mod fence;
pub mod paper;

pub use fence::{contrast, oklch, passes_fence, Oklch};
pub use paper::{fill_of, Argb, Colours, Fill, Spring, DARK, LIGHT};
