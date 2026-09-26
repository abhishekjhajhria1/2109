//! Turning a photograph of a page into text that can be read back.
//!
//! # Where OCR happens, and why it is not here
//!
//! Recognising glyphs is the platform's job: `VNRecognizeTextRequest` on iOS,
//! ML Kit text recognition on Android. Both run on-device, both are free, both
//! are far better than anything we would write, and both send nothing anywhere.
//! Bringing an OCR engine into this workspace would mean a C dependency, a
//! build that needs system libraries, and a worse result. **We are not going to
//! write an OCR engine.**
//!
//! What every one of those APIs hands back is the same shape: **lines of text,
//! each with a box.** Not paragraphs, not reading order, not columns - lines,
//! in whatever order the recogniser found them. Turning that into prose is
//! geometry, it is a decision, and it is exactly the kind of thing that would
//! otherwise be written once in Swift and once in Kotlin and disagree about
//! two-column pages forever. So the boundary is:
//!
//! ```text
//!   camera ──> platform OCR ──> Vec<Line> ──> here ──> paragraphs ──> ops
//!            (perception)      (the seam)    (meaning)
//! ```
//!
//! Which is the same boundary the microphone has. A recogniser turns signal
//! into words; the core turns words into knowledge. Voice, OCR and the browser
//! extension all converge on the same next step - [`crate::lexicon`] - and
//! that convergence is why a photograph of a textbook, kept as a note, is
//! found from the same concepts a captured web page is filed against
//! (ADR-0090). Only the web page lights a star: a note is read against the
//! syllabus when asked, and never files itself.
//!
//! # Determinism
//!
//! Every rule below is a comparison between two numbers that arrived from
//! outside. Nothing accumulates, nothing is averaged into a new coordinate, and
//! no threshold is a fraction of a value computed from another fraction - so
//! the same boxes give the same paragraphs on every target. That matters for
//! I-9 the same way the scheduler's arithmetic does.

/// One line of recognised text and the box it occupied.
///
/// Coordinates are in whatever unit the recogniser used, with **y increasing
/// downward** - the convention both platforms report in. Only the relationships
/// between boxes are read, never the absolute values, so pixels, points and
/// normalised 0-1 all work as long as one scan is consistent with itself.
#[derive(Clone, PartialEq, Debug)]
pub struct Line {
    /// The text of the line, as recognised.
    pub text: String,
    /// Left edge.
    pub left: f32,
    /// Top edge.
    pub top: f32,
    /// Right edge.
    pub right: f32,
    /// Bottom edge.
    pub bottom: f32,
}

impl Line {
    /// A line, from its text and box.
    pub fn new(text: impl Into<String>, left: f32, top: f32, right: f32, bottom: f32) -> Self {
        Self { text: text.into(), left, top, right, bottom }
    }

    /// How tall the line is.
    pub fn height(&self) -> f32 {
        self.bottom - self.top
    }
}

/// Everything one photograph produced.
#[derive(Clone, PartialEq, Debug, Default)]
pub struct Scan {
    lines: Vec<Line>,
}

/// A gutter has to be this many times the median line height before it counts
/// as a column break rather than a wide word gap.
///
/// Three is deliberately generous. A false column split shatters a paragraph
/// into two unreadable halves; a missed one produces prose that reads across a
/// gutter, which is wrong but still legible and still matches concepts. When a
/// heuristic has an asymmetric failure, lean into the recoverable side.
const GUTTER: f32 = 3.0;

/// A vertical gap larger than this many median line heights ends a paragraph.
///
/// Set just above one because consecutive lines of a paragraph are typically
/// separated by a fraction of their own height, and a blank line between
/// paragraphs is worth roughly a whole one.
const PARAGRAPH_GAP: f32 = 0.9;

impl Scan {
    /// A scan from the lines a recogniser reported, in any order.
    pub fn new(lines: Vec<Line>) -> Self {
        Self { lines }
    }

    /// The lines as given.
    pub fn lines(&self) -> &[Line] {
        &self.lines
    }

    /// Whether the recogniser found anything at all.
    pub fn is_empty(&self) -> bool {
        self.lines.iter().all(|line| line.text.trim().is_empty())
    }

    /// The page as paragraphs, in reading order.
    ///
    /// Columns left to right, lines top to bottom within each, and lines joined
    /// into paragraphs. See [`Scan::text`] for the whole thing as one string.
    pub fn paragraphs(&self) -> Vec<String> {
        let kept: Vec<&Line> =
            self.lines.iter().filter(|line| !line.text.trim().is_empty()).collect();
        if kept.is_empty() {
            return Vec::new();
        }

        let unit = median_height(&kept);
        let mut out = Vec::new();

        for column in columns(&kept, unit) {
            let mut ordered = column;
            // Top to bottom; left to right settles two lines on one baseline,
            // which happens when a recogniser splits a line at a wide gap.
            ordered.sort_by(|a, b| a.top.total_cmp(&b.top).then(a.left.total_cmp(&b.left)));

            let mut current = String::new();
            let mut previous: Option<&Line> = None;

            for line in ordered {
                let text = line.text.trim();
                let breaks = match previous {
                    None => false,
                    Some(before) => line.top - before.bottom > unit * PARAGRAPH_GAP,
                };

                if breaks && !current.is_empty() {
                    out.push(std::mem::take(&mut current));
                }

                if current.is_empty() {
                    current.push_str(text);
                } else {
                    join(&mut current, text);
                }
                previous = Some(line);
            }

            if !current.is_empty() {
                out.push(current);
            }
        }

        out
    }

    /// The page as one string, paragraphs separated by a blank line.
    ///
    /// Which is markdown, and therefore already the shape a note is stored in.
    pub fn text(&self) -> String {
        self.paragraphs().join("\n\n")
    }
}

/// A row of a bar has to be this many lines wide before it is a bar.
///
/// Three, because two short words side by side is a caption and a value, or a
/// label and a number, and both of those are content. Three or more evenly
/// spaced plain words at an edge of a screen is a tab bar in every app either
/// platform ships.
const BAR_ITEMS: usize = 3;

/// The longest a bar's label may be, in words.
///
/// Two: `Home`, `Search`, `My Library`, `For you`. A third word is a sentence
/// starting, and a sentence is not a button.
const BAR_WORDS: usize = 2;

/// How much of the top and bottom of a shot furniture is allowed to live in.
///
/// A fifth. A status bar and an app header fit inside the top fifth of a phone
/// screenshot and a tab bar fits inside the bottom fifth, and nothing in the
/// middle of a screen is chrome. This is the constraint that stops the bar rule
/// from reaching into a page and eating a row of a table.
const EDGE_BAND: f32 = 0.2;

/// How far apart two lines' tops may be and still be one row.
///
/// Half a line height. Recognisers report the two halves of a status bar with
/// tops a pixel or two apart, never a whole line apart.
const SAME_ROW: f32 = 0.5;

/// A screenshot: a page with the app's own furniture printed on it.
///
/// # Why this is not just [`Scan`]
///
/// The share sheet's most common arrival is not a photograph of a book. It is a
/// screenshot - of a question in a PDF reader, a post, a message, a page of a
/// course app - and a screenshot carries things a page never has: a clock, a
/// battery, a carrier, a tab bar, a row of buttons. Read as a page they are
/// welded into the prose:
///
/// ```text
///   9:41 5G 87%  If x is a positive integer ... Home Search Library You
/// ```
///
/// That string is what gets stored as the note, matched against the syllabus,
/// and shown back to the person a month later. The furniture is not merely
/// untidy: `Library` and `You` are words, they go into the lexicon's scan like
/// any others, and a tab bar can light a star.
///
/// # The rules, and why there are only two
///
/// Both are geometry and spelling, both can be checked by eye against the
/// screenshot they came from, and neither knows anything about any particular
/// app. There is no list of applications, no template, and nothing learned.
///
/// 1. **A status row.** The topmost row of the shot, dropped whole if anything
///    on it is a clock. The battery and the carrier are on that row too and are
///    the same furniture; a photographed page does not have a bare clock alone
///    across its top.
/// 2. **A bar.** Three or more plain words in one row at the top or bottom
///    edge, spaced further apart than a word gap. That is a tab bar or a
///    toolbar.
///
/// **Plain words is load-bearing.** A bar's labels are letters: `Home`,
/// `Search`, `For you`. Answer options are not - `(A) 12` has a bracket and a
/// digit - and a row of answer options at the bottom of a screenshot of a
/// question is the single most valuable thing this whole path exists to carry.
/// Requiring letters and spaces costs nothing and makes that failure
/// impossible rather than unlikely.
///
/// # What it deliberately does not do
///
/// It does not drop a lone short line at the top, which would be the obvious
/// third rule and would catch an app's title bar. It would also eat
/// `Bayes' theorem` standing as a heading. **Furniture that survives is
/// untidy; a heading that is dropped is gone**, and the same asymmetry that
/// sets [`GUTTER`] generously sets this rule out of existence.
///
/// Everything removed is kept in [`Shot::furniture`] so a surface can show it
/// and a person can see the rule was right.
#[derive(Clone, PartialEq, Debug, Default)]
pub struct Shot {
    content: Vec<Line>,
    furniture: Vec<Line>,
}

impl Shot {
    /// Reads a screenshot, separating the page from the app around it.
    pub fn read(scan: Scan) -> Self {
        let lines: Vec<Line> =
            scan.lines().iter().filter(|line| !line.text.trim().is_empty()).cloned().collect();
        if lines.is_empty() {
            return Self::default();
        }

        let unit = median_height(&lines.iter().collect::<Vec<_>>());
        let mut dropped = vec![false; lines.len()];

        let rows = rows(&lines, unit);
        let (top, bottom) = extent(&lines);
        let band = (bottom - top) * EDGE_BAND;

        for (index, row) in rows.iter().enumerate() {
            let at_top = index == 0;
            let near_edge = row
                .iter()
                .all(|&i| lines[i].bottom <= top + band || lines[i].top >= bottom - band);

            let furniture = (at_top && row.iter().any(|&i| is_clock(&lines[i].text)))
                || (near_edge && is_bar(row, &lines, unit));

            if furniture {
                for &i in row {
                    dropped[i] = true;
                }
            }
        }

        let mut content = Vec::new();
        let mut furniture = Vec::new();
        for (index, line) in lines.into_iter().enumerate() {
            if dropped[index] {
                furniture.push(line);
            } else {
                content.push(line);
            }
        }

        Self { content, furniture }
    }

    /// The page, with the app taken off it. Read this as any other scan.
    pub fn page(&self) -> Scan {
        Scan::new(self.content.clone())
    }

    /// The lines that were app furniture, in the order they were found.
    ///
    /// Returned rather than discarded so a surface can say *what* it removed.
    /// A rule nobody can inspect is a rule nobody can correct.
    pub fn furniture(&self) -> &[Line] {
        &self.furniture
    }

    /// The page as one string, paragraphs separated by a blank line.
    pub fn text(&self) -> String {
        self.page().text()
    }

    /// Whether anything survived.
    pub fn is_empty(&self) -> bool {
        self.content.is_empty()
    }
}

/// Below this many words there is not enough on the screen to say what it is.
///
/// A dozen. A chart's axis labels, a card title, a notification, the top of an
/// app before it has loaded - all land under it, and all of them would
/// otherwise be sorted confidently into whichever bucket their punctuation
/// happened to suggest. **Saying nothing is a real answer** and the surface has
/// to be able to give it.
const SLIGHT: usize = 12;

/// How many different option letters make a row of options.
///
/// Three. Two is `(a + b)` and a stray initial; three of A, B, C, D or E in one
/// piece of text is a multiple-choice question and nothing else.
const OPTIONS: usize = 3;

/// What a piece of captured text is, as far as its own shape can say.
///
/// The one distinction worth drawing for an exam app, because it is the fork in
/// what should happen next: **is this something to attempt, or something to
/// read?** A question wants a workings page and a timer. A passage wants
/// highlighting and a note. Getting the fork right is most of what makes the
/// arrival feel like it was understood rather than filed.
///
/// Deliberately three values and no confidence score. Every one of them is a
/// sentence about the text that a person can check by looking at it.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub enum Sort {
    /// It asks something, or it offers lettered options.
    Question,
    /// Prose.
    Passage,
    /// Too little text to tell, and the honest answer is to say so.
    #[default]
    Slight,
}

impl Sort {
    /// What this text looks like.
    pub fn of(text: &str) -> Self {
        if text.split_whitespace().count() < SLIGHT {
            return Sort::Slight;
        }
        if text.contains('?') || option_letters(text) >= OPTIONS {
            return Sort::Question;
        }
        Sort::Passage
    }

    /// The sort, as a word, for a wire payload.
    pub const fn word(self) -> &'static str {
        match self {
            Sort::Question => "question",
            Sort::Passage => "passage",
            Sort::Slight => "slight",
        }
    }
}

/// How many distinct option letters the text marks, of A to E.
///
/// A marker is a letter on its own at a word boundary, closed by a bracket or a
/// full stop: `(A)`, `A)`, `A.`, and the same in lower case. Counting *distinct*
/// letters rather than markers is what makes a stray initial harmless - one
/// `B.` is a name, three of A, B and C is a question.
fn option_letters(text: &str) -> usize {
    let mut seen = [false; 5];
    for word in text.split_whitespace() {
        let word = word.strip_prefix('(').unwrap_or(word);
        let mut chars = word.chars();
        let (Some(letter), Some(close)) = (chars.next(), chars.next()) else {
            continue;
        };
        if close != ')' && close != '.' {
            continue;
        }
        let index = match letter.to_ascii_lowercase() {
            found @ 'a'..='e' => found as usize - 'a' as usize,
            _ => continue,
        };
        seen[index] = true;
    }
    seen.iter().filter(|found| **found).count()
}

/// Groups lines into rows by their tops, each row left to right.
///
/// Rows come back top to bottom, which is what lets the caller call the first
/// one the status row without asking anything else.
fn rows(lines: &[Line], unit: f32) -> Vec<Vec<usize>> {
    let mut order: Vec<usize> = (0..lines.len()).collect();
    order.sort_by(|&a, &b| {
        lines[a].top.total_cmp(&lines[b].top).then(lines[a].left.total_cmp(&lines[b].left))
    });

    let mut out: Vec<Vec<usize>> = Vec::new();
    for index in order {
        let joins = out
            .last()
            .and_then(|row| row.first())
            .is_some_and(|&first| lines[index].top - lines[first].top <= unit * SAME_ROW);

        if joins {
            // The `if` above joined `index` to the row this reads back, so the
            // vector cannot be empty here. Structural, not an assumption about
            // input: no document produces one and not the other.
            #[allow(clippy::expect_used)]
            out.last_mut().expect("a row exists if one joined it").push(index);
        } else {
            out.push(vec![index]);
        }
    }
    out
}

/// The top of the topmost line and the bottom of the lowest.
fn extent(lines: &[Line]) -> (f32, f32) {
    let mut top = f32::INFINITY;
    let mut bottom = f32::NEG_INFINITY;
    for line in lines {
        top = top.min(line.top);
        bottom = bottom.max(line.bottom);
    }
    (top, bottom)
}

/// Whether a row is a bar of controls rather than a line of text.
fn is_bar(row: &[usize], lines: &[Line], unit: f32) -> bool {
    if row.len() < BAR_ITEMS {
        return false;
    }
    if !row.iter().all(|&i| is_label(&lines[i].text)) {
        return false;
    }

    // Spacing: every gap between neighbours wider than a line is tall. Words in
    // a sentence sit a fraction of their height apart; buttons are spread to
    // fill the width.
    let mut spread: Vec<&Line> = row.iter().map(|&i| &lines[i]).collect();
    spread.sort_by(|a, b| a.left.total_cmp(&b.left));
    spread.windows(2).all(|pair| pair[1].left - pair[0].right > unit)
}

/// Whether a fragment is a plain word or two, of the kind a button is labelled
/// with.
///
/// Letters and single spaces only. A digit, a bracket, a full stop or a colon
/// all mean this is a value, an option or a sentence, and none of those is a
/// button.
fn is_label(text: &str) -> bool {
    let text = text.trim();
    if text.is_empty() {
        return false;
    }
    if !text.chars().all(|c| c.is_alphabetic() || c == ' ') {
        return false;
    }
    text.split_whitespace().count() <= BAR_WORDS
}

/// Whether a fragment is a clock reading.
///
/// `9:41`, `09:41`, `9:41 AM`. Written out rather than matched with a regular
/// expression because the crate has no regex dependency and this is four
/// comparisons.
fn is_clock(text: &str) -> bool {
    let text = text.trim();
    let (time, suffix) = match text.split_once(' ') {
        Some((time, rest)) => (time, rest.trim()),
        None => (text, ""),
    };

    let meridiem = suffix.is_empty()
        || matches!(suffix.to_ascii_lowercase().as_str(), "am" | "pm" | "a.m." | "p.m.");
    if !meridiem {
        return false;
    }

    let Some((hours, minutes)) = time.split_once(':') else {
        return false;
    };
    let digits = |part: &str, most: usize| {
        !part.is_empty() && part.len() <= most && part.chars().all(|c| c.is_ascii_digit())
    };
    digits(hours, 2) && minutes.len() == 2 && digits(minutes, 2)
}

/// Appends a line to a paragraph in progress, repairing a word split across it.
///
/// A trailing hyphen followed by a lower-case letter is a word broken by the
/// line break, and the hyphen is typesetting rather than spelling. A trailing
/// hyphen followed by anything else - a capital, a digit - is left alone,
/// because `Anglo-` at a line end before `Saxon` is the same shape as a real
/// compound and guessing wrong there invents a word.
fn join(paragraph: &mut String, next: &str) {
    let broken = paragraph.ends_with('-')
        && next.chars().next().is_some_and(|first| first.is_lowercase());

    if broken {
        paragraph.pop();
        paragraph.push_str(next);
    } else {
        paragraph.push(' ');
        paragraph.push_str(next);
    }
}

/// The median line height, which every other threshold is expressed in.
///
/// A median rather than a mean: one enormous heading should not stretch the
/// unit that decides whether body lines are in the same paragraph.
fn median_height(lines: &[&Line]) -> f32 {
    let mut heights: Vec<f32> = lines.iter().map(|line| line.height()).collect();
    heights.sort_by(f32::total_cmp);
    let middle = heights[heights.len() / 2];
    if middle > 0.0 {
        middle
    } else {
        // Degenerate boxes. Any positive unit beats dividing the page into one
        // paragraph per line, and this only happens on malformed input.
        1.0
    }
}

/// Splits lines into columns at vertical gutters no line crosses.
///
/// A sweep, not a clustering: sort every line by its left edge, walk them
/// keeping the rightmost edge seen so far, and cut wherever the next line
/// starts well clear of it. That finds a true gutter - a vertical band of the
/// page nothing occupies - and cannot be fooled into splitting a single column
/// of ragged text, because in ragged text some line always spans the gap.
fn columns<'a>(lines: &[&'a Line], unit: f32) -> Vec<Vec<&'a Line>> {
    let mut by_left: Vec<&Line> = lines.to_vec();
    by_left.sort_by(|a, b| a.left.total_cmp(&b.left).then(a.top.total_cmp(&b.top)));

    let mut out: Vec<Vec<&Line>> = Vec::new();
    let mut current: Vec<&Line> = Vec::new();
    let mut reach = f32::NEG_INFINITY;

    for line in by_left {
        if !current.is_empty() && line.left - reach > unit * GUTTER {
            out.push(std::mem::take(&mut current));
            reach = f32::NEG_INFINITY;
        }
        reach = reach.max(line.right);
        current.push(line);
    }

    if !current.is_empty() {
        out.push(current);
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::ConceptId;
    use crate::lexicon::Lexicon;

    /// A line of body text on a 10-unit grid: rows are 10 apart, glyphs 8 tall.
    fn body(text: &str, left: f32, row: f32) -> Line {
        Line::new(text, left, row * 10.0, left + 100.0, row * 10.0 + 8.0)
    }

    #[test]
    fn consecutive_lines_become_one_paragraph() {
        let scan = Scan::new(vec![
            body("The base rate is how common", 0.0, 0.0),
            body("the condition is before any test.", 0.0, 1.0),
        ]);

        assert_eq!(
            scan.paragraphs(),
            ["The base rate is how common the condition is before any test."]
        );
    }

    #[test]
    fn a_blank_line_starts_a_new_paragraph() {
        let scan = Scan::new(vec![
            body("First thought.", 0.0, 0.0),
            body("Still the first.", 0.0, 1.0),
            // Row 3 rather than 2: a line's worth of nothing in between.
            body("A second thought.", 0.0, 3.0),
        ]);

        assert_eq!(scan.paragraphs(), ["First thought. Still the first.", "A second thought."]);
    }

    #[test]
    fn a_hyphen_at_a_line_break_is_repaired() {
        let scan = Scan::new(vec![
            body("This is prime factori-", 0.0, 0.0),
            body("sation, more or less.", 0.0, 1.0),
        ]);
        assert_eq!(scan.paragraphs(), ["This is prime factorisation, more or less."]);
    }

    #[test]
    fn a_hyphen_before_a_capital_is_left_alone() {
        let scan =
            Scan::new(vec![body("The Anglo-", 0.0, 0.0), body("Saxon period", 0.0, 1.0)]);
        assert_eq!(scan.paragraphs(), ["The Anglo- Saxon period"]);
    }

    #[test]
    fn two_columns_are_read_down_then_across() {
        // Left column at x 0-100, right at x 200-300. The gutter is 100 wide
        // against a median height of 8, which clears the threshold.
        let scan = Scan::new(vec![
            Line::new("left one", 0.0, 0.0, 100.0, 8.0),
            Line::new("right one", 200.0, 0.0, 300.0, 8.0),
            Line::new("left two", 0.0, 10.0, 100.0, 18.0),
            Line::new("right two", 200.0, 10.0, 300.0, 18.0),
        ]);

        assert_eq!(scan.paragraphs(), ["left one left two", "right one right two"]);
    }

    #[test]
    fn ragged_single_column_text_is_never_split_into_columns() {
        // Lines of wildly different widths, which a clustering approach on left
        // or right edges would happily tear apart.
        let scan = Scan::new(vec![
            Line::new("a very long line indeed", 0.0, 0.0, 300.0, 8.0),
            Line::new("short", 0.0, 10.0, 40.0, 18.0),
            Line::new("medium length here", 0.0, 20.0, 180.0, 28.0),
        ]);

        assert_eq!(scan.paragraphs().len(), 1);
    }

    #[test]
    fn an_indented_column_that_no_line_reaches_over_is_still_one_column() {
        // Second line indented, but the first spans the whole width, so there
        // is no vertical band the page leaves empty.
        let scan = Scan::new(vec![
            Line::new("heading across the page", 0.0, 0.0, 300.0, 8.0),
            Line::new("indented body", 40.0, 10.0, 300.0, 18.0),
        ]);
        assert_eq!(scan.paragraphs(), ["heading across the page indented body"]);
    }

    #[test]
    fn lines_arriving_out_of_order_are_still_read_in_order() {
        let scan = Scan::new(vec![
            body("third", 0.0, 2.0),
            body("first", 0.0, 0.0),
            body("second", 0.0, 1.0),
        ]);
        assert_eq!(scan.paragraphs(), ["first second third"]);
    }

    #[test]
    fn empty_lines_and_empty_scans_produce_nothing() {
        assert!(Scan::default().paragraphs().is_empty());
        assert!(Scan::new(vec![body("   ", 0.0, 0.0)]).paragraphs().is_empty());
        assert!(Scan::new(vec![body("  ", 0.0, 0.0)]).is_empty());
    }

    #[test]
    fn the_text_of_a_page_is_markdown_paragraphs() {
        let scan = Scan::new(vec![body("One.", 0.0, 0.0), body("Two.", 0.0, 3.0)]);
        assert_eq!(scan.text(), "One.\n\nTwo.");
    }

    #[test]
    fn a_photograph_lands_in_the_graph_the_same_way_a_page_does() {
        // The whole point of the module: after this step, OCR text is just
        // text, and the lexicon does not care where it came from.
        let mut lex = Lexicon::new();
        lex.insert(ConceptId::new("p/bayes"), "Bayes' theorem");
        lex.insert(ConceptId::new("p/base-rates"), "Base rates");

        let scan = Scan::new(vec![
            body("Bayes' theorem starts from base", 0.0, 0.0),
            body("rates, not from the test.", 0.0, 1.0),
        ]);

        assert_eq!(
            lex.concepts_in(&scan.text()),
            [ConceptId::new("p/bayes"), ConceptId::new("p/base-rates")]
        );
    }

    // ---- Screenshots -----------------------------------------------------
    //
    // The fixtures below are a phone screenshot on the same 10-unit grid: rows
    // 0 to 19, glyphs 8 tall, so the shot spans 198 units and the edge bands
    // are the top and bottom 39.6 - rows 0 to 3, and rows 16 to 19.

    /// A fragment of a row, with its own width, at a given row.
    fn frag(text: &str, left: f32, right: f32, row: f32) -> Line {
        Line::new(text, left, row * 10.0, right, row * 10.0 + 8.0)
    }

    /// Four lines of prose down the middle of the shot, rows 8 to 11.
    fn prose() -> Vec<Line> {
        vec![
            frag("If x is a positive integer, the", 0.0, 300.0, 8.0),
            frag("remainder when x is divided by", 0.0, 300.0, 9.0),
            frag("7 is 3. What is the remainder", 0.0, 300.0, 10.0),
            frag("when 2x is divided by 7?", 0.0, 200.0, 11.0),
        ]
    }

    /// A status bar: a clock, a network, a battery.
    fn status() -> Vec<Line> {
        vec![
            frag("9:41", 0.0, 30.0, 0.0),
            frag("5G", 250.0, 275.0, 0.0),
            frag("87%", 285.0, 320.0, 0.0),
        ]
    }

    /// A tab bar across the bottom.
    fn tabs() -> Vec<Line> {
        vec![
            frag("Home", 0.0, 40.0, 19.0),
            frag("Practice", 80.0, 130.0, 19.0),
            frag("Series", 170.0, 220.0, 19.0),
            frag("You", 270.0, 300.0, 19.0),
        ]
    }

    // ---- What a piece of text is -----------------------------------------

    #[test]
    fn a_question_mark_makes_a_question() {
        assert_eq!(
            Sort::of(
                "If x is a positive integer, what is the remainder when 2x is divided by 7?"
            ),
            Sort::Question
        );
    }

    #[test]
    fn lettered_options_make_a_question_with_no_question_mark() {
        // Data sufficiency and sentence correction both routinely state rather
        // than ask, and both are unmistakably questions.
        assert_eq!(
            Sort::of(
                "The value of x can be determined from the statements below. \
                 (A) one alone (B) two alone (C) both together"
            ),
            Sort::Question
        );
    }

    #[test]
    fn prose_is_a_passage() {
        assert_eq!(
            Sort::of(
                "Bayes' theorem starts from the base rate, which is how common a \
                 condition is before any test has been run at all."
            ),
            Sort::Passage
        );
    }

    #[test]
    fn a_handful_of_words_is_too_little_to_sort() {
        assert_eq!(Sort::of("Chapter 4 Probability"), Sort::Slight);
        // Even with a question mark. Punctuation on a fragment is not evidence.
        assert_eq!(Sort::of("Why?"), Sort::Slight);
        assert_eq!(Sort::of(""), Sort::Slight);
    }

    #[test]
    fn two_initials_are_not_a_multiple_choice_question() {
        // The false positive worth pinning: `A.` and `B.` in ordinary prose are
        // initials, and it takes three distinct letters to be options.
        assert_eq!(
            Sort::of(
                "The result is usually credited to A. Kolmogorov and to B. Gnedenko, \
                 who wrote it up rather later than he did."
            ),
            Sort::Passage
        );
    }

    #[test]
    fn a_shot_of_a_question_sorts_as_one_after_the_furniture_comes_off() {
        let mut lines = status();
        lines.extend(prose());
        lines.extend(tabs());
        assert_eq!(Sort::of(&Shot::read(Scan::new(lines)).text()), Sort::Question);
    }

    #[test]
    fn a_status_bar_is_not_part_of_the_page() {
        let mut lines = status();
        lines.extend(prose());
        let shot = Shot::read(Scan::new(lines));

        assert!(!shot.text().contains("9:41"));
        assert!(!shot.text().contains("87%"));
        assert!(shot.text().starts_with("If x is a positive integer"));
    }

    #[test]
    fn a_tab_bar_is_not_part_of_the_page() {
        let mut lines = prose();
        lines.extend(tabs());
        let shot = Shot::read(Scan::new(lines));

        assert!(!shot.text().contains("Home"));
        assert!(!shot.text().contains("Practice"));
        assert!(shot.text().ends_with("when 2x is divided by 7?"));
    }

    #[test]
    fn answer_options_are_never_mistaken_for_a_tab_bar() {
        // The worst thing this module could do. A row of options sits exactly
        // where a tab bar sits, has exactly as many items, and is spaced
        // exactly as widely. Only the brackets and the digits tell them apart,
        // which is why `is_label` demands letters.
        let mut lines = prose();
        lines.extend(vec![
            frag("(A) 1", 0.0, 40.0, 19.0),
            frag("(B) 3", 80.0, 120.0, 19.0),
            frag("(C) 5", 170.0, 210.0, 19.0),
            frag("(D) 6", 270.0, 310.0, 19.0),
        ]);
        let shot = Shot::read(Scan::new(lines));

        for option in ["(A) 1", "(B) 3", "(C) 5", "(D) 6"] {
            assert!(shot.text().contains(option), "lost the options: {}", shot.text());
        }
        assert!(shot.furniture().is_empty());
    }

    #[test]
    fn a_heading_at_the_top_is_kept_because_there_is_no_rule_that_would_drop_it() {
        // The deliberate omission, pinned. A lone short line at the top edge is
        // the shape of an app's title bar and also the shape of a heading, and
        // the module chooses to keep both.
        let mut lines = vec![frag("Conditional probability", 0.0, 200.0, 0.0)];
        lines.extend(prose());
        let shot = Shot::read(Scan::new(lines));

        assert!(shot.text().starts_with("Conditional probability"));
        assert!(shot.furniture().is_empty());
    }

    #[test]
    fn three_words_in_the_middle_of_a_page_are_content() {
        // Same shape as a tab bar, nowhere near an edge. A row of a table, or
        // three terms of a sequence.
        let mut lines = prose();
        lines.extend(vec![
            frag("even", 0.0, 40.0, 13.0),
            frag("odd", 80.0, 120.0, 13.0),
            frag("prime", 170.0, 210.0, 13.0),
        ]);
        lines.push(frag("tail", 0.0, 100.0, 19.0));
        let shot = Shot::read(Scan::new(lines));

        assert!(shot.text().contains("even odd prime"));
    }

    #[test]
    fn two_labels_side_by_side_are_not_a_bar() {
        let mut lines = prose();
        lines.extend(vec![frag("Cancel", 0.0, 50.0, 19.0), frag("Done", 250.0, 300.0, 19.0)]);
        let shot = Shot::read(Scan::new(lines));

        assert!(shot.text().contains("Cancel"));
    }

    #[test]
    fn words_a_word_gap_apart_are_a_sentence_not_a_bar() {
        // Three plain words at the bottom edge, but sitting as close together
        // as words in a line do. Spacing is the whole difference.
        let mut lines = prose();
        lines.extend(vec![
            frag("the", 0.0, 20.0, 19.0),
            frag("quick", 24.0, 60.0, 19.0),
            frag("fox", 64.0, 90.0, 19.0),
        ]);
        let shot = Shot::read(Scan::new(lines));

        assert!(shot.text().contains("the quick fox"));
    }

    #[test]
    fn a_ratio_is_not_a_clock() {
        // `3:4` has the punctuation of a time and not the shape of one. A
        // minute is two digits.
        let mut lines = vec![frag("ratio", 0.0, 40.0, 0.0), frag("3:4", 80.0, 110.0, 0.0)];
        lines.extend(prose());
        let shot = Shot::read(Scan::new(lines));

        assert!(shot.text().contains("3:4"));
        assert!(shot.furniture().is_empty());
    }

    #[test]
    fn a_clock_lower_down_the_page_is_left_alone() {
        // Only the topmost row is the status row. A time in the body of a
        // question - "the train leaves at 9:41" - is the question.
        let mut lines = prose();
        lines.push(frag("9:41", 0.0, 30.0, 13.0));
        let shot = Shot::read(Scan::new(lines));

        assert!(shot.text().contains("9:41"));
    }

    #[test]
    fn what_was_removed_is_kept_so_it_can_be_shown() {
        let mut lines = status();
        lines.extend(prose());
        lines.extend(tabs());
        let shot = Shot::read(Scan::new(lines));

        let removed: Vec<&str> =
            shot.furniture().iter().map(|line| line.text.as_str()).collect();
        assert_eq!(removed, ["9:41", "5G", "87%", "Home", "Practice", "Series", "You"]);
    }

    #[test]
    fn a_tab_bar_does_not_light_a_star() {
        // The damage the module exists to prevent, stated as the user would
        // see it: a course app with a `Series` tab, and a syllabus that has a
        // concept by that name. Read as a page, the screenshot claims the
        // question was about series. It was about remainders.
        let mut lex = Lexicon::new();
        lex.insert(ConceptId::new("q/series"), "Series");
        lex.insert(ConceptId::new("q/remainders"), "Remainders");

        let mut lines = status();
        lines.extend(prose());
        lines.extend(tabs());
        let scan = Scan::new(lines);

        assert_eq!(
            lex.concepts_in(&scan.text()),
            [ConceptId::new("q/remainders"), ConceptId::new("q/series")]
        );
        assert_eq!(lex.concepts_in(&Shot::read(scan).text()), [ConceptId::new("q/remainders")]);
    }

    #[test]
    fn a_photograph_of_a_page_reads_the_same_whether_or_not_it_is_called_a_shot() {
        // Nothing in a page trips either rule, so the screenshot path is safe
        // to use for every image rather than only the ones a user labels.
        let scan = Scan::new(prose());
        assert_eq!(Shot::read(scan.clone()).text(), scan.text());
        assert!(Shot::read(scan).furniture().is_empty());
    }

    #[test]
    fn reading_the_same_shot_twice_gives_the_same_page() {
        let mut lines = tabs();
        lines.extend(status());
        lines.extend(prose());
        let shot = Shot::read(Scan::new(lines));
        assert_eq!(shot.text(), shot.text());
    }

    #[test]
    fn an_empty_shot_is_empty() {
        assert!(Shot::read(Scan::default()).is_empty());
        assert!(Shot::read(Scan::new(vec![frag("  ", 0.0, 10.0, 0.0)])).is_empty());
        assert!(Shot::read(Scan::default()).furniture().is_empty());
    }

    #[test]
    fn a_screenshot_that_is_nothing_but_furniture_leaves_nothing() {
        // Worth pinning: the rules can remove everything, and a surface has to
        // draw that rather than an empty note.
        let mut lines = status();
        lines.extend(tabs());
        assert!(Shot::read(Scan::new(lines)).is_empty());
    }

    #[test]
    fn reading_the_same_scan_twice_gives_the_same_page() {
        let scan = Scan::new(vec![
            Line::new("left one", 0.0, 0.0, 100.0, 8.0),
            Line::new("right one", 200.0, 0.0, 300.0, 8.0),
            Line::new("left two", 0.0, 10.0, 100.0, 18.0),
        ]);
        assert_eq!(scan.paragraphs(), scan.paragraphs());
    }
}
