//! The tokens: the October look made better (ADR-0191).
//!
//! Every value here came from the drawing the owner said yes to on 6 Dec
//! 2026 (https://claude.ai/artifact/5WYyaaXfGqf1GNyKxQZQpY). A value may be
//! changed only to fix contrast or the hue fence, and the tests in
//! [`super::fence`] say which.
//!
//! **This file is parsed.** `app/test/paper_test.dart` reads it and compares
//! every colour, number and spring to the app's copy by name, so keep the
//! shapes below exactly as they are: one `name: 0xAARRGGBB,` per line inside
//! a `Colours { .. }`, one `pub const NAME: f64 = n;` or `: u32 = n;` per line
//! inside a `pub mod`, and one `Spring { response: r, damping: d }` per line.

use crate::day::BlockKind;

/// A colour as `0xAARRGGBB`, the way the app writes one.
pub type Argb = u32;

/// One theme's colours.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Colours {
    /// The page.
    pub ground: Argb,
    /// A sheet: one step above the page.
    pub sheet: Argb,
    /// Fields, and the bring-in discs in Calm.
    pub sunk: Argb,
    /// Between rows, and under section labels.
    pub hairline: Argb,
    /// A stronger rule, only where one is needed: a quiet button's edge.
    pub rule: Argb,
    /// Text, filled buttons, the + Ask key and the tab marker. There is no
    /// accent colour: buttons are ink (*"No colour, black buttons"*).
    pub ink: Argb,
    /// Section labels and past rows; times and sub-lines on a Pastel fill.
    pub ink_soft: Argb,
    /// Times, sub-lines and the date on the page and on a sheet.
    pub ink_faint: Argb,
    /// Words on a filled button.
    pub on_ink: Argb,
    /// A row under a finger.
    pub press: Argb,
    /// The page behind a sheet.
    pub scrim: Argb,
    /// Pastel: a class.
    pub class: Argb,
    /// Pastel: study, review and practice.
    pub study: Argb,
    /// Pastel: exercise.
    pub exercise: Argb,
    /// Pastel: personal things and errands.
    pub personal: Argb,
    /// Pastel: a deadline.
    pub deadline: Argb,
}

/// The light theme: ink on warm white.
pub const LIGHT: Colours = Colours {
    ground: 0xFFFAF8F4,
    sheet: 0xFFFFFFFF,
    sunk: 0xFFEFEBE4,
    hairline: 0xFFE3DED5,
    rule: 0xFFC9C3B8,
    ink: 0xFF1F2328,
    ink_soft: 0xFF4A5059,
    ink_faint: 0xFF646973,
    on_ink: 0xFFFFFFFF,
    press: 0x0E1F2328,
    scrim: 0x4D181613,
    class: 0xFFD9E8F5,
    study: 0xFFD5EEDF,
    exercise: 0xFFF9DFCD,
    personal: 0xFFF2E8C9,
    deadline: 0xFFF8DCD8,
};

/// The dark theme: warm light ink on a warm near-black, with deep, muted
/// fills - never olive or maroon.
pub const DARK: Colours = Colours {
    ground: 0xFF1A1917,
    sheet: 0xFF25231F,
    sunk: 0xFF131210,
    hairline: 0xFF302E2A,
    rule: 0xFF4A4640,
    ink: 0xFFEEEBE5,
    ink_soft: 0xFFC0BBB2,
    ink_faint: 0xFFA29D94,
    on_ink: 0xFF1A1917,
    press: 0x0FEEEBE5,
    scrim: 0x80000000,
    class: 0xFF263947,
    study: 0xFF293A32,
    exercise: 0xFF47342B,
    personal: 0xFF3D372F,
    deadline: 0xFF453130,
};

/// A kind of row, for its Pastel fill. Its word is always shown or spoken
/// with it: colour is never the only signal (I-35).
#[derive(Clone, Copy, PartialEq, Eq, Debug, PartialOrd, Ord)]
pub enum Fill {
    /// A class: soft blue.
    Class,
    /// Study, review and practice: mint.
    Study,
    /// Exercise: peach.
    Exercise,
    /// Personal things and errands: butter.
    Personal,
    /// A deadline: rose.
    Deadline,
}

impl Fill {
    /// Every fill, in the order the drawing lists them.
    pub const ALL: [Fill; 5] =
        [Fill::Class, Fill::Study, Fill::Exercise, Fill::Personal, Fill::Deadline];

    /// The fill's name on the wire.
    pub fn name(self) -> &'static str {
        match self {
            Fill::Class => "class",
            Fill::Study => "study",
            Fill::Exercise => "exercise",
            Fill::Personal => "personal",
            Fill::Deadline => "deadline",
        }
    }

    /// The word a reader hears for it, which is what makes the colour a
    /// second signal rather than the only one (I-35).
    pub fn word(self) -> &'static str {
        match self {
            Fill::Class => "Class",
            Fill::Study => "Study",
            Fill::Exercise => "Exercise",
            Fill::Personal => "Personal",
            Fill::Deadline => "Deadline",
        }
    }
}

impl Colours {
    /// This theme's colour for a fill.
    pub fn fill(&self, fill: Fill) -> Argb {
        match fill {
            Fill::Class => self.class,
            Fill::Study => self.study,
            Fill::Exercise => self.exercise,
            Fill::Personal => self.personal,
            Fill::Deadline => self.deadline,
        }
    }
}

/// A block's fill: what kind of thing it is, and a task due today reads as a
/// deadline. Rest and breaks sit plain.
pub fn fill_of(kind: BlockKind, due_today: bool) -> Option<Fill> {
    match kind {
        BlockKind::Class => Some(Fill::Class),
        BlockKind::Review | BlockKind::Learn | BlockKind::Practice | BlockKind::Revise => {
            Some(Fill::Study)
        }
        BlockKind::Exercise => Some(Fill::Exercise),
        BlockKind::Task if due_today => Some(Fill::Deadline),
        BlockKind::Task | BlockKind::Busy => Some(Fill::Personal),
        BlockKind::Rest | BlockKind::Break => None,
    }
}

/// A spring: how long it takes to settle, and how much it gives.
///
/// Response is in seconds; a damping ratio of 1 does not overshoot. This is
/// the pair Apple's tools speak in, and the app turns it into a stiffness
/// and damping for Flutter's `SpringDescription`.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Spring {
    /// Seconds to settle.
    pub response: f64,
    /// 1 is no overshoot; lower gives.
    pub damping: f64,
}

/// The springs, one per thing a finger or the day moves.
pub mod spring {
    use super::Spring;
    /// The squish on touch-down.
    pub const PRESS_IN: Spring = Spring { response: 0.09, damping: 1.0 };
    /// A soft settle on release.
    pub const PRESS_OUT: Spring = Spring { response: 0.42, damping: 0.62 };
    /// Sheets grow and shrink; scrolls glide.
    pub const SETTLE: Spring = Spring { response: 0.36, damping: 1.0 };
    /// A sheet let go with speed.
    pub const THROW: Spring = Spring { response: 0.36, damping: 0.82 };
    /// The content moving between tabs.
    pub const TAB: Spring = Spring { response: 0.3, damping: 1.0 };
    /// Day to Week.
    pub const ZOOM: Spring = Spring { response: 0.44, damping: 1.0 };
    /// The pen stroke of a tick.
    pub const TICK: Spring = Spring { response: 0.26, damping: 1.0 };
    /// The next row swelling into now.
    pub const SWELL: Spring = Spring { response: 0.46, damping: 0.78 };
    /// A kept thing set down at its time.
    pub const LAND: Spring = Spring { response: 0.46, damping: 0.66 };
    /// A switch's thumb: quick, with the smallest give as it lands.
    pub const SWITCH: Spring = Spring { response: 0.28, damping: 0.86 };
    /// Rows opening and closing as a list changes.
    pub const SHOW: Spring = Spring { response: 0.32, damping: 1.0 };
    /// Something growing out of the button that opened it, and back.
    pub const OPEN: Spring = Spring { response: 0.42, damping: 1.0 };
}

/// The tab marker's two edges, as stiffness and damping ratio: the leading
/// edge runs ahead, so the marker stretches as it moves.
pub mod marker {
    /// The trailing edge's stiffness.
    pub const STIFFNESS: f64 = 380.0;
    /// The trailing edge's damping ratio.
    pub const DAMPING: f64 = 0.8;
    /// The leading edge's stiffness.
    pub const LEAD_STIFFNESS: f64 = 560.0;
    /// The leading edge's damping ratio.
    pub const LEAD_DAMPING: f64 = 0.86;
}

/// Durations, in milliseconds, for what the system does. A finger's moves
/// are springs.
pub mod ms {
    /// Every move becomes this fade when the phone asks for less motion.
    pub const FADE: u32 = 140;
    /// A press's fill leaves (it arrives at once).
    pub const PRESS_OUT: u32 = 120;
    /// Calm and Pastel cross-fade.
    pub const ROWS: u32 = 300;
    /// The day drawing itself down to now, once a day.
    pub const DRAW: u32 = 700;
    /// Each row arriving as the drawn rule reaches it.
    pub const ROW_IN: u32 = 220;
    /// The sentence: the words that change leave.
    pub const SAY_OUT: u32 = 130;
    /// The words both sentences share glide to their places.
    pub const SAY_MOVE: u32 = 240;
    /// The new words rise in.
    pub const SAY_IN: u32 = 190;
    /// One new word after another.
    pub const SAY_STAGGER: u32 = 18;
    /// A toast arriving.
    pub const TOAST: u32 = 160;
    /// A toast staying.
    pub const TOAST_HOLD: u32 = 2400;
    /// A switch's track colour, under the thumb's spring.
    pub const SWITCH: u32 = 160;
}

/// A container growing from what was tapped, as fractions of the move.
pub mod grow {
    /// The key's or button's ink fades over the first part.
    pub const INK_OUT: f64 = 0.3;
    /// From a plain row, the paper fades in over the first part, so the list
    /// shows through and never a blank slab.
    pub const PAPER_IN: f64 = 0.3;
    /// The content starts to fade in here...
    pub const CONTENT_FROM: f64 = 0.15;
    /// ...and is all there by here.
    pub const CONTENT_TO: f64 = 0.4;
    /// The bottom and the sides arrive here; the top arrives at the end.
    pub const LEAD: f64 = 0.45;
    /// The page behind a grown sheet, dimmed this much at most.
    pub const SCRIM: f64 = 0.3;
}

/// Type sizes, in logical pixels before the reader's text scale.
pub mod size {
    /// The one sentence per screen, at 390 wide.
    pub const SAY: f64 = 42.0;
    /// The sentence at 360 wide and below.
    pub const SAY_MIN: f64 = 36.0;
    /// The sentence's width axis, in percent.
    pub const SAY_WIDTH: f64 = 80.0;
    /// The sentence's weight.
    pub const SAY_WEIGHT: f64 = 700.0;
    /// The sentence's tracking, in ems.
    pub const SAY_TRACK: f64 = -0.024;
    /// The now row's title (Plex 600; never a second sentence line).
    pub const FOCUS: f64 = 20.0;
    /// What you read.
    pub const BODY: f64 = 17.0;
    /// The smallest text anywhere.
    pub const SMALL: f64 = 15.0;
    /// A sheet's title, a reading, a figure in a sheet.
    pub const SHEET: f64 = 22.0;
    /// The Ask field.
    pub const FIELD: f64 = 19.0;
    /// Words on buttons, tabs and the + Ask key.
    pub const CONTROL: f64 = 16.0;
    /// A card's question.
    pub const PROMPT: f64 = 26.0;
    /// A card's answer.
    pub const ANSWER: f64 = 34.0;
    /// A tile's figure on Today (ADR-0195 §6): *12 cards*, *₹240*.
    pub const FIGURE: f64 = 26.0;
    /// A tile's figure when it is words - a name, a title - which may take
    /// two lines.
    pub const FIGURE_WORDS: f64 = 19.0;
}

/// Space, in logical pixels.
pub mod space {
    /// The smallest step.
    pub const S1: f64 = 4.0;
    /// Two steps.
    pub const S2: f64 = 8.0;
    /// Three.
    pub const S3: f64 = 12.0;
    /// Four.
    pub const S4: f64 = 16.0;
    /// Five.
    pub const S5: f64 = 24.0;
    /// Six.
    pub const S6: f64 = 32.0;
    /// The page's side margin.
    pub const GUTTER: f64 = 24.0;
    /// The side margin at [`NARROW`] and below.
    pub const GUTTER_NARROW: f64 = 20.0;
    /// The width at and below which the narrow margins apply.
    pub const NARROW: f64 = 370.0;
    /// The time column, as a multiple of the small text size, so it grows
    /// with the text.
    pub const TIME_COLUMN: f64 = 3.34;
    /// The time column at [`NARROW`] and below.
    pub const TIME_COLUMN_NARROW: f64 = 3.07;
    /// Between the time column and a row's words.
    pub const COLUMN_GAP: f64 = 14.0;
    /// The column gap at [`NARROW`] and below.
    pub const COLUMN_GAP_NARROW: f64 = 12.0;
    /// A drawn object: a coin, a glass, a bowl, cards.
    pub const PICTURE: f64 = 32.0;
    /// A Pastel fill's inset from the screen edge.
    pub const FILL_INSET: f64 = 10.0;
    /// Half the gap between two fills.
    pub const FILL_GAP: f64 = 3.0;
    /// The bar's height.
    pub const BAR: f64 = 64.0;
    /// The page left showing above a tall sheet.
    pub const SHEET_GAP: f64 = 56.0;
    /// A Today row's padding above and below its words, Roomy (ADR-0195).
    pub const ROW_PAD: f64 = 14.0;
    /// The same, Compact: the rows of a long day closer together.
    pub const ROW_PAD_COMPACT: f64 = 8.0;
    /// A Today row's least height, Roomy.
    pub const ROW_MIN: f64 = 56.0;
    /// The same, Compact. Never under 48, the least a finger is given.
    pub const ROW_MIN_COMPACT: f64 = 48.0;
    /// Above a section's name on Today, Roomy.
    pub const SECTION_GAP: f64 = 24.0;
    /// The same, Compact.
    pub const SECTION_GAP_COMPACT: f64 = 16.0;
    /// Between two tiles side by side, and between a tile and the next
    /// (ADR-0195 §6). A tile stands [`FILL_INSET`] from the screen's edge, as
    /// a Pastel fill does, so the two line up.
    pub const TILE_GAP: f64 = 10.0;
    /// A tile's padding around its words.
    pub const TILE_PAD: f64 = 14.0;
    /// A tile's least width, at 100% text: where two would be narrower than
    /// this times the reader's text size, each stands alone, full width.
    pub const TILE_MIN: f64 = 150.0;
    /// A tile's least height beside another, so a pair lines up.
    pub const TILE_HEIGHT: f64 = 118.0;
}

/// Corner radii, by role.
pub mod radius {
    /// A Pastel fill.
    pub const FILL: f64 = 18.0;
    /// Buttons and the + Ask key are pills.
    pub const ACTION: f64 = 999.0;
    /// A field.
    pub const FIELD: f64 = 14.0;
    /// A sheet's top corners.
    pub const SHEET: f64 = 28.0;
    /// A pressed row's shape.
    pub const PRESS: f64 = 12.0;
    /// A review card.
    pub const CARD: f64 = 24.0;
    /// A tile on Today.
    pub const TILE: f64 = 22.0;
}
