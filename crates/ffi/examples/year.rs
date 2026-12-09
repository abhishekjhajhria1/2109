//! Writes the log of a busy student's year, for measuring the core on it.
//!
//! ```text
//! cargo run -p brain-ffi --example year -- /tmp/year/files/ops.jsonl 300
//! ```
//!
//! A year of a heavy user, so the costs the meter reports (ADR-0160) are a
//! ceiling and not a first-week picture: courses with a timetable, a skill
//! practised most days, a gym plan, topics of their own with cards reviewed
//! daily, notes with dates in them, things kept and read, and a list that
//! grows and gets done.
//!
//! The ops go through `brain_open` and `brain_append` - the path the phone
//! writes by - so the file is exactly what the app would have left.
#![allow(clippy::disallowed_types, clippy::disallowed_methods, missing_docs)]

use std::ffi::CString;

const DAY: f64 = 86_400_000.0;
/// 1 Jan 2026, 00:00 IST.
const START: f64 = 1_767_205_800_000.0;

struct Log {
    handle: *mut brain::Brain,
    n: usize,
}

impl Log {
    fn put(&mut self, op: Result<String, String>) {
        let json = CString::new(op.expect("an op")).expect("no NUL");
        // SAFETY: the handle is live until `main` frees it; the string is
        // NUL-terminated and outlives the call.
        let out = unsafe { brain::brain_append(self.handle, json.as_ptr()) };
        if out.is_null() {
            // SAFETY: the handle is live; the error string is freed once.
            let why = unsafe {
                let err = brain::brain_last_error(self.handle);
                let said = std::ffi::CStr::from_ptr(err).to_string_lossy().into_owned();
                brain::brain_string_free(err);
                said
            };
            panic!("op {} was refused: {why}", self.n);
        }
        // SAFETY: `out` came from this library and is freed once.
        unsafe { brain::brain_string_free(out) };
        self.n += 1;
    }

    fn id(&self) -> String {
        format!("y-{}", self.n)
    }
}

fn main() {
    let mut args = std::env::args().skip(1);
    let path = args.next().expect("a path for ops.jsonl");
    let days: usize = args.next().and_then(|d| d.parse().ok()).unwrap_or(300);
    if let Some(dir) = std::path::Path::new(&path).parent() {
        std::fs::create_dir_all(dir).expect("the directory");
    }
    let _ = std::fs::remove_file(&path);
    let c_path = CString::new(path.clone()).expect("no NUL");
    // SAFETY: a valid NUL-terminated path; freed below.
    let handle = unsafe { brain::brain_open(c_path.as_ptr()) };
    assert!(!handle.is_null(), "the log would not open");
    let mut log = Log { handle, n: 0 };
    let at = |day: usize, minute: usize| START + day as f64 * DAY + minute as f64 * 60_000.0;

    // Day one: four courses on a timetable, a skill, the gym, sleep.
    let courses = ["Physics", "Chemistry", "Maths", "English"];
    let week = ["mon", "tue", "wed", "thu", "fri"];
    for (i, name) in courses.iter().enumerate() {
        let slots: Vec<String> = week
            .iter()
            .enumerate()
            .filter(|(d, _)| (d + i) % 2 == 0)
            .map(|(_, d)| format!(r#"{{"day":"{d}","start":{},"minutes":60}}"#, 540 + i * 75))
            .collect();
        let fields = format!(
            r#"{{"course":"c{i}","name":"{name}","credits":4,"min_attendance":75,"slots":[{}]}}"#,
            slots.join(",")
        );
        let id = log.id();
        log.put(brain_wire::life::life_op(&id, at(0, 480 + i), "course", &fields));
    }
    let id = log.id();
    log.put(brain_wire::life::life_op(
        &id,
        at(0, 490),
        "skill",
        r#"{"skill":"g","name":"Guitar","target_hours":0,"per_week":5,"minutes":30}"#,
    ));
    let id = log.id();
    log.put(brain_wire::life::life_op(
        &id,
        at(0, 491),
        "exercise_plan",
        r#"{"kind":"gym","per_week":4,"minutes":60,"from":1020,"until":1200,"hard":false}"#,
    ));
    let id = log.id();
    log.put(brain_wire::life::life_op(
        &id,
        at(0, 492),
        "sleep",
        r#"{"fixed":true,"bed":1410,"wake":420}"#,
    ));

    // Forty topics of their own, ten cards each.
    for c in 0..40 {
        let id = log.id();
        log.put(brain_wire::sources::concept_declared_op(
            &id,
            at(0, 500 + c),
            &format!("yours/topic-{c}"),
            &format!("Topic {c} of the syllabus"),
        ));
        for k in 0..10 {
            let id = log.id();
            log.put(brain_wire::card_created_op(
                &id,
                at(0, 560 + c),
                &format!("card-{c}-{k}"),
                &format!("yours/topic-{c}"),
                &format!("What is the rule numbered {k} in topic {c}?"),
                &format!("Rule {k}: state it, then give the example from class."),
            ));
        }
    }

    for day in 1..days {
        // Every op of a day a minute after the one before, from 06:00: the
        // phone writes in the order things happen, and a log that did not
        // would measure the core's out-of-order rebuild instead of a day.
        let minute = std::cell::Cell::new(360usize);
        let tick = || {
            minute.set(minute.get() + 1);
            minute.get()
        };
        let weekday = day % 7;
        // Forty reviews a day, across the cards that exist by now.
        for r in 0..40 {
            let card = (day * 37 + r * 11) % 400;
            let grade = [3u8, 3, 4, 2, 3, 1, 3, 4][(day + r) % 8];
            let id = log.id();
            log.put(brain_wire::card_reviewed_op(
                &id,
                at(day, tick()),
                &format!("card-{}-{}", card / 10, card % 10),
                grade,
                4_000 + (r as u32 * 300),
            ));
        }
        // Classes marked on weekdays.
        if weekday < 5 {
            for (i, _) in courses.iter().enumerate().filter(|(i, _)| (weekday + i) % 2 == 0) {
                let attended = (day + i) % 9 != 0;
                let id = log.id();
                log.put(brain_wire::life::life_op(
                    &id,
                    at(day, tick()),
                    "class_marked",
                    &format!(r#"{{"course":"c{i}","attended":{attended}}}"#),
                ));
            }
        }
        // Practice five days in seven, with words.
        if weekday != 2 && weekday != 6 {
            let id = log.id();
            log.put(brain_wire::life::life_op(
                &id,
                at(day, tick()),
                "practised",
                &format!(
                    r#"{{"skill":"g","minutes":{},"focus":"Chord changes, day {day}","next":"The bridge, slowly"}}"#,
                    20 + day % 25
                ),
            ));
        }
        // The gym four days in seven.
        if weekday % 2 == 1 {
            let id = log.id();
            log.put(brain_wire::life::life_op(
                &id,
                at(day, tick()),
                "exercise_logged",
                r#"{"minutes":55}"#,
            ));
        }
        // A note most days: a title, four lines, one with a date in it.
        if day % 4 != 0 {
            let note = format!("note-{day}");
            let id = log.id();
            log.put(brain_wire::note_created_op(&id, at(day, tick()), &note));
            let id = log.id();
            log.put(brain_wire::note_titled_op(
                &id,
                at(day, tick()),
                &note,
                &format!("{} notes, week {}", courses[day % 4], day / 7),
            ));
            for b in 0..4 {
                let text = if b == 3 {
                    format!(
                        "Assignment {} due {} {}",
                        day,
                        1 + (day + 9) % 27,
                        MONTHS[(day / 30 + 1) % 12]
                    )
                } else {
                    format!(
                        "Line {b} of the lecture: the ratio of forces stays the same when the \
                         mass doubles, so check the units before the numbers ({day})."
                    )
                };
                let id = log.id();
                log.put(brain_wire::block_upserted_op(
                    &id,
                    at(day, tick()),
                    &note,
                    &format!("{note}-b{b}"),
                    None,
                    b as u32,
                    &text,
                ));
            }
        }
        // Two things kept a day; one of them read by the phone.
        for k in 0..2 {
            let capture = format!("cap-{day}-{k}");
            let kind = ["article", "bookmark", "pdf", "video"][(day + k) % 4];
            let id = log.id();
            log.put(brain_wire::capture_saved_op(
                &id,
                at(day, tick()),
                &capture,
                &format!("https://example.test/{day}/{k}"),
                &format!(
                    "{} {} for {}",
                    ["Guide", "Notice", "Sheet"][day % 3],
                    day,
                    courses[k]
                ),
                kind,
                &format!("hash-{day}-{k}"),
                320,
                None,
            ));
            if k == 0 {
                let id = log.id();
                // The builder answers `{op, words, title}`; the op is appended.
                let read = brain_wire::finding::capture_read_op(
                    &id,
                    at(day, tick()),
                    &capture,
                    &format!(
                        "Office notice {day}\n\nThe fee of Rs 4,500 is due {} {}. Bring the \
                         receipt and two photographs to room 14. Late forms are not taken.\n\n{}",
                        1 + (day + 3) % 27,
                        MONTHS[(day / 30 + 1) % 12],
                        "The syllabus for the unit test covers chapters four to seven. ".repeat(12)
                    ),
                )
                .and_then(|json| {
                    let value: serde_json::Value =
                        serde_json::from_str(&json).map_err(|e| e.to_string())?;
                    Ok(value["op"].to_string())
                });
                log.put(read);
            }
        }
        // Three things for the list; two get done.
        for t in 0..3 {
            let task = format!("task-{day}-{t}");
            let id = log.id();
            log.put(brain_wire::tasks::task_set_op(
                &id,
                at(day, tick()),
                &task,
                &format!("{} for {}", ["Revise", "Submit", "Read"][t], courses[(day + t) % 4]),
                at(day + 1 + t, 1080),
                0.0,
                30,
                "",
                "",
                "",
                "",
                "",
                -1.0,
                "",
            ));
            if t < 2 {
                let id = log.id();
                log.put(brain_wire::tasks::task_done_op(&id, at(day, tick()), &task, true));
            }
        }
    }

    println!("{} ops over {days} days -> {path}", log.n);
    // What writing them cost, from the meter: the whole year's appends.
    // SAFETY: the handle is live; the string is freed once.
    let costs = unsafe {
        let out = brain::brain_costs(handle);
        let said = std::ffi::CStr::from_ptr(out).to_string_lossy().into_owned();
        brain::brain_string_free(out);
        said
    };
    println!("the meter: {costs}");
    // SAFETY: the handle came from `brain_open` and is freed exactly once.
    unsafe { brain::brain_free(handle) };
}

const MONTHS: [&str; 12] =
    ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
