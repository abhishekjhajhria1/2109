//! Edit Today (ADR-0195): which setup is in force, what each section is
//! called, and the lines each section draws.
//!
//! The reader's choice is folded by [`crate::projection::Shape::today`]; this
//! module answers what it means. Every function here is pure: the session
//! gathers what a wanted section needs - and only for the sections wanted -
//! and hands it in, so a section the reader switched off costs nothing.
//!
//! # The core decides whether a section shows
//!
//! A section with nothing to say is left out here, never on a surface, so the
//! phone and the browser cannot disagree about it (I-9). Five sections the
//! reader sets up themselves - Timetable, Goals, Money, Food and water and
//! Practice - say how to start instead, until there is anything at all: a
//! switch turned on that draws nothing reads as broken.
//!
//! # Rows or a tile
//!
//! Every section can draw as rows or as one tile (ADR-0195 §6): a tile is
//! the home-screen widget's shape on Today - the section's name, one figure,
//! a line and at most one button. Which look a section takes is the reader's
//! (Edit Today), starting from [`crate::projection::tile_by_default`]; every
//! word on a tile is written here, so a tile on Today and a widget can never
//! disagree.

use crate::design::paper::Fill;
use crate::ids::{ConceptId, NoteId, SkillId, TaskId};
use crate::op::{Band, Days, Setup};
use crate::projection::{default_tiles, preset, Composed, Page};

/// How many lines a section draws at most. Today is the day; a section is a
/// glance at one part of it, and its sheet holds the rest.
pub const LINES: usize = 3;

/// One section of Today, in the reader's order.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Section {
    /// Which section.
    pub band: Band,
    /// Its name, drawn as the label above it, or at the top of its tile.
    pub name: &'static str,
    /// How Today draws it: rows, or one tile.
    pub look: Look,
    /// What it draws as rows. **Empty for Get back to and Due soon**, which
    /// keep their own rows on the plan (ADR-0193, ADR-0194): their section
    /// says only where they go.
    pub lines: Vec<Line>,
    /// What it draws as a tile. Built for every section, whatever its look,
    /// because it costs nothing beside the rows and keeps one builder per
    /// section.
    pub tile: Tile,
}

impl Section {
    /// Whether this section has anything to draw in the look it is in
    /// (ADR-0196). **A tile always has**: its figure, and often a button - Money's plus
    /// on a day with nothing spent is the moment the reader wants it. Rows
    /// need a line, except Get back to and Due soon, whose rows are the
    /// plan's own and whose builders leave them out when there are none.
    pub fn draws(&self) -> bool {
        self.look == Look::Tile
            || !self.lines.is_empty()
            || matches!(self.band, Band::GetBackTo | Band::DueSoon)
    }
}

/// How a section draws on Today (ADR-0195 §6).
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Look {
    /// Its name above its lines, as rows.
    Rows,
    /// One tile, two to a row beside another tile.
    Tile,
}

impl Look {
    /// The word the wire uses.
    pub fn word(self) -> &'static str {
        match self {
            Look::Rows => "rows",
            Look::Tile => "tile",
        }
    }
}

/// A section as one tile: its name at the top, then [`Tile::figure`], the
/// line under it, and at most one button.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Tile {
    /// The figure: *"12 cards"*, *"₹240"*, *"4 of 8"*, *"86%"* - or a name
    /// when the section is about one thing: *"Aman"*, *"Percentages"*.
    pub figure: String,
    /// Whether the figure is words, drawn smaller and allowed a second line,
    /// rather than a number.
    pub words: bool,
    /// The line under the figure.
    pub line: Option<String>,
    /// What a tap on the tile opens.
    pub open: Open,
    /// Its one button, when it has one.
    pub button: Option<Button>,
    /// How far along, in percent, drawn as a bar: attendance, a goal's
    /// week, the glasses meant for today.
    pub progress: Option<u8>,
    /// The last seven days, oldest first, each with practice in it or not.
    /// Empty for every tile but Practice.
    pub days: Vec<bool>,
    /// Its colour under Pastel rows, by the kind of thing it is.
    pub fill: Fill,
}

/// A tile's one button.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Button {
    /// The word on it - or, for a plus, what a screen reader says.
    pub said: &'static str,
    /// Drawn as a plus rather than its word.
    pub plus: bool,
    /// What it does.
    pub does: Does,
}

/// What a tile's button does.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Does {
    /// Opens what the tile opens.
    Open,
    /// Records a glass of water at once (ADR-0171), the one button that
    /// writes rather than opens: it is the tap the Food and water sheet's
    /// own *+ A glass* is.
    Glass,
}

impl Does {
    /// The word the wire uses.
    pub fn word(self) -> &'static str {
        match self {
            Does::Open => "open",
            Does::Glass => "glass",
        }
    }
}

const START: Button = Button { said: "Start", plus: false, does: Does::Open };

/// One line of a section.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Line {
    /// What it is: *"DBMS"*, *"₹240 spent today"*.
    pub title: String,
    /// The line under it, when there is one.
    pub sub: Option<String>,
    /// What a tap opens.
    pub open: Open,
    /// A button's word on the line, when it has one: *"Start"*.
    pub action: Option<&'static str>,
}

/// What a tap on a line opens: always a sheet that already exists.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Open {
    /// The review.
    Review,
    /// Classes, attendance and marks.
    Timetable,
    /// The week's goals.
    Goals,
    /// Setting a first goal.
    AddGoal,
    /// The week's spending.
    Money,
    /// Today's food and water.
    FoodWater,
    /// One skill.
    Skill(SkillId),
    /// Adding a skill.
    Practice,
    /// The thing come back to, as [`crate::session::Session::resurface`]
    /// found it.
    ComeBack,
    /// One note.
    Note(NoteId),
    /// One concept.
    Concept(ConceptId),
    /// One person to get back to: their task.
    GetBackTo(TaskId),
    /// One deadline: its task, or `None` for the exam.
    DueSoon(Option<TaskId>),
}

impl Open {
    /// The word the wire uses.
    pub fn word(&self) -> &'static str {
        match self {
            Open::Review => "review",
            Open::Timetable => "timetable",
            Open::Goals => "goals",
            Open::AddGoal => "add_goal",
            Open::Money => "money",
            Open::FoodWater => "food_water",
            Open::Skill(_) => "skill",
            Open::Practice => "practice",
            Open::ComeBack => "come_back",
            Open::Note(_) => "note",
            Open::Concept(_) => "concept",
            Open::GetBackTo(_) => "get_back_to",
            Open::DueSoon(_) => "due_soon",
        }
    }

    /// The id the tap carries, for the kinds that carry one.
    pub fn id(&self) -> Option<&str> {
        match self {
            Open::Skill(id) => Some(id.as_str()),
            Open::Note(id) => Some(id.as_str()),
            Open::Concept(id) => Some(id.as_str()),
            Open::GetBackTo(id) | Open::DueSoon(Some(id)) => Some(id.as_str()),
            _ => None,
        }
    }
}

/// The setup for a reader who has not chosen one, from what they said fills
/// their days (ADR-0185): studying, or studying beside work, is Student;
/// work is Work; anything else, or no answer, is Just the day - the Today of
/// 7 Dec 2026.
pub fn setup_for(days: Option<Days>) -> Setup {
    match days {
        Some(Days::Studying | Days::Both) => Setup::Student,
        Some(Days::Working) => Setup::Work,
        Some(Days::Other) | None => Setup::JustTheDay,
    }
}

/// What Edit Today stands on: the setup, the sections in order and which are
/// tiles, whether the reader ever chose, and whether the list differs from
/// the setup's.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct InForce {
    /// The setup.
    pub setup: Setup,
    /// The sections, in order.
    pub bands: Vec<Band>,
    /// The sections drawn as tiles, in the list's order.
    pub tiles: Vec<Band>,
    /// Whether the reader ever chose. False follows what fills their days.
    pub chosen: bool,
    /// Whether the list, or a section's look, is not the setup's own.
    pub changed: bool,
}

impl InForce {
    /// How Today draws `band`.
    pub fn look(&self, band: Band) -> Look {
        if self.tiles.contains(&band) {
            Look::Tile
        } else {
            Look::Rows
        }
    }
}

/// What is in force, from the reader's choice (if any) and what fills their
/// days.
pub fn in_force(chosen: Option<&Composed>, days: Option<Days>) -> InForce {
    match chosen {
        Some(c) => {
            let own = preset(c.setup);
            InForce {
                setup: c.setup,
                bands: c.bands.clone(),
                tiles: c.tiles.clone(),
                chosen: true,
                changed: c.bands != own || c.tiles != default_tiles(own),
            }
        }
        None => {
            let setup = setup_for(days);
            let bands = preset(setup).to_vec();
            InForce {
                setup,
                tiles: default_tiles(&bands),
                bands,
                chosen: false,
                changed: false,
            }
        }
    }
}

/// The line under a setup on day one's last page (ADR-0209): its first three
/// sections, by name, as Today draws them first - *"Due soon, Timetable, Get
/// back to"*.
pub fn setup_said(setup: Setup) -> String {
    crate::projection::preset(setup)
        .iter()
        .filter_map(|band| named(*band).map(|(name, _)| name))
        .take(3)
        .collect::<Vec<_>>()
        .join(", ")
}

/// A setup's name.
pub fn setup_name(setup: Setup) -> &'static str {
    match setup {
        Setup::Student => "Student",
        Setup::Work => "Work",
        Setup::Learner => "Learner",
        Setup::JustTheDay => "Just the day",
    }
}

/// The word the wire uses for a setup.
pub fn setup_word(setup: Setup) -> &'static str {
    match setup {
        Setup::Student => "student",
        Setup::Work => "work",
        Setup::Learner => "learner",
        Setup::JustTheDay => "just_the_day",
    }
}

/// What Edit Today says it stands on: *"Student"*, or *"Student, changed"*.
pub fn in_force_said(in_force: &InForce) -> String {
    let name = setup_name(in_force.setup);
    if in_force.changed {
        format!("{name}, changed")
    } else {
        name.to_owned()
    }
}

/// A section's name, and the line under it in Edit Today. `None` for the old
/// Today's bands, which are never offered.
pub fn named(band: Band) -> Option<(&'static str, &'static str)> {
    Some(match band {
        Band::GetBackTo => ("Get back to", "People you said you'd reply to"),
        Band::DueSoon => ("Due soon", "Deadlines this week, and your exam"),
        Band::Timetable => ("Timetable", "Attendance, marks, a crowded week"),
        Band::Review => ("Review", "Cards due, and how long they take"),
        Band::Goals => ("Goals", "How this week's goals stand"),
        Band::Money => ("Money", "What you spent today"),
        Band::FoodWater => ("Food and water", "Water and meals today"),
        Band::Practice => ("Practice", "Hours on the skills you practise"),
        Band::ComeBack => ("Come back to", "Your own notes and saves, when they matter"),
        Band::Notes => ("Notes", "Your pinned notes, then the newest"),
        Band::Next => ("Next", "What to learn next on your path"),
        Band::Noticed
        | Band::Missing
        | Band::Fading
        | Band::Day
        | Band::Asked
        | Band::Waiting
        | Band::Curiosity => return None,
    })
}

/// A section from its lines and its tile, or `None` when there are no lines.
/// It draws as rows until the session gives it the reader's look.
/// A section with its lines and its tile. Kept even with no lines: whether
/// it is drawn depends on its look ([`Section::draws`]), which the session
/// sets after.
fn section(band: Band, lines: Vec<Line>, tile: Tile) -> Option<Section> {
    let (name, _) = named(band)?;
    Some(Section { band, name, look: Look::Rows, lines, tile })
}

fn line(title: impl Into<String>, sub: Option<String>, open: Open) -> Line {
    Line { title: title.into(), sub, open, action: None }
}

/// A tile with a number for its figure and nothing else yet.
fn tile(figure: impl Into<String>, line: Option<String>, open: Open, fill: Fill) -> Tile {
    Tile {
        figure: figure.into(),
        words: false,
        line,
        open,
        button: None,
        progress: None,
        days: Vec::new(),
        fill,
    }
}

/// A tile whose figure is a name or a title.
fn named_tile(figure: impl Into<String>, line: Option<String>, open: Open, fill: Fill) -> Tile {
    Tile { words: true, ..tile(figure, line, open, fill) }
}

/// `part` of `whole` in percent, for a bar; `None` when there is no whole.
fn percent(part: u64, whole: u64) -> Option<u8> {
    (whole > 0).then(|| u8::try_from((part.min(whole) * 100) / whole).unwrap_or(100))
}

/// *"and 2 more"* after the first of `count`, or nothing for one.
fn more(count: usize) -> Option<String> {
    (count > 1).then(|| format!("and {} more", count - 1))
}

/// Get back to: its rows are the plan's own. As a tile, the first person
/// and how many more.
pub fn get_back(rows: &[crate::get_back::Row]) -> Option<Section> {
    let (name, _) = named(Band::GetBackTo)?;
    let first = rows.first()?;
    let line = more(rows.len()).or_else(|| Some(first.said.clone()));
    Some(Section {
        band: Band::GetBackTo,
        name,
        look: Look::Rows,
        lines: Vec::new(),
        tile: named_tile(
            first.person.clone(),
            line,
            Open::GetBackTo(first.task.clone()),
            Fill::Personal,
        ),
    })
}

/// Due soon: its rows are the plan's own. As a tile, the nearest deadline,
/// when it is due, and how many more.
pub fn due_soon(rows: &[crate::life::DueSoon]) -> Option<Section> {
    let (name, _) = named(Band::DueSoon)?;
    let first = rows.first()?;
    let line = match more(rows.len()) {
        Some(more) => format!("{}, {more}", first.long),
        None => first.long.clone(),
    };
    Some(Section {
        band: Band::DueSoon,
        name,
        look: Look::Rows,
        lines: Vec::new(),
        tile: named_tile(
            first.title.clone(),
            Some(line),
            Open::DueSoon(first.task.clone()),
            Fill::Deadline,
        ),
    })
}

/// Timetable: a crowded week coming, then the classes nearest the
/// attendance line. How to start when there are no classes yet. As a tile,
/// the crowded week, or the class nearest the line with its attendance.
pub fn timetable(life: &crate::life::Today) -> Option<Section> {
    let mut lines = Vec::new();
    if let Some(crunch) = life.crunch.first() {
        lines.push(line("A crowded week ahead", Some(crunch.said.clone()), Open::Timetable));
    }
    let mut classes: Vec<&crate::life::Standing> =
        life.courses.iter().filter(|c| c.kind.is_class()).collect();
    // Under the line first, then the fewest misses left, then the classes
    // with nothing marked; by name within each.
    classes.sort_by_key(|c| {
        let rank = match (c.to_recover, c.safe_misses) {
            (Some(_), _) => (0, 0),
            (None, Some(misses)) => (1, misses),
            (None, None) => (2, 0),
        };
        (rank, c.name.clone())
    });
    let tile = match (life.crunch.first(), classes.first()) {
        (Some(crunch), _) => named_tile(
            "A crowded week",
            Some(crunch.said.clone()),
            Open::Timetable,
            Fill::Class,
        ),
        (None, Some(class)) => match class.percent {
            Some(at) => Tile {
                progress: Some(u8::try_from(at.min(100)).unwrap_or(100)),
                ..tile(
                    format!("{at}%"),
                    Some(format!("{}: {}", class.name, class.attendance_said)),
                    Open::Timetable,
                    Fill::Class,
                )
            },
            None => named_tile(
                class.name.clone(),
                Some(class.attendance_said.clone()),
                Open::Timetable,
                Fill::Class,
            ),
        },
        (None, None) => named_tile(
            "Add your timetable",
            Some("Attendance and marks show here.".to_owned()),
            Open::Timetable,
            Fill::Class,
        ),
    };
    for course in classes {
        if lines.len() == LINES {
            break;
        }
        lines.push(line(
            course.name.clone(),
            Some(course.attendance_said.clone()),
            Open::Timetable,
        ));
    }
    // No crowded week and no class - none set up, or only the gym and
    // other kinds: the line to start, never an empty switch.
    if lines.is_empty() {
        lines.push(line(
            "Add your timetable",
            Some("Attendance and marks show here once your classes are in.".to_owned()),
            Open::Timetable,
        ));
    }
    section(Band::Timetable, lines, tile)
}

/// Goals: each goal and how this week stands. How to start when there are
/// none. As a tile, how many goals have this week's size already, with the
/// first one's sentence under it.
pub fn goals(standings: &[crate::goals::Standing]) -> Option<Section> {
    let (lines, tile) = if standings.is_empty() {
        (
            vec![line(
                "Set a goal for this week",
                Some("Saekhi counts it from what you do.".to_owned()),
                Open::AddGoal,
            )],
            named_tile(
                "Set a goal",
                Some("Saekhi counts it from what you do.".to_owned()),
                Open::AddGoal,
                Fill::Personal,
            ),
        )
    } else {
        let met = standings.iter().filter(|g| g.per_week > 0 && g.done >= g.per_week).count();
        let total = standings.len();
        let first = &standings[0];
        // One goal says its own week; several say how many are met.
        let tile = if total == 1 {
            Tile {
                progress: percent(u64::from(first.done), u64::from(first.per_week)),
                ..named_tile(
                    first.title.clone(),
                    Some(first.said.clone()),
                    Open::Goals,
                    Fill::Personal,
                )
            }
        } else {
            Tile {
                progress: percent(met as u64, total as u64),
                ..tile(
                    format!("{met} of {total}"),
                    Some("met this week".to_owned()),
                    Open::Goals,
                    Fill::Personal,
                )
            }
        };
        (
            standings
                .iter()
                .take(LINES)
                .map(|g| line(g.title.clone(), Some(g.said.clone()), Open::Goals))
                .collect(),
            tile,
        )
    };
    section(Band::Goals, lines, tile)
}

/// Money: what was spent today, with the week under it. How to start before
/// anything was ever spent; nothing on a day with no spend after that. As a
/// tile, today's total and a plus that opens the money sheet.
pub fn money(week: &crate::money::Week, today: u64, ever: bool) -> Option<Section> {
    let add = Button { said: "Add what you spent", plus: true, does: Does::Open };
    let figure = crate::money::money(today, &week.currency);
    let lines = if today > 0 {
        vec![line(format!("{figure} spent today"), Some(week.said.clone()), Open::Money)]
    } else if !ever {
        vec![line(
            "Nothing spent yet",
            Some(
                "Say \u{201c}spent 120 on lunch\u{201d} to + Ask and it adds up here."
                    .to_owned(),
            ),
            Open::Money,
        )]
    } else {
        Vec::new()
    };
    let said = if today > 0 { "spent today" } else { "Nothing spent yet" };
    let tile = Tile {
        button: Some(add),
        ..tile(figure, Some(said.to_owned()), Open::Money, Fill::Personal)
    };
    section(Band::Money, lines, tile)
}

/// Food and water: today in a sentence, once anything was ever logged; how
/// to start before that. As a tile, today's glasses against the reader's
/// own number, and a plus that records a glass at once.
pub fn food_water(today: &crate::health::Today, ever: bool) -> Option<Section> {
    let lines = if ever {
        vec![line(today.said.clone(), None, Open::FoodWater)]
    } else {
        vec![line(
            "Nothing logged yet",
            Some(
                "Say \u{201c}drank 2 glasses of water\u{201d} to + Ask and it counts here."
                    .to_owned(),
            ),
            Open::FoodWater,
        )]
    };
    let figure = if today.goal > 0 {
        format!("{} of {}", today.glasses, today.goal)
    } else {
        today.glasses.to_string()
    };
    let said =
        if today.glasses == 1 { "glass of water today" } else { "glasses of water today" };
    let tile = Tile {
        button: Some(Button { said: "Add a glass", plus: true, does: Does::Glass }),
        progress: percent(u64::from(today.glasses), u64::from(today.goal)),
        ..tile(figure, Some(said.to_owned()), Open::FoodWater, Fill::Exercise)
    };
    section(Band::FoodWater, lines, tile)
}

/// Practice: the skills practised most this week, with the week's time.
/// How to start when there is no skill. As a tile, the first skill's week,
/// the seven days up to and including `today` (a local day) for that same
/// skill, and *Start*.
pub fn practice(practice: &crate::practice::Practice, today: i64) -> Option<Section> {
    let Some(first) = practice.skills.first() else {
        return section(
            Band::Practice,
            vec![line(
                "Add a skill to practise",
                Some("Guitar, code, a language: Saekhi counts the hours.".to_owned()),
                Open::Practice,
            )],
            named_tile(
                "Add a skill",
                Some("Saekhi counts the hours.".to_owned()),
                Open::Practice,
                Fill::Study,
            ),
        );
    };
    let week = |minutes: u64| {
        if minutes > 0 {
            format!("{} this week", crate::about::span(minutes))
        } else {
            "Not yet this week".to_owned()
        }
    };
    let lines = practice
        .skills
        .iter()
        .take(LINES)
        .map(|s| line(s.name.clone(), Some(week(s.week_minutes)), Open::Skill(s.skill.clone())))
        .collect();
    // The calendar runs to the end of this week, so it is cut at today: a
    // day still to come is never an empty dot. The skill's own days, so
    // the dots match the figure and the name beside them.
    let upto = usize::try_from(today - practice.first_day + 1).unwrap_or(0);
    let shown = &first.calendar[..upto.min(first.calendar.len())];
    let days = shown.iter().rev().take(7).rev().map(|minutes| *minutes > 0).collect();
    let figure = if first.week_minutes > 0 {
        crate::about::span(first.week_minutes)
    } else {
        "Not yet".to_owned()
    };
    let tile = Tile {
        button: Some(START),
        days,
        ..tile(
            figure,
            Some(format!("{}, this week", first.name)),
            Open::Skill(first.skill.clone()),
            Fill::Study,
        )
    };
    section(Band::Practice, lines, tile)
}

/// Come back to: the one thing of the reader's own that matters today, and
/// why.
pub fn come_back(found: Option<&crate::session::Resurfaced>) -> Option<Section> {
    let found = found?;
    section(
        Band::ComeBack,
        vec![line(found.title.clone(), Some(found.why.clone()), Open::ComeBack)],
        named_tile(found.title.clone(), Some(found.why.clone()), Open::ComeBack, Fill::Study),
    )
}

/// Review: how many cards are due and how long they take, with *Start*.
pub fn review(due: usize, minutes: u32) -> Option<Section> {
    if due == 0 {
        return None;
    }
    let cards = if due == 1 { "1 card".to_owned() } else { format!("{due} cards") };
    let about = crate::about::span(u64::from(minutes.max(1)));
    section(
        Band::Review,
        vec![Line {
            title: format!("{cards} \u{b7} about {about}"),
            sub: None,
            open: Open::Review,
            action: Some("Start"),
        }],
        Tile {
            button: Some(START),
            ..tile(cards, Some(format!("About {about}")), Open::Review, Fill::Study)
        },
    )
}

/// Notes: the shelf's first few - pinned, then the newest - by title or
/// their opening words. As a tile, the first, and how many more.
pub fn notes(shelf: &[&Page]) -> Option<Section> {
    let named: Vec<(String, NoteId)> = shelf
        .iter()
        .filter_map(|page| {
            let title = page.title.clone().or_else(|| page.opening(60))?;
            Some((title, page.note.clone()))
        })
        .collect();
    let (first, id) = named.first()?.clone();
    let lines = named
        .iter()
        .take(LINES)
        .map(|(title, id)| line(title.clone(), None, Open::Note(id.clone())))
        .collect();
    section(
        Band::Notes,
        lines,
        named_tile(first, more(named.len()), Open::Note(id), Fill::Study),
    )
}

/// Next: what to learn next on the path, and how much stands on it.
pub fn next(concept: Option<(&ConceptId, String, usize)>) -> Option<Section> {
    let (id, title, opens) = concept?;
    let sub = match opens {
        0 => None,
        1 => Some("1 other topic builds on it".to_owned()),
        n => Some(format!("{n} other topics build on it")),
    };
    section(
        Band::Next,
        vec![line(title.clone(), sub.clone(), Open::Concept(id.clone()))],
        named_tile(title, sub, Open::Concept(id.clone()), Fill::Study),
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::projection::SECTIONS;

    #[test]
    fn the_setup_follows_what_fills_the_readers_days() {
        assert_eq!(setup_for(Some(Days::Studying)), Setup::Student);
        assert_eq!(setup_for(Some(Days::Both)), Setup::Student);
        assert_eq!(setup_for(Some(Days::Working)), Setup::Work);
        assert_eq!(setup_for(Some(Days::Other)), Setup::JustTheDay);
        assert_eq!(setup_for(None), Setup::JustTheDay, "no answer is the Today of 7 Dec");
    }

    #[test]
    fn each_setup_is_said_by_its_first_three_sections() {
        assert_eq!(setup_said(Setup::Student), "Due soon, Timetable, Get back to");
        assert_eq!(setup_said(Setup::Work), "Get back to, Due soon, Goals");
        assert_eq!(setup_said(Setup::Learner), "Review, Next, Practice");
        assert_eq!(
            setup_said(Setup::JustTheDay),
            "Get back to, Due soon",
            "two sections, two names"
        );
    }

    #[test]
    fn a_reader_who_never_chose_has_the_setup_unchanged() {
        let force = in_force(None, Some(Days::Working));
        assert_eq!(force.setup, Setup::Work);
        assert_eq!(force.bands, preset(Setup::Work));
        assert!(!force.chosen && !force.changed);
        assert_eq!(in_force_said(&force), "Work");
    }

    fn chose(setup: Setup, bands: &[Band], tiles: &[Band]) -> Composed {
        Composed { setup, bands: bands.to_vec(), tiles: tiles.to_vec() }
    }

    #[test]
    fn a_changed_list_says_so_and_a_preset_does_not() {
        let own = preset(Setup::Learner);
        let same = in_force(Some(&chose(Setup::Learner, own, &default_tiles(own))), None);
        assert!(same.chosen && !same.changed);
        let moved =
            in_force(Some(&chose(Setup::Learner, &[Band::Next, Band::Review], &[])), None);
        assert!(moved.changed);
        assert_eq!(in_force_said(&moved), "Learner, changed");
    }

    #[test]
    fn a_section_turned_from_a_tile_to_rows_is_a_change_too() {
        // q-in-app-tiles: the reader chooses the look; Back to the setup
        // puts the setup's own looks back.
        let own = preset(Setup::Student);
        let rows = in_force(Some(&chose(Setup::Student, own, &[Band::Timetable])), None);
        assert!(rows.changed);
        assert_eq!(rows.look(Band::Timetable), Look::Tile);
        assert_eq!(rows.look(Band::Review), Look::Rows);
    }

    #[test]
    fn a_reader_who_never_chose_has_the_setups_own_tiles() {
        let force = in_force(None, Some(Days::Studying));
        assert_eq!(force.tiles, vec![Band::Timetable, Band::Review, Band::Money]);
        assert_eq!(force.look(Band::DueSoon), Look::Rows);
        assert!(in_force(None, None).tiles.is_empty(), "Just the day: lists only");
    }

    #[test]
    fn every_section_has_a_name_and_no_old_band_has_one() {
        for band in SECTIONS {
            assert!(named(*band).is_some(), "{band:?}");
        }
        assert_eq!(named(Band::Curiosity), None);
        assert_eq!(named(Band::Waiting), None);
    }

    #[test]
    fn an_empty_section_is_left_out() {
        assert_eq!(review(0, 0), None);
        assert_eq!(come_back(None), None);
        assert_eq!(notes(&[]), None);
        assert_eq!(next(None), None);
        assert_eq!(due_soon(&[]), None);
        assert_eq!(get_back(&[]), None);
    }

    fn deadline(title: &str, long: &str) -> crate::life::DueSoon {
        crate::life::DueSoon {
            task: Some(TaskId::new(format!("t-{title}"))),
            title: title.to_owned(),
            due: crate::time::Timestamp::from_millis(0),
            when: "Fri".to_owned(),
            said: "Due 5:00 pm".to_owned(),
            overdue: false,
            long: long.to_owned(),
            from: Some("To do"),
            reminds: None,
        }
    }

    #[test]
    fn due_soon_keeps_its_rows_and_as_a_tile_says_the_nearest_and_how_many_more() {
        let s = due_soon(&[
            deadline("DBMS report", "Due Friday at 5:00 pm"),
            deadline("Essay", "Due Monday"),
        ])
        .expect("two deadlines");
        assert!(s.lines.is_empty(), "the rows are the plan's own");
        assert_eq!(s.tile.figure, "DBMS report");
        assert!(s.tile.words);
        assert_eq!(s.tile.line.as_deref(), Some("Due Friday at 5:00 pm, and 1 more"));
        assert_eq!(s.tile.open.word(), "due_soon");
        assert_eq!(s.tile.open.id(), Some("t-DBMS report"));
        assert_eq!(s.tile.fill, Fill::Deadline);
    }

    #[test]
    fn a_review_tile_is_the_count_how_long_and_start() {
        let t = review(12, 6).expect("cards are due").tile;
        assert_eq!((t.figure.as_str(), t.words), ("12 cards", false));
        assert_eq!(t.line.as_deref(), Some("About 6 min"));
        assert_eq!(
            t.button.map(|b| (b.said, b.plus, b.does)),
            Some(("Start", false, Does::Open))
        );
    }

    #[test]
    fn the_water_tile_counts_against_the_readers_own_number_and_adds_a_glass_itself() {
        let today = crate::health::Today {
            glasses: 4,
            goal: 8,
            meals: Vec::new(),
            said: "4 glasses of water.".to_owned(),
        };
        let t = food_water(&today, true).expect("water").tile;
        assert_eq!(t.figure, "4 of 8");
        assert_eq!(t.line.as_deref(), Some("glasses of water today"));
        assert_eq!(t.progress, Some(50));
        assert_eq!(
            t.button.map(|b| (b.said, b.plus, b.does)),
            Some(("Add a glass", true, Does::Glass))
        );
        let none = crate::health::Today { glasses: 1, goal: 0, ..today };
        let one = food_water(&none, true).expect("water").tile;
        assert_eq!((one.figure.as_str(), one.progress), ("1", None));
        assert_eq!(one.line.as_deref(), Some("glass of water today"));
    }

    #[test]
    fn review_says_how_many_and_how_long_with_start() {
        let s = review(12, 6).expect("cards are due");
        assert_eq!(s.name, "Review");
        assert_eq!(s.lines[0].title, "12 cards \u{b7} about 6 min");
        assert_eq!(s.lines[0].action, Some("Start"));
        assert_eq!(review(1, 0).expect("one").lines[0].title, "1 card \u{b7} about 1 min");
    }

    #[test]
    fn money_starts_with_how_to_and_then_shows_only_a_day_with_spending() {
        let week = crate::money::Week {
            currency: "INR".to_owned(),
            total: 24_000,
            last_week: 0,
            by_kind: Vec::new(),
            days: [0; 7],
            budget: None,
            left: None,
            said: "₹240 this week.".to_owned(),
            lines: Vec::new(),
            recent: Vec::new(),
        };
        let first = money(&week, 0, false).expect("a starter before any spend");
        assert_eq!(first.lines[0].title, "Nothing spent yet");
        // A quiet day after that: nothing as rows, and the tile still has
        // its figure and its plus.
        let quiet = money(&week, 0, true).expect("built either way");
        assert!(quiet.lines.is_empty() && !quiet.draws(), "rows draw nothing");
        assert!(Section { look: Look::Tile, ..quiet }.draws(), "a tile always draws");
        let spent = money(&week, 24_000, true).expect("spent today");
        assert_eq!(spent.lines[0].title, "₹240 spent today");
        assert_eq!(spent.lines[0].sub.as_deref(), Some("₹240 this week."));
        // As a tile: the figure, and a plus that opens the money sheet.
        assert_eq!(spent.tile.figure, "₹240");
        assert_eq!(spent.tile.line.as_deref(), Some("spent today"));
        assert_eq!(spent.tile.button.map(|b| (b.plus, b.does)), Some((true, Does::Open)));
        assert_eq!(first.tile.figure, "₹0");
    }

    #[test]
    fn a_section_never_draws_more_than_three_lines() {
        let goal = |n: u32| crate::goals::Standing {
            goal: crate::ids::GoalId::new(format!("g{n}")),
            title: format!("Goal {n}"),
            unit: crate::goals::Unit::Times,
            toward: crate::op::GoalToward::Own,
            by: None,
            own: true,
            per_week: 3,
            done: 1,
            weeks: Vec::new(),
            suggested: None,
            said: "1 of 3 this week.".to_owned(),
            check_in: None,
            weeks_left: None,
        };
        let all: Vec<crate::goals::Standing> = (0..5).map(goal).collect();
        assert_eq!(goals(&all).expect("goals").lines.len(), LINES);
        // As a tile, several goals say how many are met; one says its own.
        let several = goals(&all).expect("goals").tile;
        assert_eq!((several.figure.as_str(), several.progress), ("0 of 5", Some(0)));
        let one = goals(&all[..1]).expect("a goal").tile;
        assert_eq!((one.figure.as_str(), one.progress), ("Goal 0", Some(33)));
        let starter = goals(&[]).expect("a starter");
        assert_eq!(starter.lines[0].title, "Set a goal for this week");
        // The week shows goals only once there are some, so the starter
        // opens the form instead.
        assert_eq!(starter.lines[0].open.word(), "add_goal");
    }
}
