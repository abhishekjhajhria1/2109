//! Markdown into a *tree* of blocks.
//!
//! [`crate::blocks`] answers "which block is which after an edit" and has
//! always taken a flat list of paragraphs, because the thing that turns a
//! typed document into blocks did not exist. This is that thing.
//!
//! # What a block is here, and what it is not
//!
//! A block is an **addressable unit** - the granularity at which a highlight
//! anchors, a card cites, and a link targets. That is a product decision, not a
//! parsing one, and it decides the whole shape of this module:
//!
//! - A heading is its own block. Anchoring a card to "the Ratios section" has
//!   to mean something.
//! - A list is *not* a block. Each item is, because people highlight one item.
//! - A fenced code block is one block however many lines it holds, because half
//!   a code sample is not a thing anybody points at.
//! - Inline formatting is **left in the text**. The markdown source is what is
//!   stored (`BlockUpserted.text` is "the markdown source"), so this module
//!   never rewrites a line - it only decides where one ends and how deep it
//!   sits. [`plain`] exists for the places that need the words without the
//!   punctuation, and it is a separate function precisely so nothing confuses
//!   the two.
//!
//! # Nesting
//!
//! Depth is a single number per line and the parent is derived from it: **the
//! nearest earlier block with a strictly smaller depth.** That one rule covers
//! headings owning their sections, sub-headings nesting inside them, and list
//! items nesting inside list items, with no separate cases.
//!
//! ```
//! use brain_core::markdown::{parse, Kind};
//!
//! let doc = parse("# Ratios\n\nA ratio compares two quantities.\n\n- part to part\n  - a:b\n");
//! let kinds: Vec<_> = doc.iter().map(|line| (line.depth, line.kind.clone())).collect();
//!
//! assert_eq!(kinds[0], (0, Kind::Heading(1)));   // the heading owns the section
//! assert_eq!(kinds[1], (1, Kind::Paragraph));    // which everything under it sits in
//! assert_eq!(kinds[2], (1, Kind::Bullet));
//! assert_eq!(kinds[3], (2, Kind::Bullet));       // indented, so nested
//! ```
//!
//! # What this deliberately does not do
//!
//! No tables, no footnotes, no reference links, no HTML. Every one of those is
//! a real markdown feature and none of them is a thing somebody preparing for
//! the GMAT types into a note at eleven at night. When one turns out to matter
//! it can be added; adding it now would be six more states in the parser
//! defended by nothing.

use std::collections::BTreeSet;

/// What kind of block a line is.
///
/// Carried alongside the text rather than baked into it, so a surface can draw
/// a heading as a heading without re-parsing the markdown it was given.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Kind {
    /// `# ` to `###### `. The level, 1 to 6.
    Heading(u8),
    /// Ordinary prose.
    Paragraph,
    /// `- `, `* ` or `+ `.
    Bullet,
    /// `1. `, `2. ` and so on.
    Numbered,
    /// `- [ ] ` or `- [x] `. Whether it is done.
    ///
    /// A separate kind rather than a bullet with a prefix, because a surface
    /// draws a checkbox and the whole point of the kind is to say what to draw.
    Task(bool),
    /// `> `. Consecutive quoted lines are one block.
    Quote,
    /// A fenced block. The info string, empty when there was none.
    Code(String),
    /// `---`, `***` or `___` on their own.
    Divider,
}

impl Kind {
    /// Whether this kind owns the blocks that follow it.
    ///
    /// Only headings do. A paragraph after a bullet is a sibling of the list,
    /// not a child of the last item - which is what people mean when they type
    /// it, whatever the markdown spec says about lazy continuation.
    pub fn is_section(&self) -> bool {
        matches!(self, Kind::Heading(_))
    }
}

/// One block, as the parser sees it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Line {
    /// What it is.
    pub kind: Kind,
    /// The markdown source, with the marker that identified it removed but
    /// every inline mark left alone.
    pub text: String,
    /// The line exactly as it was typed - marker, indent and fences included.
    ///
    /// [`text`](Self::text) is what the words *are*; this is what the reader
    /// wrote. **A block is stored as its source**, so a note that goes through
    /// the log and comes back is the note that was typed. Storing the stripped
    /// text instead loses every `#`, `- ` and `> ` the moment an editor reloads
    /// a note - silently, and with nothing in the core able to notice, because
    /// the kind that identified the marker is not carried by the op.
    pub source: String,
    /// How deep it sits. The parent is the nearest earlier line with a smaller
    /// depth.
    pub depth: u16,
}

/// How many spaces of indent make one level of list nesting.
///
/// Two, and a tab counts as one level whatever its width. Four is the older
/// convention and every editor written this decade uses two; a document typed
/// with four indents one level per four spaces, which is still correct, just
/// shallower than the author drew it.
const INDENT: usize = 2;

/// The deepest nesting a document can express.
///
/// Six heading levels plus a few of list is past any note anybody writes; the
/// cap exists so a pathological file cannot make the tree walk in
/// [`crate::projection::notes`] quadratic.
const MAX_DEPTH: u16 = 24;

/// Splits markdown into blocks with their nesting resolved.
///
/// Blank lines separate paragraphs and are never blocks of their own. A run of
/// ordinary prose lines is one paragraph - a single newline inside a paragraph
/// is a line wrap, which is what every markdown implementation does and what
/// people typing into a soft-wrapped box expect.
pub fn parse(source: &str) -> Vec<Line> {
    let mut out: Vec<Line> = Vec::new();
    let mut section: u16 = 0;

    // What the current paragraph or quote has collected so far, and at what
    // depth it started.
    let mut held: Vec<String> = Vec::new();
    let mut held_source: Vec<String> = Vec::new();
    let mut held_kind = Kind::Paragraph;
    let mut held_depth: u16 = 0;

    // The line that opened the fence rides along: the markers are not in
    // `text`, and only this module knows which one opened the block.
    let mut fence: Option<(String, String, u16, String)> = None;
    let mut fenced: Vec<String> = Vec::new();

    for raw in source.lines() {
        // Inside a fence, nothing is interpreted. That is the point of a fence,
        // and a parser that reads a `#` in a code sample as a heading is the
        // classic way to mangle somebody's notes.
        if let Some((marker, info, depth, open)) = &fence {
            if raw.trim_start().starts_with(marker.as_str()) {
                out.push(Line {
                    kind: Kind::Code(info.clone()),
                    text: fenced.join("\n"),
                    source: fenced_source(open, &fenced, Some(raw)),
                    depth: *depth,
                });
                fenced.clear();
                fence = None;
            } else {
                fenced.push(raw.to_owned());
            }
            continue;
        }

        let indent = leading(raw);
        let line = raw.trim();

        if line.is_empty() {
            flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);
            continue;
        }

        if let Some(marker) = opens_fence(line) {
            flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);
            let info = line[marker.len()..].trim().to_owned();
            fence = Some((marker, info, depth(section, indent), raw.trim_end().to_owned()));
            continue;
        }

        if let Some(level) = heading_level(line) {
            flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);
            // A heading sits one level shallower than its own contents, so
            // `# A` at depth 0 owns everything at depth 1 until the next `# `.
            let at = u16::from(level) - 1;
            section = u16::from(level);
            out.push(Line {
                kind: Kind::Heading(level),
                text: line[usize::from(level) + 1..].trim().to_owned(),
                source: raw.trim_end().to_owned(),
                depth: at.min(MAX_DEPTH),
            });
            continue;
        }

        if is_divider(line) {
            flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);
            out.push(Line {
                kind: Kind::Divider,
                text: String::new(),
                source: raw.trim_end().to_owned(),
                depth: depth(section, indent),
            });
            continue;
        }

        if let Some((kind, rest)) = list_item(line) {
            flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);
            out.push(Line {
                kind,
                text: rest.to_owned(),
                source: raw.trim_end().to_owned(),
                depth: depth(section, indent),
            });
            continue;
        }

        if let Some(rest) = line.strip_prefix('>') {
            let at = depth(section, indent);
            if held_kind != Kind::Quote || held_depth != at {
                flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);
                held_kind = Kind::Quote;
                held_depth = at;
            }
            held.push(rest.trim().to_owned());
            held_source.push(raw.trim_end().to_owned());
            continue;
        }

        let at = depth(section, indent);
        if held_kind != Kind::Paragraph || held_depth != at {
            flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);
            held_kind = Kind::Paragraph;
            held_depth = at;
        }
        held.push(line.to_owned());
        held_source.push(raw.trim_end().to_owned());
    }

    // An unterminated fence is a document somebody is still typing, not an
    // error. Keep what is in it rather than dropping the tail of their note.
    if let Some((_, info, depth, open)) = fence {
        out.push(Line {
            kind: Kind::Code(info),
            text: fenced.join("\n"),
            source: fenced_source(&open, &fenced, None),
            depth,
        });
    }
    flush(&mut out, &mut held, &mut held_source, &mut held_kind, held_depth);

    out
}

/// Emits whatever the paragraph or quote buffer holds, and empties it.
fn flush(
    out: &mut Vec<Line>,
    held: &mut Vec<String>,
    held_source: &mut Vec<String>,
    kind: &mut Kind,
    depth: u16,
) {
    if held.is_empty() {
        held_source.clear();
        *kind = Kind::Paragraph;
        return;
    }
    out.push(Line {
        kind: kind.clone(),
        text: held.join("\n"),
        source: held_source.join("\n"),
        depth,
    });
    held.clear();
    held_source.clear();
    *kind = Kind::Paragraph;
}

/// A fenced block put back together: the line that opened it, the body, and the
/// line that closed it.
///
/// [`Kind::Code`] carries the code alone, which is what anybody counting or
/// drawing it wants and is not what an editor needs back. `close` is `None` for
/// a fence somebody is still typing.
fn fenced_source(open: &str, body: &[String], close: Option<&str>) -> String {
    let mut out = String::from(open);
    for line in body {
        out.push('\n');
        out.push_str(line.trim_end());
    }
    if let Some(close) = close {
        out.push('\n');
        out.push_str(close.trim_end());
    }
    out
}

/// Depth of a non-heading line: inside its section, plus its own indent.
fn depth(section: u16, indent: usize) -> u16 {
    let nested = u16::try_from(indent / INDENT).unwrap_or(MAX_DEPTH);
    section.saturating_add(nested).min(MAX_DEPTH)
}

/// Spaces of indent, counting a tab as one whole level.
fn leading(raw: &str) -> usize {
    let mut spaces = 0usize;
    for character in raw.chars() {
        match character {
            ' ' => spaces += 1,
            '\t' => spaces += INDENT,
            _ => break,
        }
    }
    spaces
}

/// `1` to `6` for a heading, `None` otherwise.
fn heading_level(line: &str) -> Option<u8> {
    let hashes = line.chars().take_while(|character| *character == '#').count();
    // A space is required: `#tag` at the start of a line is a tag, not a
    // heading, and people write tags at the start of lines constantly.
    (1..=6).contains(&hashes).then_some(())?;
    line[hashes..].starts_with(' ').then_some(hashes as u8)
}

/// The fence marker this line opens with, if it opens one.
fn opens_fence(line: &str) -> Option<String> {
    for marker in ["```", "~~~"] {
        if line.starts_with(marker) {
            return Some(marker.to_owned());
        }
    }
    None
}

/// `---`, `***` or `___`, three or more, nothing else on the line.
fn is_divider(line: &str) -> bool {
    for character in ['-', '*', '_'] {
        if line.len() >= 3 && line.chars().all(|found| found == character) {
            return true;
        }
    }
    false
}

/// The list marker this line carries, and what is left after it.
fn list_item(line: &str) -> Option<(Kind, &str)> {
    for marker in ["- ", "* ", "+ "] {
        if let Some(rest) = line.strip_prefix(marker) {
            // A task is a bullet whose first token is a box. Checked before
            // the bullet is returned, so `- [ ] thing` never reaches a surface
            // as a bullet whose text starts with a bracket.
            for (box_marker, done) in [("[ ] ", false), ("[x] ", true), ("[X] ", true)] {
                if let Some(task) = rest.strip_prefix(box_marker) {
                    return Some((Kind::Task(done), task));
                }
            }
            return Some((Kind::Bullet, rest));
        }
    }

    let digits = line.chars().take_while(char::is_ascii_digit).count();
    if digits > 0 {
        for marker in [". ", ") "] {
            if let Some(rest) = line[digits..].strip_prefix(marker) {
                return Some((Kind::Numbered, rest));
            }
        }
    }

    None
}

/// The `[[wikilinks]]` in a stretch of markdown, in the order they appear.
///
/// The user-authored half of the graph. A curated edge arrives with the
/// syllabus; this is how somebody says *these two things of mine are related*
/// without leaving the sentence they are writing.
///
/// Duplicates within one block are collapsed - a note that mentions a thing
/// four times links to it once, because a link is a claim about relatedness and
/// making it four times does not make it truer.
pub fn links(text: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    let mut seen: BTreeSet<String> = BTreeSet::new();
    let mut rest = text;

    while let Some(open) = rest.find("[[") {
        let after = &rest[open + 2..];
        let Some(close) = after.find("]]") else { break };
        let target = after[..close].trim();

        // A pipe means "show this, link to that", the convention every
        // wiki-linking editor uses. The target is the part before it.
        let target = target.split('|').next().unwrap_or(target).trim();
        if !target.is_empty() && seen.insert(target.to_owned()) {
            out.push(target.to_owned());
        }

        rest = &after[close + 2..];
    }

    out
}

/// The `#tags` in a stretch of markdown.
///
/// A tag is `#` followed by a letter, so `#3` is not one and neither is the `#`
/// in a URL fragment. Case is kept as typed; matching is somebody else's job.
pub fn tags(text: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    let mut seen: BTreeSet<String> = BTreeSet::new();

    for (at, _) in text.match_indices('#') {
        // Must start a word: `C#` is a language, not a tag.
        if at > 0 {
            let before = text[..at].chars().next_back();
            if before.is_some_and(|character| character.is_alphanumeric()) {
                continue;
            }
        }

        let rest = &text[at + 1..];
        if !rest.chars().next().is_some_and(char::is_alphabetic) {
            continue;
        }

        let end = rest
            .find(|character: char| {
                !character.is_alphanumeric() && character != '-' && character != '_'
            })
            .unwrap_or(rest.len());

        let tag = &rest[..end];
        if seen.insert(tag.to_owned()) {
            out.push(tag.to_owned());
        }
    }

    out
}

/// Markdown with its punctuation taken off, for the places that want the words.
///
/// Search indexes this, not the source, so that `**ratio**` and `ratio` are the
/// same word and a document full of emphasis is not a document full of terms
/// nobody will ever type.
///
/// Leading and trailing space goes with the punctuation that caused it, so
/// `# Ratios` plains to `Ratios` rather than to a space and a word.
///
/// Deliberately lossy and deliberately not a renderer: it produces text to
/// count, never text to show. Nothing draws this.
pub fn plain(text: &str) -> String {
    strip(text, false)
}

/// Markdown with its punctuation taken off, **for a card to show** (ADR-0110).
///
/// [`plain`], except that a `#tag` keeps its hash: a card is read, not
/// counted, and `adapter #trip` with the hash gone reads as "adapter trip" -
/// a different sentence. The hash is kept only where [`tags`] would find a
/// tag, so `C#` and a heading's marker still go.
pub fn shown(text: &str) -> String {
    strip(text, true)
}

/// The one implementation behind [`plain`] and [`shown`], so the two can never
/// disagree about anything but the hash.
fn strip(text: &str, keep_tags: bool) -> String {
    let mut out = String::with_capacity(text.len());
    let mut chars = text.chars().peekable();
    // Set the moment a `]` is dropped, so a `(` immediately after it is
    // recognised as a link target rather than as a bracket somebody typed.
    let mut just_closed = false;

    while let Some(character) = chars.next() {
        let closed = just_closed;
        just_closed = false;

        match character {
            // `[text](url)` keeps the text and drops the url: a url is a bag of
            // characters nobody searches for, and it would otherwise dominate
            // the term counts of any link-heavy note.
            '(' if closed => {
                for skipped in chars.by_ref() {
                    if skipped == ')' {
                        break;
                    }
                }
            }
            ']' => {
                // `]]` closes a wikilink and `]` closes a label; either way the
                // bracket goes and the next `(` is a target.
                if chars.peek() == Some(&']') {
                    chars.next();
                }
                just_closed = true;
            }
            '[' => {
                if chars.peek() == Some(&'[') {
                    chars.next();
                }
            }
            // `[[target|shown]]` keeps both halves as words: somebody
            // searching for either should find the note.
            '|' => out.push(' '),
            // A tag's hash, kept for a card: at the start of a word, before a
            // letter - exactly where [`tags`] would find one.
            '#' if keep_tags
                && chars.peek().is_some_and(|next| next.is_alphabetic())
                && !out.chars().next_back().is_some_and(char::is_alphanumeric) =>
            {
                out.push('#');
            }
            '*' | '_' | '`' | '~' | '>' | '#' => {}
            '\\' => {
                // An escape keeps whatever it was protecting.
                if let Some(escaped) = chars.next() {
                    out.push(escaped);
                }
            }
            _ => out.push(character),
        }
    }

    out.trim().to_owned()
}

/// A box's source, ticked or unticked (ADR-0110).
///
/// **The only edit a tick makes is the one character inside the box**: the
/// indent, the marker the reader chose (`-`, `*` or `+`), the words and any
/// line after the first are returned exactly as they were, so the block keeps
/// its id and everything anchored to it (I-7). `None` when the source is not a
/// box, because ticking a paragraph is not a thing to do quietly.
///
/// ```
/// use brain_core::markdown::check;
///
/// assert_eq!(check("  * [ ] buy milk", true).as_deref(), Some("  * [x] buy milk"));
/// assert_eq!(check("- [X] done", false).as_deref(), Some("- [ ] done"));
/// assert_eq!(check("just words", true), None);
/// ```
pub fn check(source: &str, done: bool) -> Option<String> {
    let rest = source.trim_start_matches([' ', '\t']);
    let indent = &source[..source.len() - rest.len()];
    for marker in ["- ", "* ", "+ "] {
        let Some(after) = rest.strip_prefix(marker) else { continue };
        for open in ["[ ] ", "[x] ", "[X] "] {
            if let Some(words) = after.strip_prefix(open) {
                let mark = if done { "[x] " } else { "[ ] " };
                return Some(format!("{indent}{marker}{mark}{words}"));
            }
        }
        return None;
    }
    None
}

/// Puts stored blocks back together into the document they came from.
///
/// A block holds its own [`Line::source`], so the only question left here is
/// what goes *between* two of them: a blank line separates paragraphs, headings
/// and fenced code, and consecutive list items stay adjacent - a blank line
/// between two bullets is a different list.
///
/// **The result is a fixpoint.** Parsing it and rendering again gives the same
/// string, which is what lets an editor load a note, save it untouched, and
/// write no ops at all. A renderer that drifted by so much as a newline would
/// make every reload of every note produce a spurious edit, and the edit would
/// look exactly like one the reader made.
pub fn document(blocks: &[String]) -> String {
    let mut out = String::new();
    let mut previous: Option<Kind> = None;
    for block in blocks {
        let kind = parse(block).into_iter().next().map_or(Kind::Paragraph, |line| line.kind);
        if previous.as_ref().is_some_and(|before| adjacent(before, &kind)) {
            out.push('\n');
        } else if previous.is_some() {
            out.push_str("\n\n");
        }
        out.push_str(block);
        previous = Some(kind);
    }
    out
}

/// Whether two blocks sit on consecutive lines rather than with a blank line
/// between them. Only list items do.
fn adjacent(before: &Kind, after: &Kind) -> bool {
    fn listish(kind: &Kind) -> bool {
        matches!(kind, Kind::Bullet | Kind::Numbered | Kind::Task(_))
    }
    listish(before) && listish(after)
}

#[cfg(test)]
mod tests {
    #[test]
    fn a_card_keeps_a_tags_hash_and_nothing_else_changes() {
        assert_eq!(shown("adapter #trip"), "adapter #trip");
        assert_eq!(shown("**revise** #ratios today"), "revise #ratios today");
        // Not a tag, so not kept: a hash inside a word, or before a digit.
        assert_eq!(shown("C# and #1"), "C and 1");
        // Everything that is not a tag's hash is exactly what `plain` says.
        for text in ["# Heading", "[[Bayes|the rule]]", "`code` ~struck~", "> quoted"] {
            assert_eq!(shown(text), plain(text), "{text}");
        }
        assert_eq!(plain("adapter #trip"), "adapter trip", "counting is unchanged");
    }

    // ---- ADR-0110: a box ticks in its own line ----

    #[test]
    fn a_box_ticks_in_its_own_line_and_nothing_else_moves() {
        // The indent, the marker the reader chose, the words and any line
        // after the first are byte-for-byte what they were.
        assert_eq!(check("- [ ] revise ratios", true).as_deref(), Some("- [x] revise ratios"));
        assert_eq!(
            check("    + [x] nested **one**", false).as_deref(),
            Some("    + [ ] nested **one**")
        );
        assert_eq!(check("\t* [X] tabbed", false).as_deref(), Some("\t* [ ] tabbed"));
        assert_eq!(check("- [ ] two\nlines", true).as_deref(), Some("- [x] two\nlines"));
        // Ticking a ticked box is the same box.
        assert_eq!(check("- [x] done", true).as_deref(), Some("- [x] done"));
    }

    #[test]
    fn what_is_not_a_box_is_never_ticked() {
        for source in [
            "revise ratios",
            "- revise ratios",
            "1. [ ] numbered",
            "[ ] no marker",
            "- [] squashed",
            "# [ ] heading",
        ] {
            assert_eq!(check(source, true), None, "{source}");
        }
    }

    #[test]
    fn a_ticked_line_still_parses_as_the_same_box() {
        // What `check` writes, `parse` reads back as a box in the new state:
        // the editor and the card cannot disagree about it.
        let Some(ticked) = check("  - [ ] charger", true) else { panic!("not a box") };
        let line = parse(&ticked).into_iter().next();
        assert_eq!(
            line.map(|line| (line.kind, line.text)),
            Some((Kind::Task(true), "charger".to_owned()))
        );
    }

    use super::*;

    #[test]
    fn a_heading_owns_what_follows_it_and_a_deeper_heading_nests() {
        let doc = parse("# One\n\ntop\n\n## Two\n\nunder\n\n# Three\n\nback out\n");
        let depths: Vec<u16> = doc.iter().map(|line| line.depth).collect();

        assert_eq!(depths, vec![0, 1, 1, 2, 0, 1]);
        assert_eq!(doc[2].kind, Kind::Heading(2));
        assert_eq!(doc[2].depth, 1, "a level-two heading sits inside a level-one section");
    }

    #[test]
    fn a_run_of_prose_lines_is_one_paragraph_and_a_blank_line_ends_it() {
        // A single newline is a wrap, not a break. Anything else surprises
        // everyone who has ever typed into a soft-wrapped box.
        let doc = parse("first line\nsecond line\n\nnew paragraph\n");
        assert_eq!(doc.len(), 2);
        assert_eq!(doc[0].text, "first line\nsecond line");
        assert_eq!(doc[1].text, "new paragraph");
    }

    #[test]
    fn each_list_item_is_its_own_block_because_people_highlight_one() {
        let doc = parse("- part to part\n- part to whole\n  - a subcase\n");
        assert_eq!(doc.len(), 3);
        assert!(doc.iter().all(|line| line.kind == Kind::Bullet));
        assert_eq!(doc.iter().map(|line| line.depth).collect::<Vec<_>>(), vec![0, 0, 1]);
        assert_eq!(doc[0].text, "part to part");
    }

    #[test]
    fn a_task_is_not_a_bullet_whose_text_starts_with_a_bracket() {
        let doc = parse("- [ ] revise ratios\n- [x] done that\n- ordinary\n");
        assert_eq!(doc[0].kind, Kind::Task(false));
        assert_eq!(doc[0].text, "revise ratios");
        assert_eq!(doc[1].kind, Kind::Task(true));
        assert_eq!(doc[2].kind, Kind::Bullet);
    }

    #[test]
    fn nothing_inside_a_fence_is_interpreted() {
        // The classic way to mangle a note: reading the `#` in a code sample as
        // a heading.
        let doc = parse("```python\n# not a heading\n- not a bullet\n```\n\nafter\n");
        assert_eq!(doc.len(), 2);
        assert_eq!(doc[0].kind, Kind::Code("python".into()));
        assert_eq!(doc[0].text, "# not a heading\n- not a bullet");
        assert_eq!(doc[1].kind, Kind::Paragraph);
    }

    #[test]
    fn an_unfinished_fence_keeps_what_is_in_it() {
        // Somebody is still typing. Dropping the tail of their note is not an
        // acceptable way to report a syntax error.
        let doc = parse("```\nhalf a sample\n");
        assert_eq!(doc.len(), 1);
        assert_eq!(doc[0].text, "half a sample");
    }

    #[test]
    fn a_hash_without_a_space_is_a_tag_and_not_a_heading() {
        let doc = parse("#gmat this is prose\n");
        assert_eq!(doc[0].kind, Kind::Paragraph);
        assert_eq!(tags("#gmat this is prose"), vec!["gmat"]);
    }

    #[test]
    fn a_tag_has_to_start_a_word() {
        assert_eq!(tags("C# and F# are languages"), Vec::<String>::new());
        assert_eq!(tags("see #ratios and #ratios again"), vec!["ratios"]);
        assert_eq!(tags("issue #42"), Vec::<String>::new());
    }

    #[test]
    fn a_wikilink_takes_the_target_and_not_the_label() {
        assert_eq!(
            links("see [[Ratios]] and [[quant/algebra|algebra]] and [[Ratios]]"),
            vec!["Ratios", "quant/algebra"]
        );
    }

    #[test]
    fn an_unclosed_wikilink_ends_the_scan_rather_than_running_away() {
        assert_eq!(links("[[fine]] then [[unfinished"), vec!["fine"]);
    }

    #[test]
    fn plain_text_keeps_the_words_and_drops_the_punctuation() {
        assert_eq!(plain("**ratio** and _proportion_"), "ratio and proportion");
        assert_eq!(plain("[the docs](https://example.test/a/b)"), "the docs");
        assert_eq!(plain("[[quant/algebra|algebra]]"), "quant/algebra algebra");
        assert_eq!(plain("a \\*literal\\* star"), "a *literal* star");
    }

    #[test]
    fn a_divider_is_a_block_and_a_dash_list_is_not_a_divider() {
        let doc = parse("above\n\n---\n\n- an item\n");
        assert_eq!(doc[1].kind, Kind::Divider);
        assert_eq!(doc[2].kind, Kind::Bullet);
    }

    #[test]
    fn consecutive_quoted_lines_are_one_block() {
        let doc = parse("> first\n> second\n\nafter\n");
        assert_eq!(doc.len(), 2);
        assert_eq!(doc[0].kind, Kind::Quote);
        assert_eq!(doc[0].text, "first\nsecond");
    }

    #[test]
    fn parsing_the_same_source_twice_gives_the_same_tree() {
        // Not paranoia: this feeds block identity, and a parser that answered
        // differently on a second run would remint every id in the note.
        let source = "# A\n\ntext\n\n- one\n  - two\n\n> quote\n\n```\ncode\n```\n";
        assert_eq!(parse(source), parse(source));
    }

    #[test]
    fn nesting_cannot_run_away() {
        let deep = " ".repeat(400) + "text";
        let doc = parse(&deep);
        assert!(doc[0].depth <= MAX_DEPTH);
    }
}
