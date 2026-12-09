/// What the core answers, as types.
///
/// Everything crossing the boundary is a JSON string, and **`num` decoding is
/// the single most common cause of a blank screen in this app**. A JSON number
/// that happens to be whole decodes as `int`, not `double`; `as double?` on it
/// throws, the build method dies, and the reader gets grey. So there is no bare
/// `as int?` or `as double?` anywhere below — only [_int] and [_real].
///
/// The second failure is quieter and did real damage: **a screen reading a field
/// the core does not send fails silently.** `library['inbox_count']` was never
/// sent, so *You* said "nothing yet" with five unread saves behind it. A missing
/// key reads as a legitimate zero. Every field here was checked against a
/// literal answer from the real core — see `test/fixtures/`, which is generated
/// by running the core rather than written by hand.
library;

import 'dart:convert';
import 'dart:math' as math;

int _int(Map<String, dynamic> m, String key) => (m[key] as num?)?.toInt() ?? 0;

double _real(Map<String, dynamic> m, String key) =>
    (m[key] as num?)?.toDouble() ?? 0;

/// Epoch milliseconds as a local instant, or null when the core sent none.
DateTime? _instant(Object? millis) =>
    millis is num ? DateTime.fromMillisecondsSinceEpoch(millis.toInt()) : null;

String _str(Map<String, dynamic> m, String key) => (m[key] as String?) ?? '';

List<String> _strings(Map<String, dynamic> m, String key) =>
    ((m[key] as List?) ?? const []).whereType<String>().toList(growable: false);

/// A tile from the core, or null when there is none or it has no figure.
DayTile? _tile(Object? raw) {
  if (raw is! Map<String, dynamic> || _str(raw, 'figure').isEmpty) return null;
  final Object? button = raw['button'];
  return DayTile(
    figure: _str(raw, 'figure'),
    words: raw['words'] == true,
    line: _maybe(raw, 'line'),
    open: _str(raw, 'open'),
    id: _maybe(raw, 'id'),
    button: button is Map<String, dynamic> && _str(button, 'said').isNotEmpty
        ? DayButton(
            said: _str(button, 'said'),
            plus: button['plus'] == true,
            does: _str(button, 'does'),
          )
        : null,
    progress: (raw['progress'] as num?)?.toInt(),
    days: <bool>[
      for (final Object? day in (raw['days'] as List?) ?? const <Object?>[])
        day == true,
    ],
    fill: _maybe(raw, 'fill'),
  );
}

/// A string the core may legitimately send as null.
///
/// [_str] flattens null to `''` and that is right for a name that must always
/// draw; it is wrong for a title, because **an untitled note and a note titled
/// with a space are different things** and only one of them should be drawn as
/// "Untitled".
String? _maybe(Map<String, dynamic> m, String key) {
  final Object? held = m[key];
  return held is String && held.trim().isNotEmpty ? held : null;
}

Map<String, dynamic> _obj(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

/// The rows of a list answer. **Anything that is not a list is no rows**,
/// never a cast that throws: a core answering an error object where a list
/// was expected must draw as nothing, not grey the screen (ADR-0157 found
/// it, with *Ready for your go-ahead*).
/// A JSON array already decoded, or none: never throws on another shape.
List<Object?> _list(Object? value) =>
    value is List ? value.cast<Object?>() : const <Object?>[];

List<Map<String, dynamic>> _rows(String json) {
  final Object? decoded = jsonDecode(json);
  if (decoded is! List) return const <Map<String, dynamic>>[];
  return decoded.whereType<Map<String, dynamic>>().toList(growable: false);
}

/// The five temperatures, as the core names them on the wire.
///
/// Parsed from the string rather than from an index, because an enum's ordinal
/// is not a wire format and reordering the Rust enum would silently relabel
/// every star in the app.
enum Heat {
  unlit,
  seen,
  encoded,
  mastered,
  cooling;

  /// The word the core sends. Unknown values fall back to [unlit] rather than
  /// throwing: a new temperature added in the core should grey out here, not
  /// take the screen down.
  static Heat parse(String? wire) => switch (wire) {
    'seen' => Heat.seen,
    'encoded' => Heat.encoded,
    'mastered' => Heat.mastered,
    'cooling' => Heat.cooling,
    _ => Heat.unlit,
  };
}

/// Everything the Today screen shows.
///
/// [headline] is **already worded by the core**. A screen that composes its own
/// sentence has made a second source of truth, and the extension will disagree
/// with it inside a week.
class TodayView {
  const TodayView({
    required this.headline,
    required this.dueCards,
    required this.dueMinutes,
    required this.inboxCount,
    required this.inboxMinutes,
    required this.slipping,
    required this.nextToLearn,
    required this.census,
    required this.exams,
    required this.offer,
    required this.conceptsKnown,
    required this.mastered,
    this.mix,
    this.pacing,
    this.sitting,
    this.headlineKind = 'queue',
    this.headlineConcept,
    this.recall,
    this.season,
  });

  factory TodayView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    final Map<String, dynamic> rawCensus =
        (m['census'] as Map?)?.cast<String, dynamic>() ?? const {};
    return TodayView(
      headline: _str(m, 'headline'),
      dueCards: _int(m, 'due_cards'),
      dueMinutes: _int(m, 'due_minutes'),
      inboxCount: _int(m, 'inbox_count'),
      inboxMinutes: _int(m, 'inbox_minutes'),
      slipping: _int(m, 'slipping'),
      nextToLearn: _strings(m, 'next_to_learn'),
      census: {
        for (final MapEntry<String, dynamic> e in rawCensus.entries)
          Heat.parse(e.key): (e.value as num?)?.toInt() ?? 0,
      },
      exams: _strings(m, 'exams'),
      offer: m['offer'] as String?,
      conceptsKnown: _int(m, 'concepts_known'),
      mastered: _real(m, 'mastered'),
      mix: switch (m['mix']) {
        final Map<String, dynamic> mix => Mix(
          lead: _str(mix, 'lead'),
          said: _str(mix, 'said'),
        ),
        _ => null,
      },
      pacing: m['pacing'] as String?,
      sitting: (m['sitting'] as num?)?.toInt(),
      // `queue` when absent: an older core only ever led with the queue, and
      // reading it as anything else would drop the count from both places.
      headlineKind: (m['headline_kind'] as String?) ?? 'queue',
      headlineConcept: m['headline_concept'] as String?,
      recall: switch (m['recall']) {
        final num r => r.toDouble().clamp(0.0, 1.0),
        _ => null,
      },
      season: switch (m['season']) {
        final String s when s.isNotEmpty => s,
        _ => null,
      },
    );
  }

  /// How much of what the paths cover could be recalled right now, 0..1,
  /// weighted by exam weight: **the moon's lit share** (ADR-0092).
  ///
  /// Only answered cards count, so it is 0 on day one and after any number of
  /// saves, and it falls between reviews because memory does. Null with no
  /// path, and from a core older than the moon — both draw no moon at all.
  final double? recall;

  /// The solar term now, by its English name — *Autumn Equinox* (ADR-0092).
  /// From the core's table, checked against Japan's observatory; null outside
  /// it, and then the date stands alone rather than beside a guess.
  final String? season;

  /// Which kind of sentence [headline] is: `empty`, `rest`, `slipping`,
  /// `next`, `queue` or `inbox` (ADR-0058). Read only to decide whether the
  /// review button still needs to say how many cards are due.
  final String headlineKind;

  /// The concept the headline names, when it names one.
  ///
  /// Said by the core so a screen drawing the headline and a list under it can
  /// avoid saying one concept twice without reading the sentence (ADR-0060).
  final String? headlineConcept;

  /// Which followed path leads today, and the core's sentence saying why.
  ///
  /// **Null for one path, and null whenever no reason is clear-cut** — which is
  /// most days (ADR-0056). A surface draws the absence, never a guess.
  final Mix? mix;

  /// Why no new concepts arrive today, already worded, or null when they do.
  final String? pacing;

  /// How many cards into a sitting this reader stays sharp, once the core has
  /// the evidence; null until then, and null with adapting switched off.
  final int? sitting;

  /// The one sentence at the top. Never composed on the surface.
  final String headline;

  /// How many cards are due now.
  final int dueCards;

  /// How long they will take, in minutes. Computed by the core — a screen that
  /// divides words by 200 has made a second source of truth.
  final int dueMinutes;

  /// Unread captures.
  final int inboxCount;

  /// How long the inbox would take to read.
  final int inboxMinutes;

  /// How many concepts are cooling.
  final int slipping;

  /// Concept ids to learn next, best first.
  final List<String> nextToLearn;

  /// How many concepts sit at each temperature. The whole sky, counted.
  final Map<Heat, int> census;

  /// Which exams this reader has chosen. **Empty means day one** — and that is
  /// the only reliable signal for it, because a fresh core still reports cards
  /// due from the bundled deck.
  final List<String> exams;

  /// The one feature ready to be volunteered, or null.
  ///
  /// **At most one, ever** — two arrivals in one sitting reads as a tutorial.
  final String? offer;

  /// How many concepts are lit at all.
  final int conceptsKnown;

  /// Fraction of the chosen exams' concepts held, 0..1.
  final double mastered;

  /// Whether this reader has told the app what they are preparing for.
  bool get hasChosenExam => exams.isNotEmpty;
}

/// The lead path among several, and why (ADR-0056).
class Mix {
  const Mix({required this.lead, required this.said});

  /// The exam id that leads.
  final String lead;

  /// The core's sentence: *"Mostly GRE Quant today: its exam is 38 days out,
  /// and GMAT Focus has no date."*
  final String said;
}

/// What the app has noticed about how this reader studies, and the two
/// switches that govern it (ADR-0056, ADR-0057).
/// How close this reader is to having their own forgetting curve (ADR-0017).
///
/// **Not a score and not a target.** It exists so the app can answer *why has
/// nothing been personalised yet* with a number rather than a shrug — and the
/// number stops being mentioned the moment it is reached, because a thing that
/// has already happened is not a thing to work towards.

class FitView {
  const FitView({required this.have, required this.needed});

  /// A reader the core has not been asked about.
  static const FitView none = FitView(have: 0, needed: 0);

  static FitView parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return FitView(
      have: (m['have'] as num?)?.toInt() ?? 0,
      needed: (m['needed'] as num?)?.toInt() ?? 0,
    );
  }

  /// Review outcomes there are to fit against.
  final int have;

  /// How many the core wants before it will fit anything.
  final int needed;

  /// Whether a fit would be attempted at all.
  bool get ready => needed > 0 && have >= needed;

  /// How many more are wanted. Zero once there are enough.
  int get more => ready ? 0 : (needed - have).clamp(0, needed);
}

/// How far a reader is from a fit of the **whole** weight set.
///
/// The bigger, later twin of [FitView]. That one gates a single parameter —
/// the shape of the forgetting curve — at 120 review outcomes. This one gates
/// the other twenty weights, which describe how a memory *evolves* and can
/// only be scored by replaying whole cards, so it needs chains rather than
/// points: **400 reviews across 40 cards**.
///
/// Two numbers rather than one, deliberately. Four hundred reviews spread over
/// five cards is a fortnight with five cards rather than a memory, and a
/// screen that showed one number could not say which half was missing — which
/// is the difference between "keep going" and "review something else".
class WeightFitView {
  const WeightFitView({
    required this.reviews,
    required this.cards,
    required this.reviewsNeeded,
    required this.cardsNeeded,
    required this.ready,
  });

  /// A reader the core has not been asked about.
  static const WeightFitView none = WeightFitView(
    reviews: 0,
    cards: 0,
    reviewsNeeded: 0,
    cardsNeeded: 0,
    ready: false,
  );

  static WeightFitView parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return WeightFitView(
      reviews: (m['reviews'] as num?)?.toInt() ?? 0,
      cards: (m['cards'] as num?)?.toInt() ?? 0,
      reviewsNeeded: (m['reviews_needed'] as num?)?.toInt() ?? 0,
      cardsNeeded: (m['cards_needed'] as num?)?.toInt() ?? 0,
      // **Read, never re-derived.** The core owns the comparison; a surface
      // that computed it again would eventually disagree with the thing that
      // actually decides, and the disagreement would look like a bug in the
      // schedule rather than in a screen.
      ready: m['ready'] == true,
    );
  }

  /// Scorable review outcomes held in whole chains.
  final int reviews;

  /// Cards contributing a chain.
  final int cards;

  /// Reviews the core wants before it will try.
  final int reviewsNeeded;

  /// Cards it wants before it will try.
  final int cardsNeeded;

  /// Whether both floors are cleared, as the core says.
  final bool ready;

  /// How many more reviews are wanted. Zero once there are enough.
  int get moreReviews => reviews >= reviewsNeeded ? 0 : reviewsNeeded - reviews;

  /// How many more cards are wanted. Zero once there are enough.
  int get moreCards => cards >= cardsNeeded ? 0 : cardsNeeded - cards;

  /// Whether the thing still missing is **variety** rather than repetition.
  ///
  /// The case worth saying out loud: somebody grinding twenty cards will never
  /// arrive, because a chain stops at its cap and more of the same cards stops
  /// being more evidence. "Keep going" would be false advice.
  bool get needsMoreCards => !ready && moreReviews == 0 && moreCards > 0;
}

/// What this app may notice elsewhere on the phone (ADR-0080).
///
/// **Four fields for two sources**, because "no" and "never asked" are
/// different screens: one says the reader turned it off and can turn it back
/// on, the other has simply never come up. A screen that conflated them would
/// either nag somebody who declined or hide the switch from somebody who never
/// saw it.
class CatchingView {
  const CatchingView({
    required this.screenshot,
    required this.clipboard,
    required this.screenshotAnswered,
    required this.clipboardAnswered,
    this.folder = false,
    this.folderAnswered = false,
  });

  /// A reader nobody has asked. Both off, neither answered — which is what a
  /// core with no `CatchingAllowed` op in the log answers.
  static const CatchingView none = CatchingView(
    screenshot: false,
    clipboard: false,
    screenshotAnswered: false,
    clipboardAnswered: false,
  );

  static CatchingView parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return CatchingView(
      // **Never `!= false`.** These are consents, so a missing key from an
      // older core must read as *not granted*. The opposite default belongs to
      // `UsageView.adapting`, which is a preference.
      screenshot: m['screenshot'] == true,
      clipboard: m['clipboard'] == true,
      screenshotAnswered: m['screenshot_answered'] == true,
      clipboardAnswered: m['clipboard_answered'] == true,
      folder: m['folder'] == true,
      folderAnswered: m['folder_answered'] == true,
    );
  }

  /// Whether a screenshot made anywhere on the phone may be noticed.
  final bool screenshot;

  /// Whether what was last copied may be read when this app comes to the front.
  final bool clipboard;

  /// Whether the reader has ever answered about screenshots.
  final bool screenshotAnswered;

  /// Whether the reader has ever answered about the clipboard.
  final bool clipboardAnswered;

  /// Whether new pictures in the linked folder may be listed (ADR-0126).
  final bool folder;

  /// Whether the reader has ever answered about the folder.
  final bool folderAnswered;

  /// Whether this source is on.
  bool granted(String source) => switch (source) {
    'screenshot' => screenshot,
    'folder' => folder,
    _ => clipboard,
  };

  /// Whether the reader has answered about this source.
  bool answered(String source) => switch (source) {
    'screenshot' => screenshotAnswered,
    'folder' => folderAnswered,
    _ => clipboardAnswered,
  };

  /// Whether anything at all is being caught. The one line You needs.
  bool get any => screenshot || clipboard;
}

/// Which connectors an AI app the reader connected may read (ADR-0089), as
/// `brain_connectors` answers it.
/// One of a new reader's first steps on Today (ADR-0176). Every word is the
/// core's.
class FirstStep {
  const FirstStep({
    required this.key,
    required this.title,
    required this.said,
    required this.done,
    this.concept,
    this.skill,
  });

  /// `timetable`, `keep`, `learn`, `practise` or `path`: what a tap opens.
  final String key;

  /// What to do, as a button says it.
  final String title;

  /// Why, in a line.
  final String said;

  /// Whether the log already holds it.
  final bool done;

  /// For `learn`: the topic it starts.
  final String? concept;

  /// For `practise`: the skill whose sheet it opens.
  final String? skill;

  /// The steps, or none - once all are done, after *Not now*, or from an
  /// older core.
  static List<FirstStep> parseAll(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! List) return const <FirstStep>[];
    return <FirstStep>[
      for (final Object? row in decoded)
        if (row is Map<String, dynamic> && _str(row, 'title').isNotEmpty)
          FirstStep(
            key: _str(row, 'key'),
            title: _str(row, 'title'),
            said: _str(row, 'said'),
            done: row['done'] == true,
            concept: row['concept'] as String?,
            skill: row['skill'] as String?,
          ),
    ];
  }
}

class ConnectorsView {
  const ConnectorsView({
    required this.studied,
    required this.notes,
    this.day = false,
  });

  /// A reader who has opened none, which is what a log with no
  /// `ConnectorAllowed` op answers.
  static const ConnectorsView none = ConnectorsView(
    studied: false,
    notes: false,
  );

  static ConnectorsView parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    // Consents, so a key missing from an older core reads as closed.
    return ConnectorsView(
      studied: m['studied'] == true,
      notes: m['notes'] == true,
      day: m['day'] == true,
    );
  }

  /// Whether what was studied may be read.
  final bool studied;

  /// Whether notes and saved pages may be read.
  final bool notes;

  /// Whether the day may be read (ADR-0175).
  final bool day;

  /// Whether this connector is open: `studied`, `notes` or `day`.
  bool open(String connector) => switch (connector) {
    'studied' => studied,
    'notes' => notes,
    'day' => day,
    _ => false,
  };
}

/// One setup Edit Today offers (ADR-0195): its wire key and its name.
class SetupChoice {
  const SetupChoice({
    required this.key,
    required this.name,
    this.said = '',
    this.sections = const <String>[],
    this.tiles = const <String>[],
  });

  /// What is sent back: `student`, `work`, `learner`, `just_the_day`.
  final String key;

  /// *Student*, *Just the day* - the core's words.
  final String name;

  /// Its first three sections by name - *Due soon, Timetable, Get back to* -
  /// the line under it on day one's last page (ADR-0209).
  final String said;

  /// The setup's own sections, in order: what a tap on it sends back. The
  /// core's list, so the phone keeps no copy of a preset.
  final List<String> sections;

  /// Which of [sections] the setup draws as tiles, sent back with them.
  final List<String> tiles;
}

/// One row of Edit Today: a section, the line saying what it is, and
/// whether it is on.
class SectionChoice {
  const SectionChoice({
    required this.key,
    required this.name,
    required this.about,
    required this.on,
    this.tile = false,
  });

  /// The core's word for it, which is also what is sent back.
  final String key;

  /// *Get back to*.
  final String name;

  /// *People you said you'd reply to*.
  final String about;

  /// Whether Today carries it.
  final bool on;

  /// Whether it draws as a tile (ADR-0195 §6): on Today, the reader's look;
  /// off it, the look the core gives it once switched on.
  final bool tile;
}

/// What Edit Today shows (ADR-0195): the setup in force, and all eleven
/// sections, the ones on in the reader's order and the rest after them.
///
/// **Nothing on this side decides what Today draws** - that is
/// `DayView.sections`, filled by the core. This is the list the reader
/// edits, and every word of it is the core's.
class CompositionView {
  const CompositionView({
    required this.setup,
    required this.said,
    required this.chosen,
    required this.changed,
    required this.setups,
    required this.sections,
  });

  /// What a screen draws before the first reply: a reader who never chose,
  /// with nothing to offer yet.
  static const CompositionView none = CompositionView(
    setup: 'just_the_day',
    said: '',
    chosen: false,
    changed: false,
    setups: <SetupChoice>[],
    sections: <SectionChoice>[],
  );

  static CompositionView parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return CompositionView(
      setup: _str(m, 'setup'),
      said: _str(m, 'said'),
      chosen: m['chosen'] == true,
      changed: m['changed'] == true,
      setups: <SetupChoice>[
        for (final Object? row in (m['setups'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> && _str(row, 'key').isNotEmpty)
            SetupChoice(
              key: _str(row, 'key'),
              name: _str(row, 'name'),
              said: _str(row, 'said'),
              sections: _strings(row, 'sections'),
              tiles: _strings(row, 'tiles'),
            ),
      ],
      sections: <SectionChoice>[
        for (final Object? row in (m['sections'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> && _str(row, 'key').isNotEmpty)
            SectionChoice(
              key: _str(row, 'key'),
              name: _str(row, 'name'),
              about: _str(row, 'about'),
              on: row['on'] == true,
              tile: row['tile'] == true,
            ),
      ],
    );
  }

  /// The setup in force, as its key.
  final String setup;

  /// *Student*, or *Student, changed*.
  final String said;

  /// Whether the reader ever picked on the new Today. Until they do, the
  /// setup follows what they said fills their days.
  final bool chosen;

  /// Whether the sections differ from the setup's own.
  final bool changed;

  /// The four setups, in the order Edit Today shows them.
  final List<SetupChoice> setups;

  /// Every section, the ones on first in the reader's order.
  final List<SectionChoice> sections;

  /// The keys that are on, in order: what is sent back after a change.
  List<String> get on => <String>[
    for (final SectionChoice s in sections)
      if (s.on) s.key,
  ];

  /// The keys on Today drawn as tiles, in order: sent back with [on].
  List<String> get tiles => <String>[
    for (final SectionChoice s in sections)
      if (s.on && s.tile) s.key,
  ];
}

/// One section Today draws (ADR-0195): a name and its lines, all the core's.
///
/// *Get back to* and *Due soon* have their own rows on [DayView]; their
/// section carries no lines and only says where they go.
///
/// **A section the reader shows as a tile carries [tile]** (ADR-0195 §6),
/// and is drawn as that tile alone; one shown as rows carries none. The
/// look is the core's answer, never decided here.
class DaySection {
  const DaySection({
    required this.key,
    required this.name,
    this.lines = const <DayLine>[],
    this.tile,
  });

  /// The section's word: `money`, `due_soon`.
  final String key;

  /// *Money*.
  final String name;

  final List<DayLine> lines;

  /// The tile, when the section is drawn as one.
  final DayTile? tile;
}

/// A section drawn as one tile, as the core words it: the section's name,
/// then [figure], then [line], and at most one [button].
class DayTile {
  const DayTile({
    required this.figure,
    required this.open,
    this.words = false,
    this.line,
    this.id,
    this.button,
    this.progress,
    this.days = const <bool>[],
    this.fill,
  });

  /// *12 cards*, *₹240*, *4 of 8* - or a name: *Aman*, *Percentages*.
  final String figure;

  /// Whether [figure] is words: drawn smaller, on up to two lines.
  final bool words;

  /// The line under the figure.
  final String? line;

  /// What a tap on the tile opens, as [DayLine.open] does, plus
  /// `get_back_to` and `due_soon`.
  final String open;

  /// Which one, where [open] names a thing.
  final String? id;

  final DayButton? button;

  /// How far along, 0 to 100, drawn as a bar.
  final int? progress;

  /// The last seven days, oldest first, drawn as dots: Practice only.
  final List<bool> days;

  /// Its colour under Pastel rows (`study`, `personal`, ...).
  final String? fill;
}

/// A tile's one button.
class DayButton {
  const DayButton({required this.said, required this.does, this.plus = false});

  /// Its word, *Start* - or, for a plus, what a screen reader says.
  final String said;

  /// Drawn as a plus rather than its word.
  final bool plus;

  /// `open` - what the tile opens - or `glass`, which records a glass of
  /// water at once.
  final String does;
}

/// One line of a section, and what a tap on it opens.
class DayLine {
  const DayLine({
    required this.title,
    required this.open,
    this.sub,
    this.id,
    this.action,
  });

  /// *₹240 spent today*.
  final String title;

  /// The quieter second line, or null.
  final String? sub;

  /// What a tap opens, as the core's word: `review`, `timetable`, `goals`,
  /// `add_goal`, `money`, `food_water`, `skill`, `practice`, `come_back`,
  /// `note`, `concept`.
  final String open;

  /// Which one, where [open] names a thing: a skill, a note, a concept.
  final String? id;

  /// A word for a button at the line's end, *Start*, or null.
  final String? action;
}

class UsageView {
  const UsageView({
    required this.observing,
    required this.adapting,
    required this.noticed,
    required this.sitting,
  });

  /// A reader who was never asked: not observed, plan adapting, nothing noticed.
  static const UsageView none = UsageView(
    observing: false,
    adapting: true,
    noticed: <String>[],
    sitting: null,
  );

  static UsageView parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return UsageView(
      observing: m['observing'] == true,
      // **On unless the core says otherwise.** A preference, not a consent —
      // and a missing key from an older core must not read as the reader
      // having switched it off.
      adapting: m['adapting'] != false,
      noticed: _strings(m, 'noticed'),
      sitting: (m['sitting'] as num?)?.toInt(),
    );
  }

  /// Whether the reader allowed the app to notice how they study.
  final bool observing;

  /// Whether the plan adapts to how they study.
  final bool adapting;

  /// What was concluded, in the core's sentences. Empty for anybody who said
  /// no, and for anybody the evidence has not yet arrived for.
  final List<String> noticed;

  /// The run length reviews are offered in, or null.
  final int? sitting;
}

/// One star.
class MapNode {
  const MapNode({required this.id, required this.heat, required this.recall});

  static List<MapNode> parseAll(String json) => [
    for (final Map<String, dynamic> m in _rows(json))
      MapNode(
        id: _str(m, 'id'),
        heat: Heat.parse(m['state'] as String?),
        recall: _real(m, 'recall'),
      ),
  ];

  /// The concept id. Also the seed for this star's position — the sky is a pure
  /// function of these strings, never of a layout pass.
  final String id;

  /// Its temperature.
  final Heat heat;

  /// Probability of recall right now, 0..1.
  final double recall;
}

/// A question answered from what the reader kept (ADR-0129): the reader's
/// own passages, each with where it came from. **No model wrote any of it.**
class Asked {
  const Asked({
    required this.asking,
    required this.said,
    required this.cited,
    this.lend = false,
  });

  static const Asked none = Asked(asking: false, said: '', cited: <CitedRow>[]);

  factory Asked.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return Asked(
      asking: m['asking'] == true,
      lend: m['lend'] == true,
      said: _str(m, 'said'),
      cited: <CitedRow>[
        for (final Object? row in (m['cited'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>)
            CitedRow(
              kind: _str(row, 'kind'),
              id: _str(row, 'id'),
              title: _str(row, 'title'),
              passage: _str(row, 'passage'),
              url: row['url'] as String?,
            ),
      ],
    );
  }

  /// Whether the core read the query as a question.
  final bool asking;

  /// Whether the reader's own AI may word the answer from what is cited
  /// (ADR-0143). A consent: a missing key reads as no.
  final bool lend;

  /// The line that leads the answer, or says nothing kept says it.
  final String said;
  final List<CitedRow> cited;
}

/// One thing an answer cites.
class CitedRow {
  const CitedRow({
    required this.kind,
    required this.id,
    required this.title,
    required this.passage,
    this.url,
  });

  /// `note` or `capture`.
  final String kind;
  final String id;
  final String title;
  final String passage;
  final String? url;
}

/// One of the reader's own things, back when it matters (ADR-0130).
class Resurfaced {
  const Resurfaced({
    required this.kind,
    required this.id,
    required this.title,
    required this.concept,
    required this.why,
  });

  /// Null when the core has nothing to bring back, which is most days.
  static Resurfaced? parse(String json) {
    final Object? m = jsonDecode(json);
    if (m is! Map<String, dynamic>) return null;
    return Resurfaced(
      kind: _str(m, 'kind'),
      id: _str(m, 'id'),
      title: _str(m, 'title'),
      concept: _str(m, 'concept'),
      why: _str(m, 'why'),
    );
  }

  /// `saved` or `note`.
  final String kind;
  final String id;
  final String title;
  final String concept;

  /// Why now, in the core's words.
  final String why;
}

/// One thing coming up: a found date or a timed task, in the core's order.
class ComingItem {
  const ComingItem({
    required this.kind,
    required this.title,
    required this.start,
    this.note,
    this.block,
    this.said,
    this.task,
  });

  /// `date` or `task`.
  final String kind;
  final String title;
  final DateTime start;
  final String? note;
  final String? block;
  final String? said;
  final String? task;
}

/// What is coming, soonest first: dates and tasks in one order.
class ComingUp {
  const ComingUp({required this.items, required this.total});

  static const ComingUp none = ComingUp(items: <ComingItem>[], total: 0);

  factory ComingUp.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return ComingUp(
      items: <ComingItem>[
        for (final Object? row in (m['items'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>)
            ComingItem(
              kind: _str(row, 'kind'),
              title: _str(row, 'title'),
              start:
                  _instant(row['start_ms']) ??
                  DateTime.fromMillisecondsSinceEpoch(0),
              note: row['note'] as String?,
              block: row['block'] as String?,
              said: row['said'] as String?,
              task: row['task'] as String?,
            ),
      ],
      total: _int(m, 'total'),
    );
  }

  final List<ComingItem> items;
  final int total;

  bool get isEmpty => items.isEmpty;
}

/// A concept the Atlas's search found (ADR-0140).
class FoundConcept {
  const FoundConcept({
    required this.id,
    required this.title,
    required this.heat,
  });

  static List<FoundConcept> parseAll(String json) => <FoundConcept>[
    for (final Map<String, dynamic> m in _rows(json))
      FoundConcept(
        id: _str(m, 'id'),
        title: _str(m, 'title'),
        heat: Heat.parse(m['state'] as String?),
      ),
  ];

  final String id;
  final String title;
  final Heat heat;
}

/// Why one card keeps being failed. From `brain_diagnose`.
///
/// **The most valuable thing this product can say**, and the reason it models a
/// graph rather than a pile of cards: not *you are failing this*, but *you never
/// learned the thing underneath it, and it is called this*.
///
/// The verdict is the core's word and is never composed here. Three surfaces
/// have to agree about when somebody is struggling and why, and a surface that
/// decides for itself is a surface that will eventually tell somebody they are
/// missing a foundation they hold.
class Diagnosis {
  const Diagnosis({
    required this.card,
    required this.concept,
    required this.lapses,
    required this.missing,
    required this.verdict,
  });

  static List<Diagnosis> parseAll(String json) => [
    for (final Map<String, dynamic> m in _rows(json))
      Diagnosis(
        card: _str(m, 'card'),
        concept: _str(m, 'concept'),
        lapses: _int(m, 'lapses'),
        missing: [
          for (final Object? id in (m['missing'] as List?) ?? const [])
            if (id is String) id,
        ],
        verdict: _str(m, 'verdict'),
      ),
  ];

  /// The card being failed.
  final String card;

  /// The concept it asks about.
  final String concept;

  /// How many times it has been forgotten.
  final int lapses;

  /// The prerequisites this reader does not hold. **Named, never counted** —
  /// a number here would be the app knowing what is wrong and not saying.
  final List<String> missing;

  /// `missing_foundation`, `needs_repetition` or `not_struggling`.
  final String verdict;

  /// Whether something underneath is missing.
  ///
  /// The only verdict a surface acts on differently, because it is the only one
  /// with somewhere to send the reader.
  bool get isMissingFoundation => verdict == 'missing_foundation';
}

/// One exam, and where this reader stands with it.
class ExamStanding {
  const ExamStanding({
    required this.id,
    required this.concepts,
    required this.chosen,
    required this.shares,
  });

  static List<ExamStanding> parseAll(String json) => [
    for (final Map<String, dynamic> m in _rows(json))
      ExamStanding(
        id: _str(m, 'id'),
        concepts: _int(m, 'concepts'),
        chosen: (m['chosen'] as bool?) ?? false,
        shares: _int(m, 'shares'),
      ),
  ];

  /// `gmat`, `gre`, `cat`.
  final String id;

  /// How many concepts this exam examines.
  final int concepts;

  /// Whether the reader has chosen it.
  final bool chosen;

  /// How many concepts it shares with what is already chosen.
  ///
  /// The number that makes ADR-0003 visible to a reader: a second exam is not a
  /// second syllabus, it is an overlay, and this says by how much.
  final int shares;
}

/// One card, ready to be asked.
class DueCard {
  const DueCard({
    required this.card,
    required this.concept,
    required this.prompt,
    required this.answer,
    required this.recall,
    required this.lapses,
    required this.isNew,
    required this.schedule,
    this.fromNote,
  });

  static List<DueCard> parseAll(String json) => [
    for (final Map<String, dynamic> m in _rows(json))
      DueCard(
        card: _str(m, 'card'),
        concept: _str(m, 'concept'),
        prompt: _str(m, 'prompt'),
        answer: _str(m, 'answer'),
        recall: _real(m, 'recall'),
        lapses: _int(m, 'lapses'),
        isNew: (m['is_new'] as bool?) ?? false,
        fromNote: FromNote.parse(m['from_note']),
        schedule: [
          for (final Object? s in (m['schedule'] as List?) ?? const [])
            if (s is Map<String, dynamic>)
              GradeOutcome(
                grade: _int(s, 'grade'),
                intervalDays: _real(s, 'intervalDays'),
                stability: _real(s, 'stability'),
              ),
        ],
      ),
  ];

  /// The card id, and what a review op names.
  final String card;

  /// Which concept it belongs to.
  final String concept;

  /// The question.
  final String prompt;

  /// The answer.
  final String answer;

  /// Probability of recall now.
  final double recall;

  /// How many times it has been forgotten.
  final int lapses;

  /// Whether it has never been reviewed.
  final bool isNew;

  /// What each grade would do to the schedule.
  final List<GradeOutcome> schedule;

  /// The note it was made from, or null (ADR-0117 §6).
  final FromNote? fromNote;
}

/// The note a card was made from: enough to name it and open it.
class FromNote {
  const FromNote({required this.note, this.title});

  /// Null for anything but an object with a note id - the core sends `null`
  /// for a card nobody made from a note.
  static FromNote? parse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final String note = _str(json, 'note');
    if (note.isEmpty) return null;
    final String? title = json['title'] as String?;
    return FromNote(
      note: note,
      title: title == null || title.trim().isEmpty ? null : title,
    );
  }

  /// The note's id, what the editor opens.
  final String note;

  /// What the reader called it, or null for a note never named.
  final String? title;
}

/// What one grade would do — the interval, not the temperature (ADR-0100 §2).
class GradeOutcome {
  const GradeOutcome({
    required this.grade,
    required this.intervalDays,
    required this.stability,
  });

  /// 1 again, 2 hard, 3 good, 4 easy.
  final int grade;

  /// When the card would come back, in days.
  final double intervalDays;

  /// The memory stability this grade would leave behind.
  final double stability;
}

/// The core's verdict on a concept, when a card here has earned one.
///
/// Parsed from the string, never an index — the same rule as [Heat]. An unknown
/// value, and the plain "not struggling", both become null: the concept sheet
/// says nothing rather than inventing a diagnosis, because a sentence about a
/// person the core did not word is exactly what this app refuses to compose.
enum Verdict {
  /// Something underneath is missing. Repeating the card will not work; the
  /// sheet points at the prerequisite instead.
  missingFoundation,

  /// The foundation is solid and it simply has not stuck yet. Keep going.
  needsRepetition;

  /// The word the core sends. `not_struggling` and anything unknown are null —
  /// only the two *actionable* verdicts are surfaced, so a quiet concept says
  /// nothing about the reader at all.
  static Verdict? parse(String? wire) => switch (wire) {
    'missing_foundation' => Verdict.missingFoundation,
    'needs_repetition' => Verdict.needsRepetition,
    _ => null,
  };
}

/// A prerequisite: a concept another is built on, carrying its own temperature.
class BuiltOn {
  const BuiltOn({required this.concept, required this.heat});

  /// The prerequisite's id.
  final String concept;

  /// How well the reader holds it — the same colour it has everywhere else.
  final Heat heat;
}

/// Which exam tests a concept, and how heavily.
class ExaminedBy {
  const ExaminedBy({required this.exam, required this.weight});

  /// `gmat`, `gre`, `cat`.
  final String exam;

  /// `core`, `common`, `occasional`.
  final String weight;
}

/// Everything one concept's sheet shows. From `brain_concept`.
///
/// **[recall] and [daysSinceSeen] are nullable, and null is not zero.** The core
/// sends null when no card here has ever been answered — there is nothing to
/// have forgotten, and a `0` decoded from a missing key would put "0% recall,
/// last seen today" on a concept the reader has never met. So both are `num?`
/// and [tested] is the one question the sheet asks before drawing a figure.
class ConceptView {
  const ConceptView({
    required this.concept,
    required this.heat,
    required this.recall,
    required this.daysSinceSeen,
    required this.unlocks,
    required this.cards,
    required this.due,
    required this.builtOn,
    required this.missing,
    required this.examinedBy,
    required this.verdict,
    required this.explanation,
    this.example,
    this.hook,
    this.diagram,
    this.questions = const <Question>[],
  });

  factory ConceptView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return ConceptView(
      concept: _str(m, 'concept'),
      heat: Heat.parse(m['state'] as String?),
      // Nullable on purpose — see the class doc. Never `_real`, which would
      // turn "never tested" into a confident zero.
      recall: (m['recall'] as num?)?.toDouble(),
      daysSinceSeen: (m['days_since_seen'] as num?)?.toInt(),
      unlocks: _int(m, 'unlocks'),
      cards: _int(m, 'cards'),
      due: _int(m, 'due'),
      builtOn: [
        for (final Object? row in (m['built_on'] as List?) ?? const [])
          if (row is Map<String, dynamic>)
            BuiltOn(
              concept: _str(row, 'concept'),
              heat: Heat.parse(row['state'] as String?),
            ),
      ],
      missing: _strings(m, 'missing'),
      examinedBy: [
        for (final Object? row in (m['examined_by'] as List?) ?? const [])
          if (row is Map<String, dynamic>)
            ExaminedBy(exam: _str(row, 'exam'), weight: _str(row, 'weight')),
      ],
      verdict: Verdict.parse(m['verdict'] as String?),
      // Null is the ordinary answer: most concepts in a syllabus of thousands
      // have no paragraph written about them yet. Absent and blank are the same
      // thing here because the loader refuses a blank one — see ADR-0034.
      explanation: (m['explanation'] as String?)?.trim(),
      example: switch (m['example']) {
        final String e when e.trim().isNotEmpty => e.trim(),
        _ => null,
      },
      hook: switch (m['hook']) {
        final String h when h.trim().isNotEmpty => h.trim(),
        _ => null,
      },
      diagram: switch (m['diagram']) {
        final Map<String, dynamic> d => Drawing.parse(d),
        _ => null,
      },
      questions: <Question>[
        for (final Object? q in (m['questions'] as List?) ?? const <Object?>[])
          if (q is Map<String, dynamic> &&
              q['card'] is String &&
              q['prompt'] is String &&
              q['answer'] is String)
            Question(
              card: q['card'] as String,
              prompt: q['prompt'] as String,
              answer: q['answer'] as String,
              mine: q['mine'] == true,
            ),
      ],
    );
  }

  /// A daily-life example of the idea, or null (ADR-0097).
  final String? example;

  /// One line to remember it by, or null (ADR-0097).
  final String? hook;

  /// Its diagram, laid out by the core, or null (ADR-0097).
  final Drawing? diagram;

  /// Questions to try on the page: the reader's first, at most six.
  final List<Question> questions;

  /// The concept id.
  final String concept;

  /// Its temperature.
  final Heat heat;

  /// Probability of recall now, or null if no card here was ever answered.
  final double? recall;

  /// Days since the last answer about it, or null if never tested.
  final int? daysSinceSeen;

  /// How many concepts downstream open up once this is held.
  final int unlocks;

  /// Cards testing it.
  final int cards;

  /// How many of those are due now.
  final int due;

  /// What it is built on, in the graph's stable order.
  final List<BuiltOn> builtOn;

  /// The subset of [builtOn] not warm enough to build on. Concept ids.
  final List<String> missing;

  /// Which exams test it, and how heavily.
  final List<ExaminedBy> examinedBy;

  /// The core's diagnosis, when a card here has earned an actionable one.
  final Verdict? verdict;

  /// What this idea *is*, in a paragraph, when the content bundle explains it.
  ///
  /// The one answer — ADR-0034. No surface holds prose of its own, so the
  /// curious pages, this sheet and anything built later all say the same thing
  /// about the same concept.
  final String? explanation;

  /// Whether any card here has ever been answered. Gates the recall and
  /// last-seen figures: null there means never met, not perfectly forgotten.
  bool get tested => recall != null;
}

/// One concept on the roadmap.
class RoadmapEntry {
  const RoadmapEntry({
    required this.concept,
    required this.heat,
    required this.unlocks,
    required this.blockedBy,
    required this.weight,
    this.paths = const <String>[],
  });

  /// Which followed paths need this step, as exam ids (ADR-0055). Changes what
  /// a step says, never where it sits.
  final List<String> paths;

  /// The concept id.
  final String concept;

  /// Its temperature.
  final Heat heat;

  /// How many concepts downstream depend on it. **The honest measure of what
  /// learning something buys you.**
  final int unlocks;

  /// What has to be learned first. Empty means ready.
  final List<String> blockedBy;

  /// `core`, `common`, or how the syllabus weights it.
  final String weight;
}

/// The roadmap: what to study, in order, with the reasons.
class RoadmapView {
  const RoadmapView({
    required this.slipping,
    required this.ready,
    required this.blocked,
    required this.mastery,
    required this.total,
    required this.exams,
    this.paths = const <PathStanding>[],
  });

  factory RoadmapView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    List<RoadmapEntry> entries(String key) => [
      for (final Object? row in (m[key] as List?) ?? const [])
        if (row is Map<String, dynamic>)
          RoadmapEntry(
            concept: _str(row, 'concept'),
            heat: Heat.parse(row['state'] as String?),
            unlocks: _int(row, 'unlocks'),
            blockedBy: _strings(row, 'blocked_by'),
            weight: _str(row, 'weight'),
            paths: _strings(row, 'paths'),
          ),
    ];
    return RoadmapView(
      slipping: entries('slipping'),
      ready: entries('ready'),
      blocked: entries('blocked'),
      mastery: _real(m, 'mastery'),
      total: _int(m, 'total'),
      exams: _strings(m, 'exams'),
      paths: <PathStanding>[
        for (final Object? row in (m['paths'] as List?) ?? const [])
          if (row is Map<String, dynamic>)
            PathStanding(
              exam: _str(row, 'exam'),
              total: _int(row, 'total'),
              lit: _int(row, 'lit'),
              held: _int(row, 'held'),
              due: _int(row, 'due'),
              daysIdle: (row['days_idle'] as num?)?.toInt(),
              goal: switch (row['goal_ms']) {
                final num ms => DateTime.fromMillisecondsSinceEpoch(ms.toInt()),
                _ => null,
              },
            ),
      ],
    );
  }

  /// Where the reader stands on each followed path — one track each on Path
  /// (ADR-0055). A path whose content has not arrived has no row.
  final List<PathStanding> paths;

  /// Known once, and going. Comes first because **the product leads with what
  /// is about to be lost**, never with a countdown.
  final List<RoadmapEntry> slipping;

  /// Nothing stands in the way of these.
  final List<RoadmapEntry> ready;

  /// These are waiting on something else.
  final List<RoadmapEntry> blocked;

  /// Fraction of the chosen exams held, 0..1.
  final double mastery;

  /// How many concepts the chosen exams examine.
  final int total;

  /// Which exams this is for.
  final List<String> exams;
}

/// One followed path's standing (ADR-0055).
class PathStanding {
  const PathStanding({
    required this.exam,
    required this.total,
    required this.lit,
    required this.held,
    required this.due,
    required this.daysIdle,
    required this.goal,
  });

  /// The exam id.
  final String exam;

  /// How many concepts it tests.
  final int total;

  /// How many of those have been touched at all.
  final int lit;

  /// How many are held.
  final int held;

  /// Cards due now in concepts it tests.
  final int due;

  /// Whole days since anything in it was reviewed; null when nothing has been.
  final int? daysIdle;

  /// The exam date named for this path, or null.
  final DateTime? goal;
}

/// One rung of the disclosure ladder, as the core holds it.
///
/// **The ladder is data, not control flow.** It decides only what to *volunteer*;
/// it gates nothing. Everything on it is reachable by a reader who goes looking,
/// and `enabled` is how they say so — nothing is held back as a reward.
///
/// Engine rules a surface must not work around: at most one offer at a time
/// (two arrivals in one sitting reads as a tutorial), offered once ever,
/// dismissed is forever, lowest rung wins, and **hidden is not absent**.
class LadderRung {
  const LadderRung({
    required this.feature,
    required this.position,
    required this.needs,
    required this.count,
    required this.met,
    required this.enabled,
    required this.handled,
  });

  static List<LadderRung> parseAll(String json) => [
    for (final Map<String, dynamic> m in _rows(json))
      LadderRung(
        feature: _str(m, 'feature'),
        position: _int(m, 'position'),
        needs: _str(m, 'needs'),
        count: _int(m, 'count'),
        met: (m['met'] as bool?) ?? false,
        enabled: (m['enabled'] as bool?) ?? false,
        handled: (m['handled'] as bool?) ?? false,
      ),
  ];

  /// `highlighting`, `map`, `review_queue`, and so on.
  final String feature;

  /// Where it sits on the ladder. Position 11 is deliberately absent.
  final int position;

  /// The trigger, as a name rather than a sentence — the core renders nothing.
  final String needs;

  /// The trigger's number.
  final int count;

  /// Whether the trigger has fired.
  final bool met;

  /// Whether the reader switched it on themselves.
  final bool enabled;

  /// Whether it has already been offered or dismissed.
  final bool handled;

  /// Whether this feature should be on screen at all.
  ///
  /// The one question a surface asks the ladder. A feature that has not arrived
  /// is **not in the widget tree** — never drawn locked, never greyed, never
  /// listed as something you cannot have.
  bool get arrived => met || enabled;
}

/// Concept id to title, as `brain_titles` sends it.
Map<String, String> parseTitles(String json) {
  final Map<String, dynamic> m = _obj(json);
  return {
    for (final MapEntry<String, dynamic> e in m.entries)
      if (e.value is String) e.key: e.value as String,
  };
}

/// When the reader said they mean to work.
///
/// **Not a streak.** This is a commitment they set and can change, which the
/// app can be measured against — never a counter it holds over them. `set` is
/// false when nothing has been chosen and these are only the defaults, and the
/// difference matters: an unset routine must not be drawn as though the reader
/// picked it.
class RoutineView {
  const RoutineView({
    required this.days,
    required this.hour,
    required this.minutes,
    required this.set,
  });

  factory RoutineView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return RoutineView(
      days: _strings(m, 'days'),
      hour: _int(m, 'hour'),
      minutes: _int(m, 'minutes'),
      set: (m['set'] as bool?) ?? false,
    );
  }

  /// `mon`..`sun`. Empty means never speak first.
  final List<String> days;

  /// Hour of day, 0-23, in the reader's own local time.
  final int hour;

  /// How long they can give it.
  final int minutes;

  /// Whether this was chosen, or is just the default.
  final bool set;
}

/// One concept named alongside another, with how warm it is for this reader.
class Lit {
  const Lit({required this.concept, required this.heat});

  static List<Lit> parseAll(Object? rows) => [
    for (final Object? row in (rows as List?) ?? const [])
      if (row is Map<String, dynamic>)
        Lit(
          concept: _str(row, 'concept'),
          heat: Heat.parse(row['state'] as String?),
        ),
  ];

  final String concept;
  final Heat heat;
}

/// A concept explained by its neighbours.
///
/// **Every list here is a list of doors.** Each entry is a concept with a
/// workings page of its own, which is what makes this the one screen in the app
/// you can fall into — and why the depth is real rather than decorative: none of
/// it is composed here, all of it is the graph.
class WorkingsView {
  const WorkingsView({
    required this.concept,
    required this.heat,
    required this.restsOn,
    required this.madeOf,
    required this.shownBy,
    required this.samePrinciples,
    required this.samePrinciplesTotal,
    required this.leadsTo,
    required this.gaps,
  });

  factory WorkingsView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return WorkingsView(
      concept: _str(m, 'concept'),
      heat: Heat.parse(m['state'] as String?),
      restsOn: Lit.parseAll(m['rests_on']),
      madeOf: Lit.parseAll(m['made_of']),
      shownBy: Lit.parseAll(m['shown_by']),
      samePrinciples: Lit.parseAll(m['same_principles']),
      samePrinciplesTotal: _int(m, 'same_principles_total'),
      leadsTo: Lit.parseAll(m['leads_to']),
      gaps: _strings(m, 'gaps'),
    );
  }

  final String concept;
  final Heat heat;

  /// The principles it stands on.
  final List<Lit> restsOn;

  /// The parts it is made from — the cutaway.
  final List<Lit> madeOf;

  /// What illustrates it.
  final List<Lit> shownBy;

  /// Other things on the same principles, most recognisable first.
  final List<Lit> samePrinciples;

  /// How many there were before the cap. Never smaller than the list.
  final int samePrinciplesTotal;

  /// What this is a prerequisite for. **The only section a root concept has**,
  /// and the reason its page is worth opening at all.
  final List<Lit> leadsTo;

  /// The principles under it this reader does not hold. Named on the page,
  /// never a gate on it.
  final List<String> gaps;

  bool get isEmpty =>
      restsOn.isEmpty &&
      madeOf.isEmpty &&
      shownBy.isEmpty &&
      samePrinciples.isEmpty &&
      leadsTo.isEmpty;
}

/// One saved thing, as a list needs it.
class Item {
  const Item({
    required this.id,
    required this.title,
    required this.url,
    required this.kind,
    required this.minutes,
    required this.highlights,
    required this.heat,
    this.remindAt,
  });

  static List<Item> parseAll(Object? rows) => [
    for (final Object? row in (rows as List?) ?? const [])
      if (row is Map<String, dynamic>)
        Item(
          id: _str(row, 'id'),
          title: _str(row, 'title'),
          url: _str(row, 'url'),
          kind: _str(row, 'kind'),
          // **Null is a real answer**: an image has no word count and never
          // will, so it reports no reading time rather than inventing one.
          minutes: (row['minutes'] as num?)?.toInt(),
          highlights: _int(row, 'highlights'),
          heat: Heat.parse(row['state'] as String?),
          remindAt: _instant(row['remind_at']),
        ),
  ];

  final String id;
  final String title;
  final String url;
  final String kind;
  final int? minutes;
  final int highlights;
  final Heat heat;

  /// When the reader asked to have this back, if they did (ADR-0066).
  final DateTime? remindAt;
}

/// What is waiting on the reader today, in the core's order (ADR-0068).
class ToDoView {
  const ToDoView({
    required this.said,
    required this.moreWaiting,
    required this.rows,
  });

  /// Nothing on the list, and nothing to say about that.
  static const ToDoView none = ToDoView(
    said: null,
    moreWaiting: 0,
    rows: <ToDoRow>[],
  );

  factory ToDoView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return ToDoView(
      said: m['said'] as String?,
      moreWaiting: _int(m, 'more_waiting'),
      rows: <ToDoRow>[
        for (final Object? row in (m['items'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>) ToDoRow.from(row),
      ],
    );
  }

  /// The whole list in one sentence. **Null when the list is empty**, and a
  /// surface then says nothing rather than announcing that there is nothing.
  final String? said;

  /// Saves that have waited a while beyond the ones named.
  final int moreWaiting;

  /// Every row, in the order the core put them.
  final List<ToDoRow> rows;

  /// The rows the reader asked to come back to, which Today names one by one.
  List<ToDoRow> get asked => <ToDoRow>[
    for (final ToDoRow row in rows)
      if (row.kind == 'asked') row,
  ];
}

/// One row of what is waiting.
class ToDoRow {
  const ToDoRow({
    required this.kind,
    required this.title,
    required this.said,
    required this.count,
    this.capture,
    this.task,
    this.url,
    this.concept,
    this.minutes,
    this.since,
  });

  factory ToDoRow.from(Map<String, dynamic> row) => ToDoRow(
    kind: _str(row, 'kind'),
    title: _str(row, 'title'),
    said: _str(row, 'said'),
    count: _int(row, 'count'),
    capture: row['capture'] as String?,
    task: row['task'] as String?,
    url: row['url'] as String?,
    concept: row['concept'] as String?,
    minutes: (row['minutes'] as num?)?.toInt(),
    since: _instant(row['since']),
  );

  /// `fading`, `asked`, `task`, `review` or `waiting`.
  final String kind;

  /// The first line, already worded.
  final String title;

  /// Why it is on the list, already worded.
  final String said;

  /// How many things the row stands for.
  final int count;

  /// The capture, for `asked` and `waiting`.
  final String? capture;

  /// Where that capture lives.
  final String? url;

  /// The concept closest to gone, for `fading`.
  final String? concept;

  /// Roughly how long, when known.
  final int? minutes;

  /// The reminder for `asked`, the deadline or planned time for `task`, the
  /// save for `waiting`.
  final DateTime? since;

  /// The task, for `task` (ADR-0103).
  final String? task;
}

/// Everything saved, by where it sits in the queue.
class LibraryView {
  const LibraryView({
    required this.inbox,
    required this.later,
    required this.archived,
    required this.inboxCount,
    required this.laterCount,
    required this.archivedCount,
  });

  factory LibraryView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return LibraryView(
      inbox: Item.parseAll(m['inbox']),
      later: Item.parseAll(m['later']),
      archived: Item.parseAll(m['archived']),
      // **The counts travel rather than being counted here.** A surface that
      // counts a list it was given is a second definition of the same number,
      // living where the core cannot see it. See I-9.
      inboxCount: _int(m, 'inbox_count'),
      laterCount: _int(m, 'later_count'),
      archivedCount: _int(m, 'archived_count'),
    );
  }

  final List<Item> inbox;
  final List<Item> later;
  final List<Item> archived;
  final int inboxCount;
  final int laterCount;
  final int archivedCount;

  bool get isEmpty => inboxCount == 0 && laterCount == 0 && archivedCount == 0;
}

/// A concept the core recognised, with the name it goes by.
class Touched {
  const Touched({required this.concept, required this.title});

  static List<Touched> parseAll(Object? rows) => [
    for (final Object? row in (rows as List?) ?? const [])
      if (row is Map<String, dynamic>)
        Touched(concept: _str(row, 'id'), title: _str(row, 'title')),
  ];

  final String concept;
  final String title;
}

/// A phrase that nearly named a concept.
///
/// **A suggestion, never a match** (ADR-0031). The reader said something close
/// to a name the lexicon knows; whether they meant it is theirs to say.
class NearMiss {
  const NearMiss({
    required this.said,
    required this.concept,
    required this.title,
    required this.why,
  });

  static List<NearMiss> parseAll(Object? rows) => [
    for (final Object? row in (rows as List?) ?? const [])
      if (row is Map<String, dynamic>)
        NearMiss(
          said: _str(row, 'said'),
          concept: _str(row, 'concept'),
          title: _str(row, 'title'),
          why: _str(row, 'why'),
        ),
  ];

  /// What the page actually said.
  final String said;
  final String concept;
  final String title;

  /// Why the core thinks they are close.
  final String why;
}

/// What the core made of a screenshot.
///
/// **None of this was decided on the surface.** The platform produced lines and
/// boxes; every judgement below — what it is about, what it touches, what is
/// missing, what was furniture — came back from `brain_read_shot`.
class ShotReading {
  const ShotReading({
    required this.sort,
    required this.note,
    required this.text,
    required this.paragraphs,
    required this.words,
    required this.furniture,
    required this.about,
    required this.touched,
    required this.temperature,
    required this.recall,
    required this.inScope,
    required this.missing,
    required this.suggestions,
  });

  factory ShotReading.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    final Object? about = m['about'];
    return ShotReading(
      sort: _str(m, 'sort'),
      note: _str(m, 'note'),
      text: _str(m, 'text'),
      paragraphs: _strings(m, 'paragraphs'),
      words: _int(m, 'words'),
      furniture: _strings(m, 'furniture'),
      about: about is Map<String, dynamic>
          ? Touched(concept: _str(about, 'id'), title: _str(about, 'title'))
          : null,
      touched: Touched.parseAll(m['touched']),
      temperature: m['temperature'] as String?,
      // **Null is a real answer.** No recall figure exists for a concept that
      // has never been tested, and inventing a zero would say the reader failed
      // something they were never asked.
      recall: (m['recall'] as num?)?.toDouble(),
      inScope: (m['in_scope'] as bool?) ?? false,
      missing: Touched.parseAll(m['missing']),
      suggestions: NearMiss.parseAll(m['suggestions']),
    );
  }

  /// `question`, `passage`, or `slight` when there was too little text to tell.
  final String sort;

  /// The core's own sentence about it.
  final String note;

  /// Everything readable, as paragraphs joined.
  final String text;
  final List<String> paragraphs;
  final int words;

  /// The lines that were the app's own chrome rather than the page.
  final List<String> furniture;

  /// What it is mainly about, when one concept dominates.
  final Touched? about;

  /// Every concept it mentions.
  final List<Touched> touched;

  /// How warm [about] already is for this reader.
  final String? temperature;

  /// Probability of recall for [about], when it has ever been tested.
  final double? recall;

  /// Whether [about] is in the chosen syllabus at all.
  final bool inScope;

  /// Prerequisites of [about] this reader does not hold. **Named, never a
  /// gate** — this is a page they are already looking at.
  final List<Touched> missing;

  /// Phrases that nearly named something.
  final List<NearMiss> suggestions;

  /// Whether the core found anything to say about it.
  bool get isBlank => touched.isEmpty && words == 0;
}

/// A promise, and what it came to. From `brain_kept`.
///
/// **The join nothing in this app used to make.** `RoutineSet` records what
/// somebody said they meant to do; the op log records what they did. This is
/// the two of them in one place.
///
/// [parse] answers `null` for the core's `null`, which means nobody ever made a
/// promise — and that absence must be drawn as an absence. "0 of 0" in front of
/// somebody who never said anything is an accusation.
class KeptView {
  const KeptView({
    required this.asked,
    required this.kept,
    required this.byDay,
    required this.never,
  });

  static KeptView? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    return KeptView(
      asked: _int(decoded, 'asked'),
      kept: _int(decoded, 'kept'),
      byDay: [
        for (final Object? row in (decoded['by_day'] as List?) ?? const [])
          if (row is Map<String, dynamic>)
            DayKept(
              day: _str(row, 'day'),
              asked: _int(row, 'asked'),
              kept: _int(row, 'kept'),
            ),
      ],
      never: _strings(decoded, 'never'),
    );
  }

  /// Occasions the routine asked for in the last four weeks that have already
  /// passed. Today is never among them.
  final int asked;

  /// How many of those they turned up for.
  final int kept;

  /// The same, split by weekday, in the order the routine names them.
  ///
  /// **The split is the feature.** A total alone is a scold; a total plus
  /// "never once on a Wednesday" is a fact with an obvious next move.
  final List<DayKept> byDay;

  /// Weekdays that came round at least three times and were never once kept —
  /// `mon`..`sun`. What the surface offers to *remove* from the routine.
  final List<String> never;

  /// Whether enough of the promise has come round to say anything at all. A
  /// routine set yesterday has no evidence yet, and saying nothing is right.
  bool get tested => asked > 0;
}

/// One weekday of a promise, and how it went.
class DayKept {
  const DayKept({required this.day, required this.asked, required this.kept});

  /// `mon`..`sun`, as the core names them.
  final String day;

  /// How many times it came round in the window, already past.
  final int asked;

  /// How many of those they turned up for.
  final int kept;
}

/// What the companion has to say, and what to do with the time. From
/// `brain_check_in`.
///
/// **The sentence is written by the core, never composed here.** Three surfaces
/// have to agree about what is worth noticing and how it is worded, and a
/// surface that assembles its own sentence is a surface that will eventually
/// tell somebody something the evidence does not support (ADR-0015).
///
/// [said] is null most of the time. A companion with nothing to say says
/// nothing — that is the design, not a gap.
class CheckIn {
  const CheckIn({
    required this.tone,
    required this.said,
    required this.notice,
    required this.plan,
  });

  static CheckIn parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return CheckIn(
      tone: _str(m, 'tone'),
      said: (m['said'] as String?)?.trim(),
      notice: m['notice'] as String?,
      plan: [
        for (final Object? row in (m['plan'] as List?) ?? const [])
          if (row is Map<String, dynamic>)
            PlanStep(
              kind: _str(row, 'kind'),
              said: _str(row, 'said'),
              minutes: (row['minutes'] as num?)?.toInt(),
              capture: row['capture'] as String?,
              url: row['url'] as String?,
              concept: row['concept'] as String?,
            ),
      ],
    );
  }

  /// `plain`, `warm` or `roast` — the reader's own choice, recorded, never
  /// inferred. Tone changes the wording and never which notice fires.
  final String tone;

  /// The observation, already in words, or null when there is nothing true to
  /// say.
  final String? said;

  /// Which observation it was, so the surface can record it as shown and the
  /// core will not repeat it.
  final String? notice;

  /// What to do with the time, best first.
  final List<PlanStep> plan;

  /// Whether there is anything at all worth drawing.
  bool get hasAnything => (said != null && said!.isNotEmpty) || plan.isNotEmpty;
}

/// One thing worth doing, sized to the time available.
class PlanStep {
  const PlanStep({
    required this.kind,
    required this.said,
    required this.minutes,
    required this.capture,
    required this.url,
    required this.concept,
  });

  /// `review`, `watch`, `read`, `look` or `wander`.
  final String kind;

  /// The offer, in the core's words.
  final String said;

  /// Roughly how long, when knowable.
  final int? minutes;

  /// The capture to open, for the three kinds that name one.
  final String? capture;

  /// Where it lives, resolved by the core so no surface has to join.
  final String? url;

  /// The concept to open, for `wander`.
  final String? concept;
}

/// What the exam looks like from here, assuming no further study. From
/// `brain_outlook`.
///
/// **Every number is a floor from the forgetting curve, not a forecast about
/// the person** (ADR-0029). [atRisk] is the one that matters: things already
/// held that will have decayed by exam day. It moves only when the reader
/// studies, which is exactly what makes it honest where a countdown is not — a
/// countdown grows more frightening every morning whether or not anything about
/// the reader changed, which is a streak wearing a different hat.
class Outlook {
  const Outlook({
    required this.hasDate,
    required this.day,
    required this.daysLeft,
    required this.holding,
    required this.atRisk,
    required this.cold,
    required this.untouched,
    required this.covered,
    this.curve = const <CurvePoint>[],
  });

  static Outlook? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    return Outlook(
      hasDate: decoded['has_date'] == true,
      day: switch (decoded['day_ms']) {
        final num ms => DateTime.fromMillisecondsSinceEpoch(ms.toInt()),
        _ => null,
      },
      daysLeft: (decoded['days_left'] as num?)?.toDouble() ?? 0,
      holding: _int(decoded, 'holding'),
      atRisk: _int(decoded, 'at_risk'),
      cold: _int(decoded, 'cold'),
      untouched: _int(decoded, 'untouched'),
      covered: (decoded['covered'] as num?)?.toDouble() ?? 0,
      curve: <CurvePoint>[
        for (final Object? point in (decoded['curve'] as List?) ?? const [])
          if (point is Map<String, dynamic>)
            CurvePoint(
              days: (point['days'] as num?)?.toDouble() ?? 0,
              holding: _int(point, 'holding'),
            ),
      ],
    );
  }

  /// Whether an exam date has been set at all. **Without one there is no
  /// outlook to draw** — the numbers are computed against a date, and a
  /// horizon nobody named is not a horizon.
  final bool hasDate;

  /// The day itself, so the reader can read back the date they gave.
  ///
  /// **A number nobody can check is a number nobody can correct.** "In 38 days"
  /// cannot be recognised as a typo; "12 October" can.
  final DateTime? day;

  /// Days until it. Context in a quiet label, never the headline.
  final double daysLeft;

  /// Concepts expected to still be held on the day.
  final int holding;

  /// Concepts held now that will have faded by then. **The honest headline**:
  /// hours already paid for, about to be lost, and the number falls when the
  /// reader studies rather than rising when the clock ticks.
  final int atRisk;

  /// Concepts already cold.
  final int cold;

  /// Concepts in scope never touched at all.
  final int untouched;

  /// Weighted fraction of the exam still held on the day, 0 to 1.
  final double covered;

  /// The fade line: what would still be held at evenly spaced days between
  /// now and the exam, with no more study (ADR-0054).
  ///
  /// **The core's, point for point.** The first point is everything held now
  /// and the last is [holding]; a surface that interpolated between those two
  /// would be drawing a curve the forgetting model never produced. Empty with
  /// no date ahead, and then nothing draws.
  final List<CurvePoint> curve;
}

/// One point on the fade line.
class CurvePoint {
  const CurvePoint({required this.days, required this.holding});

  /// Days from now.
  final double days;

  /// Concepts held now that would still be held then.
  final int holding;
}

// ---- notes: the second brain ----

/// One note, as a row.
///
/// **The half of this product that had no door.** `Notes` has been folded on
/// every op since it was written and `Session` had no accessor for it, so no
/// wire function could exist and no surface could show a note — see ADR-0048.
/// Every field here is the core's: the opening line is composed there, because
/// skipping a heading and stopping on a word boundary is a fact about markdown.
class NoteRow {
  const NoteRow({
    required this.id,
    required this.title,
    required this.opening,
    required this.words,
    required this.blocks,
    required this.links,
    required this.backlinks,
  });

  /// The note's id.
  final String id;

  /// What the reader named it, or null when they never did. **Null is not an
  /// empty string**: an untitled note is drawn by its opening line, which is
  /// the more useful thing anyway.
  final String? title;

  /// Its first line, plain, cut on a word boundary. Null for an empty note.
  final String? opening;

  /// How many words are in it.
  final int words;

  /// How many blocks it holds.
  final int blocks;

  /// The titles this note links to, whether or not they exist.
  final List<String> links;

  /// The notes that link here.
  final List<String> backlinks;

  /// What to put on a row.
  ///
  /// A title if there is one, the opening line if there is not, and the word
  /// *Untitled* only for a note with neither — which is a note somebody
  /// started and has not typed into yet.
  String get name => title ?? opening ?? 'Untitled';

  /// Whether it holds nothing at all.
  bool get isBlank => blocks == 0;

  static List<NoteRow> parseAll(String json) => _rows(json)
      .map(
        (Map<String, dynamic> m) => NoteRow(
          id: _str(m, 'note'),
          title: _maybe(m, 'title'),
          opening: _maybe(m, 'opening'),
          words: _int(m, 'words'),
          blocks: _int(m, 'blocks'),
          links: _strings(m, 'links'),
          backlinks: _strings(m, 'backlinks'),
        ),
      )
      .toList(growable: false);
}

/// One block of a note, as the log holds it.
///
/// Carried so a surface can anchor something to a paragraph. An editor works on
/// [NotePage.source] instead — the blocks are what the core stores, not what a
/// person edits.
class NoteBlock {
  const NoteBlock({
    required this.id,
    required this.parent,
    required this.order,
    required this.text,
  });

  /// Stable across edits to its neighbours (I-7).
  final String id;

  /// The block it sits under, or null at the top level.
  final String? parent;

  /// Its position among its siblings.
  final int order;

  /// Its markdown source, marker included.
  final String text;
}

/// A note named from somewhere else.
class NoteRef {
  const NoteRef({required this.id, required this.title, required this.opening});

  final String id;
  final String? title;

  /// Its first line, for the ordinary case of a note nobody named.
  final String? opening;

  /// What to call it.
  ///
  /// **Most notes are untitled**, so the opening line does most of the work
  /// here — a backlink is often the first place a note is named at all. The id
  /// is the last resort and only for a note that is genuinely blank; it is at
  /// least obviously a missing name, which `note-01M1TQRY…` on a row is not.
  String get name => title ?? opening ?? id;
}

/// One box in an opened note (ADR-0110).
class NoteBox {
  const NoteBox({required this.block, required this.done, required this.text});

  /// The block a tick rewrites, in the one character inside the box.
  final String block;

  /// Whether it is ticked.
  final bool done;

  /// Its words, plain.
  final String text;
}

/// How a line of a glimpse looks: the core's three words for it.
enum GlimpseLook { heading, box, line }

/// One line of a note as its glimpse shows it (ADR-0110).
class Glimpse {
  const Glimpse({required this.look, required this.done, required this.text});

  final GlimpseLook look;

  /// Whether a box is ticked. False for anything that is not a box.
  final bool done;

  /// Its plain words, already cut on a word by the core.
  final String text;
}

/// One note on a shelf, on Today or in the grid (ADR-0110). **Not a card**:
/// a card is asked in review (`docs/glossary.md`).
class ShelfNote {
  const ShelfNote({
    required this.id,
    required this.title,
    required this.glimpse,
    required this.more,
    required this.pinned,
    required this.labels,
    required this.boxes,
    required this.boxesDone,
  });

  final String id;

  /// What the reader named it, or null. An untitled note is drawn by its glimpse.
  final String? title;

  /// The first few lines, boxes kept as boxes.
  final List<Glimpse> glimpse;

  /// Whether the note holds more than [glimpse] shows.
  final bool more;

  final bool pinned;

  /// Its `#tags` - its labels, in this app's words.
  final List<String> labels;

  /// How many boxes it holds, and how many are ticked. **Two counts, never a
  /// percentage**: a list is not graded.
  final int boxes;
  final int boxesDone;
}

/// One label on a shelf, and how many of its notes carry it.
class NoteLabel {
  const NoteLabel({required this.label, required this.notes});

  final String label;
  final int notes;
}

/// What `note_shelf` answers: one shelf of notes (ADR-0110).
class NoteShelf {
  const NoteShelf({
    required this.notes,
    required this.total,
    required this.labels,
    required this.archived,
  });

  static const NoteShelf none = NoteShelf(
    notes: <ShelfNote>[],
    total: 0,
    labels: <NoteLabel>[],
    archived: 0,
  );

  /// The notes asked for, in the core's order: pinned first, then newest work.
  final List<ShelfNote> notes;

  /// How many notes the shelf holds before the limit.
  final int total;

  /// The shelf's labels, alphabetical, each with its count.
  final List<NoteLabel> labels;

  /// How many notes are put away, so the grid offers its archive only when
  /// there is one.
  final int archived;

  static NoteShelf parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    return NoteShelf(
      notes: ((decoded['notes'] as List?) ?? const <Object?>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> m) => ShelfNote(
              id: _str(m, 'note'),
              title: _maybe(m, 'title'),
              glimpse: ((m['glimpse'] as List?) ?? const <Object?>[])
                  .whereType<Map<String, dynamic>>()
                  .map(
                    (Map<String, dynamic> g) => Glimpse(
                      look: switch (_str(g, 'look')) {
                        'heading' => GlimpseLook.heading,
                        'box' => GlimpseLook.box,
                        _ => GlimpseLook.line,
                      },
                      done: (g['done'] as bool?) ?? false,
                      text: _str(g, 'text'),
                    ),
                  )
                  .toList(growable: false),
              more: (m['more'] as bool?) ?? false,
              pinned: (m['pinned'] as bool?) ?? false,
              labels: _strings(m, 'labels'),
              boxes: _int(m, 'boxes'),
              boxesDone: _int(m, 'boxes_done'),
            ),
          )
          .toList(growable: false),
      total: _int(decoded, 'total'),
      labels: ((decoded['labels'] as List?) ?? const <Object?>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> m) =>
                NoteLabel(label: _str(m, 'label'), notes: _int(m, 'notes')),
          )
          .toList(growable: false),
      archived: _int(decoded, 'archived'),
    );
  }
}

/// A time a found date could be a reminder at, worded by the core.
class DateReminder {
  const DateReminder({required this.label, required this.at});

  /// `An hour before`, `That morning`.
  final String label;
  final DateTime at;
}

/// A date the core found in a note (ADR-0111): when, perhaps where, what it
/// is, and everything a calendar entry and a reminder need.
///
/// **Read from the note's words every time, never stored.** The only thing a
/// reader can write about one is that it is not to be offered, and that is
/// known by [note], [block] and [said] together.
class FoundDate {
  const FoundDate({
    required this.note,
    required this.noteTitle,
    required this.block,
    required this.said,
    required this.title,
    required this.line,
    required this.start,
    required this.due,
    required this.begins,
    required this.ends,
    required this.days,
    required this.allDay,
    required this.deadline,
    required this.place,
    required this.about,
    required this.remind,
    required this.reminded,
  });

  final String note;
  final String? noteTitle;
  final String block;

  /// The words that said it, exactly as written: `Fri 23 Oct, 6 pm`.
  final String said;

  /// What it is: `GMAT info session`.
  final String title;

  /// The whole line it was found in.
  final String line;

  /// When it begins: the time said, or the start of its first day.
  final DateTime start;

  /// What a task made from it is due by: the time said, or the last minute
  /// of its last day. A deadline's due is this, never [start], which is
  /// midnight at the start of a day with no time.
  final DateTime due;

  /// Where a calendar entry for it begins and ends.
  final DateTime begins;
  final DateTime ends;

  /// How many days it spans.
  final int days;

  /// Whether only a day was said.
  final bool allDay;

  /// Whether it is a deadline rather than a thing that happens.
  final bool deadline;

  final String? place;

  /// The calendar entry's description, worded by the core.
  final String about;

  /// When it could be a reminder, latest first; only times still ahead.
  final List<DateReminder> remind;

  /// When an open reminder made from it is planned, if one is.
  final DateTime? reminded;
}

/// The dates still ahead in the reader's notes, soonest first.
/// One thing in a page the reader handed over that they may act on
/// (ADR-0151): a link, a phone number, an email, an amount, a reference
/// number or an address. [said] is what a row shows; [value] is what an
/// action uses - the address to open, the number to dial, the text to copy.
class Fact {
  const Fact({
    required this.kind,
    required this.said,
    required this.value,
    this.label,
    this.minor,
    this.currency,
  });

  /// `link`, `phone`, `email`, `amount`, `reference` or `address`.
  final String kind;
  final String said;
  final String value;

  /// A link's kind (`form`, `meeting`, `document`, `video`, `page`) or a
  /// reference's name (`Roll number`).
  final String? label;

  /// An amount in its currency's hundredths.
  final int? minor;
  final String? currency;
}

/// Everything the core found in a page the reader handed over (ADR-0151).
class Facts {
  const Facts({
    required this.title,
    required this.dates,
    required this.facts,
    required this.withheld,
  });

  static const Facts none = Facts(
    title: null,
    dates: <FoundDate>[],
    facts: <Fact>[],
    withheld: 0,
  );

  /// A title proposed from the page.
  final String? title;

  /// Dates and deadlines, in the notes' own shape.
  final List<FoundDate> dates;
  final List<Fact> facts;

  /// One-time codes and card numbers that were left out.
  final int withheld;

  bool get isEmpty => dates.isEmpty && facts.isEmpty && withheld == 0;

  static Facts parse(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      return none;
    }
    if (decoded is! Map<String, dynamic>) return none;
    return Facts(
      title: _maybe(decoded, 'title'),
      dates: FoundDates.parse(json).dates,
      facts: <Fact>[
        for (final Object? row
            in (decoded['facts'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>)
            Fact(
              kind: _str(row, 'kind'),
              said: _str(row, 'said'),
              value: _str(row, 'value'),
              label: _maybe(row, 'label'),
              minor: (row['minor'] as num?)?.toInt(),
              currency: _maybe(row, 'currency'),
            ),
      ],
      withheld: (decoded['withheld'] as num?)?.toInt() ?? 0,
    );
  }
}

class FoundDates {
  const FoundDates({required this.dates, required this.total});

  static const FoundDates none = FoundDates(dates: <FoundDate>[], total: 0);

  final List<FoundDate> dates;

  /// How many there are before the limit.
  final int total;

  static FoundDates parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    final DateTime epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return FoundDates(
      dates: ((decoded['dates'] as List?) ?? const <Object?>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> m) => FoundDate(
              note: _str(m, 'note'),
              noteTitle: _maybe(m, 'note_title'),
              block: _str(m, 'block'),
              said: _str(m, 'said'),
              title: _str(m, 'title'),
              line: _str(m, 'line'),
              start: _instant(m['start_ms']) ?? epoch,
              due: _instant(m['due_ms']) ?? _instant(m['start_ms']) ?? epoch,
              begins: _instant(m['begins_ms']) ?? epoch,
              ends: _instant(m['end_ms']) ?? epoch,
              days: math.max(1, _int(m, 'days')),
              allDay: m['all_day'] == true,
              deadline: m['deadline'] == true,
              place: _maybe(m, 'place'),
              about: _str(m, 'about'),
              remind: ((m['remind'] as List?) ?? const <Object?>[])
                  .whereType<Map<String, dynamic>>()
                  .map(
                    (Map<String, dynamic> r) => DateReminder(
                      label: _str(r, 'label'),
                      at: _instant(r['at_ms']) ?? epoch,
                    ),
                  )
                  .toList(growable: false),
              reminded: _instant(m['reminded_ms']),
            ),
          )
          .toList(growable: false),
      total: _int(decoded, 'total'),
    );
  }
}

/// One note, opened.
class NotePage {
  const NotePage({
    required this.id,
    required this.title,
    required this.source,
    required this.words,
    required this.blocks,
    required this.links,
    required this.tags,
    required this.backlinks,
    this.pinned = false,
    this.archived = false,
    this.boxes = const <NoteBox>[],
  });

  /// The note's id.
  final String id;

  /// What the reader named it, or null.
  final String? title;

  /// Whether it is kept at the top of the shelf (ADR-0110).
  final bool pinned;

  /// Whether it was put away (ADR-0110). Its cards stay due either way.
  final bool archived;

  /// Its boxes, in reading order, each with the block a tick rewrites. **The
  /// core found them**: this screen never reads the markdown for a `[ ]`.
  final List<NoteBox> boxes;

  /// **The whole note as markdown — what an editor loads and saves.**
  ///
  /// Composed by the core from the blocks, and it is a fixpoint: saving this
  /// back unchanged writes no ops at all. That is not a nicety. Without it,
  /// every reload of every note would produce an edit that looks exactly like
  /// one the reader made.
  final String source;

  /// How many words are in it.
  final int words;

  /// Its blocks, in reading order.
  final List<NoteBlock> blocks;

  /// The titles it links to, whether or not they exist.
  final List<String> links;

  /// Every `#tag` in it.
  final List<String> tags;

  /// The notes that link here. **Obsidian's headline feature**, and it was
  /// already built: writing `[[Bayes]]` in one note shows up on Bayes without
  /// anybody editing Bayes.
  final List<NoteRef> backlinks;

  /// What to call it on a heading.
  String get name => title ?? 'Untitled';

  /// **Null for a note that does not exist**, which is a real answer rather
  /// than a failure — a surface that opened a removed note draws an absence.
  static NotePage? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    return NotePage(
      id: _str(decoded, 'note'),
      title: _maybe(decoded, 'title'),
      source: _str(decoded, 'source'),
      words: _int(decoded, 'words'),
      blocks: ((decoded['blocks'] as List?) ?? const <Object?>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> m) => NoteBlock(
              id: _str(m, 'block'),
              parent: _maybe(m, 'parent'),
              order: _int(m, 'order'),
              text: _str(m, 'text'),
            ),
          )
          .toList(growable: false),
      links: _strings(decoded, 'links'),
      tags: _strings(decoded, 'tags'),
      pinned: (decoded['pinned'] as bool?) ?? false,
      archived: (decoded['archived'] as bool?) ?? false,
      boxes: ((decoded['boxes'] as List?) ?? const <Object?>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> m) => NoteBox(
              block: _str(m, 'block'),
              done: (m['done'] as bool?) ?? false,
              text: _str(m, 'text'),
            ),
          )
          .toList(growable: false),
      backlinks: ((decoded['backlinks'] as List?) ?? const <Object?>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> m) => NoteRef(
              id: _str(m, 'note'),
              title: _maybe(m, 'title'),
              opening: _maybe(m, 'opening'),
            ),
          )
          .toList(growable: false),
    );
  }
}

/// Titles that are linked to and have not been written.
List<String> parseWanted(String json) =>
    ((jsonDecode(json) as List?) ?? const <Object?>[])
        .whereType<String>()
        .toList(growable: false);

/// What a partial transcript named. From `brain_heard`.
///
/// **[fresh] is what to animate.** A surface wants to show a concept *arriving*
/// while somebody is still speaking, not redraw a list, so the core reports
/// what is new rather than making the screen diff two lists and get it wrong.
class Heard {
  const Heard({required this.named, required this.fresh});

  /// Every concept named so far, in the order first said.
  final List<Touched> named;

  /// Those named for the first time by this instalment.
  final List<Touched> fresh;

  static Heard parse(String json) {
    final Map<String, dynamic> decoded = _obj(json);
    return Heard(
      named: Touched.parseAll(decoded['named']),
      fresh: Touched.parseAll(decoded['fresh']),
    );
  }
}

/// A polished transcript, which the core sends as a JSON string.
String parsePolished(String json) => (jsonDecode(json) as String?) ?? '';

// ---- What the reader adds (ADR-0090) ----

/// One save that speaks of a concept.
class SavedSource {
  const SavedSource({
    required this.capture,
    required this.title,
    required this.url,
    required this.kind,
  });

  final String capture;
  final String title;
  final String url;
  final String kind;

  /// What to call it on a row: its title, or its address when it has none.
  String get name => title.isEmpty ? url : title;
}

/// One note that speaks of a concept.
class WrittenSource {
  const WrittenSource({required this.note, this.title, this.opening});

  final String note;
  final String? title;
  final String? opening;

  /// Title, then opening line, then *Untitled* — the rule [NoteRow] follows.
  String get name => title ?? opening ?? 'Untitled';
}

/// Everything the reader kept or wrote that speaks of one concept.
class SourcesView {
  const SourcesView({required this.saved, required this.notes});

  static const SourcesView none = SourcesView(
    saved: <SavedSource>[],
    notes: <WrittenSource>[],
  );

  factory SourcesView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return SourcesView(
      saved: <SavedSource>[
        for (final Object? row in (m['saved'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>)
            SavedSource(
              capture: _str(row, 'capture'),
              title: _str(row, 'title'),
              url: _str(row, 'url'),
              kind: _str(row, 'kind'),
            ),
      ],
      notes: <WrittenSource>[
        for (final Object? row in (m['notes'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>)
            WrittenSource(
              note: _str(row, 'note'),
              title: _maybe(row, 'title'),
              opening: _maybe(row, 'opening'),
            ),
      ],
    );
  }

  final List<SavedSource> saved;
  final List<WrittenSource> notes;

  bool get isEmpty => saved.isEmpty && notes.isEmpty;
}

/// How much of the reader's own material stands behind one concept.
class SourceCount {
  const SourceCount({required this.saved, required this.notes});

  final int saved;
  final int notes;

  int get total => saved + notes;
}

/// Concept id to what stands behind it. Concepts with nothing are absent.
Map<String, SourceCount> parseSourceCounts(String json) =>
    <String, SourceCount>{
      for (final MapEntry<String, dynamic> e in _obj(json).entries)
        if (e.value is Map<String, dynamic>)
          e.key: SourceCount(
            saved: _int(e.value as Map<String, dynamic>, 'saved'),
            notes: _int(e.value as Map<String, dynamic>, 'notes'),
          ),
    };

/// A concept the reader named for themselves.
class OwnConcept {
  const OwnConcept({
    required this.concept,
    required this.title,
    required this.cards,
    required this.heat,
  });

  static List<OwnConcept> parseAll(String json) => <OwnConcept>[
    for (final Map<String, dynamic> row in _rows(json))
      OwnConcept(
        concept: _str(row, 'concept'),
        title: _str(row, 'title'),
        cards: _int(row, 'cards'),
        heat: Heat.parse(row['state'] as String?),
      ),
  ];

  final String concept;
  final String title;
  final int cards;
  final Heat heat;
}

/// A concept a note names, with its title.
class NamedConcept {
  const NamedConcept({required this.concept, required this.title});

  static List<NamedConcept> parseAll(String json) => <NamedConcept>[
    for (final Map<String, dynamic> row in _rows(json))
      NamedConcept(concept: _str(row, 'concept'), title: _str(row, 'title')),
  ];

  final String concept;
  final String title;
}

/// Whether a concept is one the reader named, rather than one content ships.
///
/// The prefix is the core's (`OWN_CONCEPTS`); this only reads it, for drawing.
bool isOwnConcept(String conceptId) => conceptId.startsWith('yours/');

// ---- The scene on Today (ADR-0094) ----

/// The reader's study as a landscape, composed by the core (`brain_scene`).
///
/// **Composed there, drawn here.** Which elements appear, where, and in what
/// state is the core's answer; the surface only owns how a mountain, a tree or
/// a lantern looks. So nothing below decides anything - it reads.
class SceneView {
  const SceneView({
    this.season,
    this.peaks = const <ScenePeak>[],
    this.trees = const <SceneTree>[],
    this.mist = 0,
    this.lanterns = 0,
    this.work = const SceneWork(),
    this.light = SceneLight.noon,
    this.due = 0,
    this.clouds = 0,
  });

  /// Nothing to draw: no path yet, or a core older than the scene.
  static const SceneView empty = SceneView();

  /// Reads the core's answer. **Anything malformed is the empty scene**, never
  /// a thrown cast: a picture at the top of Today is not worth a grey screen.
  factory SceneView.parse(String json) {
    final Object? d = jsonDecode(json);
    if (d is! Map<String, dynamic>) return SceneView.empty;
    double unit(Object? v) => v is num ? v.toDouble().clamp(0.0, 1.0) : 0;
    // Checked, never cast: `as String` on a number is a thrown cast.
    String text(Object? v) => v is String ? v : '';
    int whole(Object? v) => v is num ? v.toInt() : 0;
    final Object? work = d['work'];
    final Object? light = d['light'];
    return SceneView(
      season: switch (d['season']) {
        final String s when s.isNotEmpty => s,
        _ => null,
      },
      peaks: <ScenePeak>[
        for (final Object? p in (d['peaks'] as List?) ?? const <Object?>[])
          if (p is Map<String, dynamic>)
            ScenePeak(
              exam: text(p['exam']),
              x: unit(p['x']),
              height: unit(p['height']),
              recall: unit(p['recall']),
              form: whole(p['form']).clamp(0, 2),
            ),
      ],
      trees: <SceneTree>[
        for (final Object? t in (d['trees'] as List?) ?? const <Object?>[])
          if (t is Map<String, dynamic>)
            SceneTree(
              concept: text(t['concept']),
              x: unit(t['x']),
              depth: unit(t['depth']),
              stage: Heat.parse(switch (t['stage']) {
                final String stage => stage,
                _ => null,
              }),
              // Null is a partner's shape with no warmth shared (ADR-0096):
              // no temperature travelled, so none may be drawn.
              known: t['stage'] is String,
            ),
      ],
      mist: unit(d['mist']),
      lanterns: whole(d['lanterns']).clamp(0, 5),
      work: work is Map<String, dynamic>
          ? SceneWork(
              answered: whole(work['answered']),
              written: whole(work['written']),
              saved: whole(work['saved']),
            )
          : const SceneWork(),
      light: light is Map<String, dynamic>
          ? SceneLight(
              phase: SkyPhase.parse(light['phase']),
              sun: switch (light['sun']) {
                final num v => v.toDouble().clamp(-90.0, 90.0),
                _ => SceneLight.noon.sun,
              },
              across: switch (light['across']) {
                final num v => v.toDouble().clamp(0.0, 1.0),
                _ => 0.5,
              },
              hour: switch (light['hour']) {
                final num v => v.toDouble().clamp(0.0, 24.0),
                _ => 12,
              },
            )
          : SceneLight.noon,
      due: math.max(0, whole(d['due'])),
      clouds: whole(d['clouds']).clamp(0, 6),
    );
  }

  /// `spring`, `summer`, `autumn` or `winter`, or null outside the table.
  final String? season;

  /// One per followed path, at most three.
  final List<ScenePeak> peaks;

  /// One per concept on the paths, farthest first - the order they are drawn.
  final List<SceneTree> trees;

  /// 0..1: what was learned and is slipping, over what was learned.
  final double mist;

  /// 0..5 lanterns lit for today's work. Only lit ones exist.
  final int lanterns;

  /// What lit them.
  final SceneWork work;

  /// The hour's light: the reader's clock and the time of year (ADR-0095).
  final SceneLight light;

  /// Cards due now - the review button's own count.
  final int due;

  /// 0..6 clouds, a cloud per five due. None is a clear sky.
  final int clouds;

  /// Whether there is a landscape to draw at all.
  bool get isEmpty => peaks.isEmpty && trees.isEmpty;

  /// The same land in another light, with the facts that belong to one
  /// moment - today's lanterns, what is due now - left out.
  ///
  /// For a picture kept after the app closes (the home-screen widget,
  /// ADR-0095): a saved picture cannot know the hour it is looked at, and
  /// yesterday's lanterns or this morning's clouds would be a claim about a
  /// day that has moved on. The trees and the mountains change slowly enough
  /// to keep.
  SceneView still(SceneLight light) => SceneView(
    season: season,
    peaks: peaks,
    trees: trees,
    mist: mist,
    light: light,
  );
}

/// A mountain: one followed path.
class ScenePeak {
  const ScenePeak({
    required this.exam,
    required this.x,
    required this.height,
    required this.recall,
    required this.form,
  });

  final String exam;

  /// Where its summit stands across the scene, 0..1.
  final double x;

  /// 0..1 of the tallest a peak may be: the path's size.
  final double height;

  /// How much of the path could be recalled now: its ink.
  final double recall;

  /// 0 a cone, 1 twin summits, 2 a long ridge.
  final int form;
}

/// A tree: one concept on a followed path, at its temperature.
class SceneTree {
  const SceneTree({
    required this.concept,
    required this.x,
    required this.depth,
    required this.stage,
    this.known = true,
  });

  final String concept;

  /// Across, 0..1 - the star's own `x`, so a tree grows where its star was.
  final double x;

  /// Into the scene, 0 (far) to 1 (near).
  final double depth;

  /// Its temperature: seed, sapling, young pine, full pine, or bare.
  final Heat stage;

  /// Whether [stage] is a fact. Always for the reader's own trees; never for a
  /// partner who shares their shape and not its warmth, whose trees are drawn
  /// in ink with no colour at all.
  final bool known;
}

/// Who is in the reader's party and how much of their graph the party may
/// see, from the log (ADR-0100 §7, ADR-0096). Names are what this reader calls
/// them. Alphabetical, as the core answers, and never re-sorted here.
class PartyView {
  const PartyView({
    this.partners = const <({String id, String name})>[],
    this.grain = 'nothing',
  });

  static const PartyView none = PartyView();

  factory PartyView.parse(String json) {
    final Object? d = jsonDecode(json);
    if (d is! Map<String, dynamic>) return none;
    return PartyView(
      partners: <({String id, String name})>[
        for (final Object? p in (d['partners'] as List?) ?? const <Object?>[])
          if (p is Map<String, dynamic> &&
              p['id'] is String &&
              p['name'] is String)
            (id: p['id'] as String, name: p['name'] as String),
      ],
      grain: switch (d['grain']) {
        final String g when g == 'shape' || g == 'warmth' => g,
        _ => 'nothing',
      },
    );
  }

  final List<({String id, String name})> partners;

  /// `nothing`, `shape` or `warmth`.
  final String grain;

  bool get isEmpty => partners.isEmpty;
}

/// A question to try on a concept's page (ADR-0097).
class Question {
  const Question({
    required this.card,
    required this.prompt,
    required this.answer,
    required this.mine,
  });

  final String card;
  final String prompt;
  final String answer;

  /// Whether the reader wrote it.
  final bool mine;
}

/// A concept's diagram, as the core laid it out (ADR-0097): boxes with their
/// centres from 0 to 1 each way, the arrows between them, or a table.
class Drawing {
  const Drawing({
    required this.kind,
    required this.caption,
    required this.boxes,
    required this.arrows,
    required this.layers,
    required this.widest,
    required this.columns,
    required this.rows,
  });

  /// Anything malformed is no figure at all, never a thrown cast.
  static Drawing? parse(Map<String, dynamic> d) {
    final String? kind = switch (d['kind']) {
      final String k
          when <String>{'flow', 'cycle', 'tree', 'compare'}.contains(k) =>
        k,
      _ => null,
    };
    if (kind == null) return null;
    double unit(Object? v) => v is num ? v.toDouble().clamp(0.0, 1.0) : 0.5;
    // Checked, never cast: a list where a list should be, or nothing.
    List<Object?> list(Object? v) => v is List ? v : const <Object?>[];
    List<String> strings(Object? v) => <String>[
      for (final Object? s in list(v))
        if (s is String) s,
    ];
    final List<DrawingBox> boxes = <DrawingBox>[
      for (final Object? n in list(d['nodes']))
        if (n is Map<String, dynamic> &&
            n['id'] is String &&
            n['label'] is String)
          DrawingBox(
            id: n['id'] as String,
            label: n['label'] as String,
            x: unit(n['x']),
            y: unit(n['y']),
          ),
    ];
    final List<DrawingArrow> arrows = <DrawingArrow>[
      for (final Object? e in list(d['edges']))
        if (e is Map<String, dynamic> &&
            e['from'] is String &&
            e['to'] is String)
          DrawingArrow(
            from: e['from'] as String,
            to: e['to'] as String,
            label: e['label'] is String ? e['label'] as String : null,
          ),
    ];
    final List<List<String>> rows = <List<String>>[
      for (final Object? r in list(d['rows']))
        if (r is List) strings(r),
    ];
    if (kind == 'compare' ? rows.isEmpty : boxes.isEmpty) return null;
    return Drawing(
      kind: kind,
      caption: d['caption'] is String ? d['caption'] as String : null,
      boxes: boxes,
      arrows: arrows,
      layers: d['layers'] is num
          ? (d['layers'] as num).toInt().clamp(1, 12)
          : 1,
      widest: d['widest'] is num
          ? (d['widest'] as num).toInt().clamp(1, 12)
          : 1,
      columns: strings(d['columns']),
      rows: rows,
    );
  }

  /// `flow`, `cycle`, `tree` or `compare`.
  final String kind;
  final String? caption;
  final List<DrawingBox> boxes;
  final List<DrawingArrow> arrows;

  /// Rows of boxes, and the most in one: how to size it.
  final int layers;
  final int widest;

  /// A table's headings and rows (`compare`).
  final List<String> columns;
  final List<List<String>> rows;
}

/// A box in a figure.
class DrawingBox {
  const DrawingBox({
    required this.id,
    required this.label,
    required this.x,
    required this.y,
  });

  final String id;
  final String label;
  final double x;
  final double y;
}

/// An arrow in a figure.
class DrawingArrow {
  const DrawingArrow({required this.from, required this.to, this.label});

  final String from;
  final String to;
  final String? label;
}

/// Which part of the day the scene's sky is in (ADR-0095).
enum SkyPhase {
  night('night'),
  dawn('dawn'),
  golden('golden'),
  day('day'),
  dusk('dusk');

  const SkyPhase(this.word);

  /// The core's word for it.
  final String word;

  /// The core's word, read; anything else is day, the neutral sky.
  static SkyPhase parse(Object? word) => SkyPhase.values.firstWhere(
    (SkyPhase p) => p.word == word,
    orElse: () => SkyPhase.day,
  );
}

/// The light over the scene: where the sun is on the reader's clock, at a
/// latitude the core chose for everybody - never the reader's (ADR-0095).
class SceneLight {
  const SceneLight({
    required this.phase,
    required this.sun,
    required this.across,
    required this.hour,
  });

  /// Noon at an equinox: what a scene without a clock is drawn in.
  static const SceneLight noon = SceneLight(
    phase: SkyPhase.day,
    sun: 60,
    across: 0.5,
    hour: 12,
  );

  /// Midnight at an equinox: a kept picture's night.
  static const SceneLight midnight = SceneLight(
    phase: SkyPhase.night,
    sun: -60,
    across: 1,
    hour: 0,
  );

  final SkyPhase phase;

  /// The sun's height in degrees; negative below the horizon.
  final double sun;

  /// 0 (east, left) to 1 (west, right).
  final double across;

  /// Local hours from midnight.
  final double hour;

  @override
  bool operator ==(Object other) =>
      other is SceneLight &&
      other.phase == phase &&
      other.sun == sun &&
      other.across == across &&
      other.hour == hour;

  @override
  int get hashCode => Object.hash(phase, sun, across, hour);
}

/// What the reader did today, local time.
class SceneWork {
  const SceneWork({this.answered = 0, this.written = 0, this.saved = 0});

  final int answered;
  final int written;
  final int saved;

  bool get isEmpty => answered == 0 && written == 0 && saved == 0;
}

// ---- the day, the tasks and the words (ADR-0103, ADR-0104) ----

/// The rest of today, as the core planned it.
///
/// **Every sentence and every time on it is the core's.** A screen draws the
/// blocks in the order sent and formats the instants; it never moves a block,
/// sizes one, or decides that a rest belongs somewhere.
class DayView {
  const DayView({
    required this.said,
    required this.quiet,
    required this.minutes,
    required this.blocks,
    required this.nudges,
    this.focus = false,
    this.wake = 7 * 60,
    this.bed = 23 * 60,
    this.canWait = const <Waiting>[],
    this.canWaitSaid,
    this.ruleSaid,
    this.saidFrom = const <SaidFrom>[],
    this.nextFrom = const <NextFrom>[],
    this.free = const <FreeStretch>[],
    this.workHours = const <WorkStretch>[],
    this.earlier = const <Earlier>[],
    this.dueSoon = const <DueSoon>[],
    this.getBackTo = const <GetBack>[],
    this.sections = const <DaySection>[],
  });

  /// Nothing planned and nothing to say — what a screen draws before the
  /// first reply, and in every test that does not set one.
  static const DayView none = DayView(
    said: null,
    quiet: false,
    minutes: 0,
    blocks: <DayBlock>[],
    nudges: <Nudge>[],
  );

  factory DayView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return DayView(
      said: _maybe(m, 'said'),
      quiet: m['quiet'] == true,
      focus: m['focus'] == true,
      minutes: _int(m, 'minutes'),
      wake: m['wake'] is num ? (m['wake'] as num).toInt() : 7 * 60,
      bed: m['bed'] is num ? (m['bed'] as num).toInt() : 23 * 60,
      blocks: <DayBlock>[
        for (final Object? row in (m['blocks'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>) DayBlock.from(row),
      ],
      nudges: <Nudge>[
        for (final Object? row in (m['nudges'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>) Nudge.from(row),
      ],
      canWait: <Waiting>[
        for (final Object? row in (m['can_wait'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> && _str(row, 'task').isNotEmpty)
            Waiting(
              task: _str(row, 'task'),
              title: _str(row, 'title'),
              why: _str(row, 'why'),
              back: _instant(row['back_ms']),
            ),
      ],
      canWaitSaid: _maybe(m, 'can_wait_said'),
      ruleSaid: _maybe(m, 'rule_said'),
      saidFrom: <SaidFrom>[
        for (final Object? row
            in (m['said_from'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> &&
              _instant(row['from_ms']) != null &&
              _str(row, 'said').isNotEmpty)
            SaidFrom(from: _instant(row['from_ms'])!, said: _str(row, 'said')),
      ],
      nextFrom: <NextFrom>[
        for (final Object? row
            in (m['next_from'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> && _instant(row['from_ms']) != null)
            NextFrom(
              from: _instant(row['from_ms'])!,
              block: (row['block'] as num?)?.toInt(),
            ),
      ],
      free: <FreeStretch>[
        for (final Object? row in (m['free'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> &&
              _instant(row['from_ms']) != null &&
              _instant(row['until_ms']) != null)
            FreeStretch(
              from: _instant(row['from_ms'])!,
              until: _instant(row['until_ms'])!,
              said: _str(row, 'said'),
            ),
      ],
      workHours: <WorkStretch>[
        for (final Object? row
            in (m['work_hours'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> &&
              _instant(row['from_ms']) != null &&
              _instant(row['until_ms']) != null)
            WorkStretch(
              from: _instant(row['from_ms'])!,
              until: _instant(row['until_ms'])!,
              said: _str(row, 'said'),
            ),
      ],
      earlier: <Earlier>[
        for (final Object? row in (m['earlier'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>)
            Earlier(
              block: DayBlock.from(row),
              mark: _str(row, 'mark'),
              untick: row['untick'] == true,
            ),
      ],
      dueSoon: <DueSoon>[
        for (final Object? row in (m['due_soon'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> && _str(row, 'title').isNotEmpty)
            DueSoon(
              task: _maybe(row, 'task'),
              title: _str(row, 'title'),
              due:
                  _instant(row['due_ms']) ??
                  DateTime.fromMillisecondsSinceEpoch(0),
              when: _str(row, 'when'),
              said: _str(row, 'said'),
              overdue: row['overdue'] == true,
              fill: _maybe(row, 'fill'),
              fillWord: _maybe(row, 'fill_word'),
              long: _str(row, 'long'),
              from: _maybe(row, 'from'),
              reminds: _maybe(row, 'reminds'),
            ),
      ],
      getBackTo: <GetBack>[
        for (final Object? row
            in (m['get_back_to'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> &&
              _str(row, 'task').isNotEmpty &&
              _str(row, 'person').isNotEmpty)
            GetBack(
              task: _str(row, 'task'),
              person: _str(row, 'person'),
              title: _str(row, 'title'),
              own: _maybe(row, 'own'),
              when: _str(row, 'when'),
              said: _str(row, 'said'),
              wrote: _str(row, 'wrote'),
              reminds: _str(row, 'reminds'),
              ring: _instant(row['ring_ms']),
              open: _maybe(row, 'open'),
              fill: _maybe(row, 'fill'),
              fillWord: _maybe(row, 'fill_word'),
            ),
      ],
      sections: <DaySection>[
        for (final Object? row in (m['sections'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic> && _str(row, 'key').isNotEmpty)
            DaySection(
              key: _str(row, 'key'),
              name: _str(row, 'name'),
              lines: <DayLine>[
                for (final Object? line
                    in (row['lines'] as List?) ?? const <Object?>[])
                  if (line is Map<String, dynamic> &&
                      _str(line, 'title').isNotEmpty)
                    DayLine(
                      title: _str(line, 'title'),
                      sub: _maybe(line, 'sub'),
                      open: _str(line, 'open'),
                      id: _maybe(line, 'id'),
                      action: _maybe(line, 'action'),
                    ),
              ],
              tile: row['look'] == 'tile' ? _tile(row['tile']) : null,
            ),
      ],
    );
  }

  /// The sections Today draws after the timeline, in the reader's order
  /// (ADR-0195). **The core has already left out the empty ones and the
  /// ones switched off**: a screen draws every one, and asks nothing.
  final List<DaySection> sections;

  /// What is on now and what comes next, from each instant it changes
  /// (ADR-0191), in time order.
  final List<SaidFrom> saidFrom;

  /// Stretches of 75 minutes or more with nothing planned, each in the
  /// core's words: *Free until 4:00*.
  final List<FreeStretch> free;

  /// Today's work hours (ADR-0192), real start and end, each in the core's
  /// words: *At work until 6:00*. A stretch, never a block: nothing is
  /// drawn as busy for it, and a meeting inside it is its own row.
  final List<WorkStretch> workHours;

  /// What today already held, in time order: done, marked, asked about or
  /// passed.
  final List<Earlier> earlier;

  /// What is due in the week ahead that today's rows do not hold, anything
  /// late first, and the exam (feat-deadlines), each worded by the core.
  final List<DueSoon> dueSoon;

  /// The people to get back to (ADR-0194), the one who has waited longest
  /// first, each worded by the core.
  final List<GetBack> getBackTo;

  /// The block the home-screen widget leads with, from each instant it
  /// changes, in time order: the core's answer (ADR-0177, M21).
  final List<NextFrom> nextFrom;

  /// The block to lead with at [now], as the core says to choose it: the
  /// last whose start has come. Null before any has, or once none is left.
  DayBlock? nextAt(DateTime now) {
    int? index;
    for (final NextFrom n in nextFrom) {
      if (!n.from.isAfter(now)) index = n.block;
    }
    if (index == null || index < 0 || index >= blocks.length) return null;
    return blocks[index];
  }

  /// The sentence for [now], as the core says to choose it: the last whose
  /// start has come; before any has, [said].
  String? saidAt(DateTime now) {
    String? out = said;
    for (final SaidFrom s in saidFrom) {
      if (!s.from.isAfter(now)) out = s.said;
    }
    return out;
  }

  /// What can wait (ADR-0169): tasks a full day has no room for, each with
  /// why, most waitable first. Never anything due today.
  final List<Waiting> canWait;

  /// What can wait, in a sentence, or null.
  final String? canWaitSaid;

  /// A rule of the reader's own that held study back today, as the core
  /// says it (ADR-0183), or null.
  final String? ruleSaid;

  /// One sentence for the day, or null.
  final String? said;

  /// The reader's own waking, local minutes past midnight (ADR-0159): where
  /// the day's arc starts.
  final int wake;

  /// Their bed, local minutes past the midnight before - past 1440 when it
  /// falls after midnight: where the arc ends.
  final int bed;

  /// Quiet hours now: nothing more is planned tonight.
  final bool quiet;

  /// Whether the reader allowed Study mode (ADR-0128). A consent: a missing
  /// key reads as no.
  final bool focus;

  /// The minutes of study the day was sized for.
  final int minutes;

  /// In time order.
  final List<DayBlock> blocks;

  /// The instants the reader asked to hear from the app today.
  final List<Nudge> nudges;

  /// Whether there is anything for a band to draw.
  bool get isEmpty => blocks.isEmpty && said == null;
}

/// One sentence about the day, and when it starts to hold (ADR-0191).
class SaidFrom {
  const SaidFrom({required this.from, required this.said});

  final DateTime from;

  /// *Ratios review now, then Physics at 11.* The core's.
  final String said;
}

/// Which block leads, and from when.
class NextFrom {
  const NextFrom({required this.from, this.block});

  final DateTime from;

  /// An index into [DayView.blocks], or null once nothing is left to press.
  final int? block;
}

/// A stretch with nothing planned, 75 minutes or more (ADR-0191).
class FreeStretch {
  const FreeStretch({
    required this.from,
    required this.until,
    required this.said,
  });

  final DateTime from;
  final DateTime until;

  /// *Free until 4:00*, as the core words it.
  final String said;
}

/// A stretch of work hours on the day (ADR-0192).
class WorkStretch {
  const WorkStretch({
    required this.from,
    required this.until,
    required this.said,
  });

  final DateTime from;
  final DateTime until;

  /// *At work until 6:00*, as the core words it.
  final String said;
}

/// Something due soon, as the core words it for Today's due list.
class DueSoon {
  const DueSoon({
    required this.task,
    required this.title,
    required this.due,
    required this.when,
    required this.said,
    this.overdue = false,
    this.fill,
    this.fillWord,
    this.long = '',
    this.from,
    this.reminds,
  });

  /// The task a tick marks done; null for the exam, which has no tick.
  final String? task;
  final String title;
  final DateTime due;

  /// The time column: *Sat 9:00*, *Tomorrow*, *Yesterday*.
  final String when;

  /// The line under it: *Due 5:00 pm*, *By the end of the day*.
  final String said;

  /// Whether it is past due.
  final bool overdue;

  /// The row's fill and its word, as a day block's are.
  final String? fill;
  final String? fillWord;

  /// Its sheet's first line: *Due Friday, by the end of the day*.
  final String long;

  /// Where it came from: *To do*, *From a note*; null for the exam.
  final String? from;

  /// When the phone will ring for it (ADR-0193): *Reminders tonight at
  /// 8:00 pm and Friday at 9:00 am*; null when nothing is set to ring.
  final String? reminds;
}

/// Someone to get back to (ADR-0194), as Today's group and their sheet say
/// it. Every word is the core's.
class GetBack {
  const GetBack({
    required this.task,
    required this.person,
    required this.title,
    required this.when,
    required this.said,
    required this.wrote,
    required this.reminds,
    this.own,
    this.ring,
    this.open,
    this.fill,
    this.fillWord,
  });

  /// The task a tick marks done.
  final String task;
  final String person;

  /// *Get back to Aman*, unless the reader changed it.
  final String title;

  /// The title, when it says more than *Get back to Aman*: *Get back to Aman
  /// about the match*. Null otherwise.
  final String? own;

  /// The time column: when they wrote, or when the reader added them.
  final String when;

  /// The line under the name: *WhatsApp, while you were busy*.
  final String said;

  /// The sheet's two lines: *Wrote on WhatsApp at 10:12 am, while you were
  /// busy* and *Reminder at 11:00 am, when class ends*.
  final String wrote;
  final String reminds;

  /// When the phone will ring for them; null when nothing is left to.
  final DateTime? ring;

  /// *Open WhatsApp*, or null when no chat can be opened.
  final String? open;

  /// The row's fill and its word, as a day block's are.
  final String? fill;
  final String? fillWord;
}

/// A row today already held (ADR-0191).
class Earlier {
  const Earlier({required this.block, required this.mark, this.untick = false});

  final DayBlock block;

  /// `done` (ticked), `marked` (a class marked either way), `asked` - a
  /// class nobody marked, *Did you go?* - or `passed` (its time went by).
  final String mark;

  /// Whether a tick on it can be taken back: only a done task can.
  final bool untick;
}

/// A task a full day has no room for (ADR-0169).
class Waiting {
  const Waiting({
    required this.task,
    required this.title,
    required this.why,
    this.back,
  });

  final String task;
  final String title;

  /// Why it can wait, in the core's sentence.
  final String why;

  /// The free time today it would go to if brought back; null when today
  /// has no room left.
  final DateTime? back;
}

/// One block of the day.
class DayBlock {
  const DayBlock({
    required this.kind,
    required this.starts,
    required this.minutes,
    required this.title,
    required this.why,
    required this.chosen,
    this.task,
    this.skill,
    this.concept,
    this.focus = false,
    this.ends,
    this.from,
    this.course,
    this.fill,
    this.fillWord,
    this.tick,
  });

  factory DayBlock.from(Map<String, dynamic> m) => DayBlock(
    kind: _str(m, 'kind'),
    starts: _instant(m['starts_ms']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    minutes: _int(m, 'minutes'),
    title: _str(m, 'title'),
    why: _str(m, 'why'),
    chosen: m['chosen'] == true,
    task: m['task'] as String?,
    skill: m['skill'] as String?,
    concept: m['concept'] as String?,
    focus: m['focus'] == true,
    ends: _instant(m['ends_ms']),
    from: m['from'] as String?,
    course: _maybe(m, 'course'),
    fill: _maybe(m, 'fill'),
    fillWord: _maybe(m, 'fill_word'),
    tick: _maybe(m, 'tick'),
  );

  /// The course a `class` block marks, when its attendance is kept.
  final String? course;

  /// Its Pastel fill (ADR-0191): `class`, `study`, `exercise`, `personal`
  /// or `deadline`; null for a rest or a break, which sit plain.
  final String? fill;

  /// The fill's word - *Class*, *Due today* - said with it, so colour is
  /// never the only signal (I-35).
  final String? fillWord;

  /// What ticking it writes: `task_done`, `class_marked`,
  /// `exercise_logged`, or null when it cannot be ticked.
  final String? tick;

  /// The skill, for a `practice` block (ADR-0172): what its Start starts.
  final String? skill;

  /// Where it came from, in a few words (ADR-0157, named in ADR-0197):
  /// `Timetable`, `To do`, `From a note`. The core's words.
  final String? from;

  /// Whether Study mode may be offered for it (ADR-0128): allowed, and a
  /// block of study. The core's answer.
  final bool focus;

  /// When it ends, or null from an older core.
  final DateTime? ends;

  /// `rest`, `task`, `review`, `learn` or `break`.
  final String kind;

  /// When it starts.
  final DateTime starts;

  /// How long it is.
  final int minutes;

  /// Its first line, already worded.
  final String title;

  /// Why it is here and why now, already worded.
  final String why;

  /// Whether the reader chose this time.
  final bool chosen;

  /// The task, for `task`.
  final String? task;

  /// The concept, for `learn` and a task about one.
  final String? concept;
}

/// An instant worth a notification, with its two lines.
class Nudge {
  const Nudge({
    this.kind = 'task',
    required this.at,
    required this.title,
    required this.said,
    this.task,
    this.exact = false,
    this.later,
    this.course,
    this.minutes,
  });

  factory Nudge.from(Map<String, dynamic> m) => Nudge(
    kind: _maybe(m, 'kind') ?? 'task',
    at: _instant(m['at_ms']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    title: _str(m, 'title'),
    said: _str(m, 'said'),
    task: m['task'] as String?,
    exact: m['exact'] == true,
    later: _instant(m['later_ms']),
    course: m['course'] as String?,
    minutes: (m['minutes'] as num?)?.toInt(),
  );

  /// The course *I was there* and *Missed it* mark, on a `class` nudge
  /// (ADR-0146).
  final String? course;

  /// The minutes *Done* logs, on an `exercise` nudge (ADR-0146).
  final int? minutes;

  /// Whether it rings at exactly [at] (ADR-0122): a time the reader gave.
  final bool exact;

  /// Where *Later* on the notification moves it (ADR-0124), or null.
  final DateTime? later;

  /// `morning`, `evening`, `study`, `fading` or `task` (ADR-0138): what the
  /// phone reports back once it has fired, so the core can count it.
  final String kind;
  final DateTime at;
  final String title;
  final String said;
  final String? task;
}

/// Ward, the butler, as the core answers it (ADR-0138).
///
/// Every sentence here is the core's; a screen draws them and decides
/// nothing - not the greeting, not which line comes first, not whether the
/// mood is asked.
class WardView {
  const WardView({
    required this.name,
    required this.setting,
    this.part = '',
    required this.hello,
    required this.date,
    required this.you,
    required this.morning,
    required this.lookBack,
    required this.paused,
  });

  /// The assistant's name until the reader brings one of their own: the
  /// app's name, and the core's default (ADR-0144). There is no other name on
  /// offer - the choice is this or the reader's own.
  static const String given = 'Saekhi';

  /// Before the first answer, and in every test that does not set one.
  static const WardView none = WardView(
    name: given,
    setting: null,
    hello: '',
    date: '',
    you: '',
    morning: BriefView.none,
    lookBack: LookBackView.none,
    paused: <String>[],
  );

  factory WardView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    final Object? setting = m['setting'];
    return WardView(
      name: _maybe(m, 'name') ?? given,
      setting: setting is Map<String, dynamic>
          ? WardSetting(
              speaks: setting['speaks'] == true,
              morning: (setting['morning'] as num?)?.toInt(),
              evening: (setting['evening'] as num?)?.toInt(),
            )
          : null,
      part: _str(m, 'part'),
      hello: _str(m, 'hello'),
      date: _str(m, 'date'),
      you: _str(m, 'you'),
      morning: m['morning'] is Map<String, dynamic>
          ? BriefView.from(m['morning'] as Map<String, dynamic>)
          : BriefView.none,
      lookBack: m['look_back'] is Map<String, dynamic>
          ? LookBackView.from(m['look_back'] as Map<String, dynamic>)
          : LookBackView.none,
      paused: _strings(m, 'paused'),
    );
  }

  /// What the reader calls it: [given], or a name of their own.
  final String name;

  /// Whether the reader brought a name of their own.
  bool get named => name != given;

  /// Null until the reader first set Ward up: then it never speaks first.
  final WardSetting? setting;

  /// `morning`, `afternoon` or `evening`, on the reader's clock - the core's
  /// answer, so no screen reads a clock to decide it is evening.
  final String part;

  /// `Good evening`.
  final String hello;

  /// `Saturday 25 October`.
  final String date;

  /// You's one line under the greeting.
  final String you;

  /// The brief for the day as planned now.
  final BriefView morning;

  /// Today, looked back on.
  final LookBackView lookBack;

  /// Kinds paused because the reader stopped opening them.
  final List<String> paused;
}

/// The reader's setting for Ward.
class WardSetting {
  const WardSetting({required this.speaks, this.morning, this.evening});

  /// Whether it may speak first.
  final bool speaks;

  /// Local minutes past midnight of the brief, or null for off.
  final int? morning;

  /// Likewise, the look-back.
  final int? evening;
}

/// One line of a brief, and why it is there.
class BriefLine {
  const BriefLine({required this.said, required this.why});

  final String said;
  final String why;
}

/// The morning brief.
class BriefView {
  const BriefView({required this.said, required this.lines});

  static const BriefView none = BriefView(said: null, lines: <BriefLine>[]);

  factory BriefView.from(Map<String, dynamic> m) => BriefView(
    said: _maybe(m, 'said'),
    lines: <BriefLine>[
      for (final Object? row in (m['lines'] as List?) ?? const <Object?>[])
        if (row is Map<String, dynamic>)
          BriefLine(said: _str(row, 'said'), why: _str(row, 'why')),
    ],
  );

  /// The day's sentence, or null.
  final String? said;

  /// Up to four lines, each with its reason.
  final List<BriefLine> lines;

  bool get isEmpty => said == null && lines.isEmpty;
}

/// Something meant for today that moves to tomorrow.
class MoveRow {
  const MoveRow({required this.task, required this.title});

  final String task;
  final String title;
}

/// The evening look-back. **Names, never a tally** (ADR-0138).
class LookBackView {
  const LookBackView({
    required this.said,
    required this.done,
    required this.reviewed,
    required this.reviewedMore,
    required this.moves,
    required this.askMood,
  });

  static const LookBackView none = LookBackView(
    said: '',
    done: <String>[],
    reviewed: <String>[],
    reviewedMore: false,
    moves: <MoveRow>[],
    askMood: false,
  );

  factory LookBackView.from(Map<String, dynamic> m) => LookBackView(
    said: _str(m, 'said'),
    done: _strings(m, 'done'),
    reviewed: _strings(m, 'reviewed'),
    reviewedMore: m['reviewed_more'] == true,
    moves: <MoveRow>[
      for (final Object? row in (m['moves'] as List?) ?? const <Object?>[])
        if (row is Map<String, dynamic>)
          MoveRow(task: _str(row, 'task'), title: _str(row, 'title')),
    ],
    askMood: m['ask_mood'] == true,
  );

  final String said;
  final List<String> done;
  final List<String> reviewed;
  final bool reviewedMore;
  final List<MoveRow> moves;
  final bool askMood;
}

/// The week, looked back on (ADR-0131). **Names, never a number**: each list
/// is a few titles, and a `More` flag stands for the rest.
class WeekView {
  const WeekView({
    required this.on,
    this.offer = false,
    required this.day,
    required this.today,
    required this.said,
    required this.kept,
    required this.keptMore,
    required this.done,
    required this.doneMore,
    required this.open,
    required this.openMore,
    required this.practised,
    required this.practisedMore,
  });

  static const WeekView none = WeekView(
    on: false,
    day: 'Sunday',
    today: false,
    said: '',
    kept: <String>[],
    keptMore: false,
    done: <String>[],
    doneMore: false,
    open: <MoveRow>[],
    openMore: false,
    practised: <String>[],
    practisedMore: false,
  );

  factory WeekView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return WeekView(
      on: m['on'] == true,
      offer: m['offer'] == true,
      day: _str(m, 'day'),
      today: m['today'] == true,
      said: _str(m, 'said'),
      kept: _strings(m, 'kept'),
      keptMore: m['kept_more'] == true,
      done: _strings(m, 'done'),
      doneMore: m['done_more'] == true,
      open: <MoveRow>[
        for (final Object? row in (m['open'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>)
            MoveRow(task: _str(row, 'task'), title: _str(row, 'title')),
      ],
      openMore: m['open_more'] == true,
      practised: _strings(m, 'practised'),
      practisedMore: m['practised_more'] == true,
    );
  }

  /// Whether the reader turned it on.
  final bool on;

  /// Whether to offer it, once, after two weeks of use (the core's answer).
  final bool offer;

  /// The weekday it falls on: `Sunday`.
  final String day;

  /// Whether today is that day.
  final bool today;

  /// Whether it is offered now: on, and the day.
  bool get due => on && today;

  final String said;
  final List<String> kept;
  final bool keptMore;
  final List<String> done;
  final bool doneMore;
  final List<MoveRow> open;
  final bool openMore;
  final List<String> practised;
  final bool practisedMore;
}

/// Every task: what is open, and the few most recently done.
class TasksView {
  const TasksView({required this.open, required this.done});

  static const TasksView none = TasksView(open: <TaskRow>[], done: <TaskRow>[]);

  factory TasksView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    List<TaskRow> rows(String key) => <TaskRow>[
      for (final Object? row in (m[key] as List?) ?? const <Object?>[])
        if (row is Map<String, dynamic>) TaskRow.from(row),
    ];
    return TasksView(open: rows('open'), done: rows('done'));
  }

  /// Not done, soonest first.
  final List<TaskRow> open;

  /// Done, most recent first. **Never counted on a screen** — a tally of
  /// things done is a score (ADR-0103 section 5).
  final List<TaskRow> done;

  /// One task, open or done.
  TaskRow? find(String task) {
    for (final TaskRow row in <TaskRow>[...open, ...done]) {
      if (row.task == task) return row;
    }
    return null;
  }
}

/// One task.
class TaskRow {
  const TaskRow({
    required this.task,
    required this.title,
    required this.done,
    this.due,
    this.planned,
    this.minutes,
    this.concept,
    this.note,
    this.noteTitle,
    this.line,
    this.reply,
  });

  factory TaskRow.from(Map<String, dynamic> m) => TaskRow(
    task: _str(m, 'task'),
    title: _str(m, 'title'),
    done: m['done'] == true,
    due: _instant(m['due_ms']),
    planned: _instant(m['planned_ms']),
    minutes: (m['minutes'] as num?)?.toInt(),
    concept: m['concept'] as String?,
    note: m['note'] as String?,
    noteTitle: _maybe(m, 'note_title'),
    line: m['line'] as String?,
    reply: TaskReply.from(m['reply']),
  );

  final String task;
  final String title;
  final bool done;

  /// When it must be done by.
  final DateTime? due;

  /// When the reader means to do it.
  final DateTime? planned;

  /// Their estimate.
  final int? minutes;

  final String? concept;

  /// The note it came from, that note's title, and the line.
  final String? note;
  final String? noteTitle;
  final String? line;

  /// Someone to get back to (ADR-0194), or null. Sent back on every rewrite.
  final TaskReply? reply;
}

/// Someone to get back to (ADR-0194): who, and when Saekhi saw the message,
/// which app and when they wrote. Never what they wrote.
class TaskReply {
  const TaskReply({
    required this.person,
    this.app,
    this.wrote,
    this.via = 'said',
  });

  static TaskReply? from(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final String person = _str(json, 'person');
    if (person.isEmpty) return null;
    return TaskReply(
      person: person,
      app: json['app'] as String?,
      wrote: _instant(json['wrote_ms']),
      via: _str(json, 'via'),
    );
  }

  final String person;
  final String? app;
  final DateTime? wrote;

  /// `busy`, `told`, `shared` or `said`.
  final String via;
}

/// One line holding the reader's words.
class KeywordHit {
  const KeywordHit({
    required this.line,
    required this.text,
    required this.words,
  });

  factory KeywordHit.from(Map<String, dynamic> m) => KeywordHit(
    line: _int(m, 'line'),
    text: _str(m, 'text'),
    words: _strings(m, 'words'),
  );

  static List<KeywordHit> parseAll(String json) => <KeywordHit>[
    for (final Map<String, dynamic> row in _rows(json)) KeywordHit.from(row),
  ];

  /// Which line, from zero, of the lines the core split the text into.
  final int line;

  final String text;

  /// Which of the reader's words it holds, in their order.
  final List<String> words;
}

/// One kept note, and the lines in it holding the reader's words.
class NoteHits {
  const NoteHits({required this.note, required this.hits, this.title});

  static List<NoteHits> parseAll(String json) => <NoteHits>[
    for (final Map<String, dynamic> row in _rows(json))
      NoteHits(
        note: _str(row, 'note'),
        title: _maybe(row, 'title'),
        hits: <KeywordHit>[
          for (final Object? hit in (row['hits'] as List?) ?? const <Object?>[])
            if (hit is Map<String, dynamic>) KeywordHit.from(hit),
        ],
      ),
  ];

  final String note;
  final String? title;
  final List<KeywordHit> hits;
}

/// The words to listen for, as the core keeps them.
List<String> parseKeywords(String json) => <String>[
  for (final Object? word in (jsonDecode(json) as List?) ?? const <Object?>[])
    if (word is String) word,
];

/// What a search found (ADR-0115): notes, saved pages and marked passages,
/// in the core's order.
class Found {
  const Found({required this.query, required this.hits});

  static const Found none = Found(query: '', hits: <FoundHit>[]);

  /// What was searched for, as the core read it.
  final String query;

  final List<FoundHit> hits;

  static Found parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    return Found(
      query: _str(decoded, 'query'),
      hits: ((decoded['hits'] as List?) ?? const <Object?>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> m) => FoundHit(
              kind: FoundKind.parse(m['kind'] as String?),
              capture: _maybe(m, 'capture'),
              url: _maybe(m, 'url'),
              note: _maybe(m, 'note'),
              title: _str(m, 'title'),
              excerpt: _str(m, 'excerpt'),
              inPage: m['in_page'] == true,
              guessed: m['guessed'] == true,
              concepts: ((m['concepts'] as List?) ?? const <Object?>[])
                  .whereType<Map<String, dynamic>>()
                  .map(
                    (Map<String, dynamic> c) => (
                      title: _str(c, 'title'),
                      heat: Heat.parse(c['temperature'] as String?),
                    ),
                  )
                  .toList(growable: false),
            ),
          )
          .toList(growable: false),
    );
  }
}

/// What a hit is, and so what a tap on it opens.
enum FoundKind {
  note,
  capture,
  highlight;

  /// Unknown kinds read as a page: a new kind in the core should draw as
  /// something kept, not take the sheet down.
  static FoundKind parse(String? wire) => switch (wire) {
    'note' => FoundKind.note,
    'highlight' => FoundKind.highlight,
    _ => FoundKind.capture,
  };
}

/// One thing a search found.
class FoundHit {
  const FoundHit({
    required this.kind,
    required this.capture,
    required this.url,
    required this.note,
    required this.title,
    required this.excerpt,
    required this.inPage,
    required this.guessed,
    required this.concepts,
  });

  final FoundKind kind;

  /// The saved page it is, or the page a marked passage is in.
  final String? capture;

  /// That page's address.
  final String? url;

  /// The note it is, or is in.
  final String? note;

  final String title;

  /// The passage that matched; empty for a match on a title.
  final String excerpt;

  /// Whether a saved page matched on its words rather than its title.
  final bool inPage;

  /// Whether every word matched was a guess at what was typed.
  final bool guessed;

  /// The concepts it is filed against, with how well each is known.
  final List<({String title, Heat heat})> concepts;
}

/// One thing about the same as another, and why (ADR-0115).
class RelatedRow {
  const RelatedRow({
    required this.isNote,
    required this.id,
    required this.url,
    required this.title,
    required this.why,
  });

  /// A note, or else a saved page.
  final bool isNote;

  final String id;

  /// A saved page's address; null for a note.
  final String? url;

  final String title;

  /// The core's sentence: what the two have in common.
  final String why;

  static List<RelatedRow> parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return const <RelatedRow>[];
    return ((decoded['related'] as List?) ?? const <Object?>[])
        .whereType<Map<String, dynamic>>()
        .map(
          (Map<String, dynamic> m) => RelatedRow(
            isNote: m['kind'] == 'note',
            id: _str(m, 'id'),
            url: _maybe(m, 'url'),
            title: _str(m, 'title'),
            why: _str(m, 'why'),
          ),
        )
        .where((RelatedRow row) => row.id.isNotEmpty)
        .toList(growable: false);
  }
}

/// What the reader means to do, and when, as the core read it (ADR-0116).
class IntentionRead {
  const IntentionRead({
    required this.title,
    required this.said,
    required this.due,
    required this.planned,
    required this.allDay,
    required this.deadline,
    required this.marked,
    this.when,
    this.go = 'Add to To do',
    this.offered = false,
  });

  /// The task's title: the words with the marker and the time taken out.
  final String title;

  /// When it is, in the core's words for Ask's reading (ADR-0191):
  /// *Today, 6:00 pm*, *By Friday*. Null when no day or time was said.
  final String? when;

  /// The one button that keeps it, in the core's words.
  final String go;

  /// The words that said when, as written.
  final String? said;

  /// When it is due, if it is.
  final DateTime? due;

  /// When the phone will ring, if that is still ahead.
  final DateTime? planned;

  /// Whether only a day was said, no time.
  final bool allDay;

  /// Whether it is a deadline (*by*, *before*, *due*).
  final bool deadline;

  /// Whether it opened with *remind me*, *remember to* and the like.
  final bool marked;

  /// Whether it says when at all.
  bool get timed => due != null || planned != null;

  /// Whether the words ask for a task on their own, as the core reads them
  /// (ADR-0191): marked, or timed and not a question. Only from typed
  /// words; a note's line is false here.
  final bool offered;

  static IntentionRead? from(Map<String, dynamic> m) {
    final String title = _str(m, 'title');
    if (title.isEmpty) return null;
    return IntentionRead(
      title: title,
      said: _maybe(m, 'said'),
      due: _instant(m['due_ms']),
      planned: _instant(m['planned_ms']),
      allDay: m['all_day'] == true,
      deadline: m['deadline'] == true,
      marked: m['marked'] == true,
      when: _maybe(m, 'when'),
      go: _maybe(m, 'go') ?? 'Add to To do',
      offered: m['offered'] == true,
    );
  }

  /// The core's answer, or null for words that say when and not what.
  static IntentionRead? parse(String json) {
    final Object? decoded = jsonDecode(json);
    return decoded is Map<String, dynamic> ? from(decoded) : null;
  }
}

/// A line of a note that says what the reader will do (ADR-0116).
class NoteIntention {
  const NoteIntention({
    required this.note,
    required this.noteTitle,
    required this.block,
    required this.line,
    required this.boxed,
    required this.task,
    required this.read,
  });

  final String note;
  final String? noteTitle;
  final String block;

  /// The line: with [note] and [block], what making it a task names.
  final String line;

  /// Whether it is an open box.
  final bool boxed;

  /// The task made from it, when it is on the list.
  final String? task;

  final IntentionRead read;
}

/// The intentions in the reader's notes, in the core's order.
class NoteIntentions {
  const NoteIntentions({required this.intentions, required this.total});

  static const NoteIntentions none = NoteIntentions(
    intentions: <NoteIntention>[],
    total: 0,
  );

  final List<NoteIntention> intentions;

  /// How many there are before the limit.
  final int total;

  static NoteIntentions parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    final List<NoteIntention> rows = <NoteIntention>[];
    for (final Map<String, dynamic> m
        in ((decoded['intentions'] as List?) ?? const <Object?>[])
            .whereType<Map<String, dynamic>>()) {
      final IntentionRead? read = IntentionRead.from(m);
      if (read == null) continue;
      rows.add(
        NoteIntention(
          note: _str(m, 'note'),
          noteTitle: _maybe(m, 'note_title'),
          block: _str(m, 'block'),
          line: _str(m, 'line'),
          boxed: m['boxed'] == true,
          task: _maybe(m, 'task'),
          read: read,
        ),
      );
    }
    return NoteIntentions(intentions: rows, total: _int(decoded, 'total'));
  }
}

/// Every skill the reader practises (ADR-0153), as `brain_practice` answers.
///
/// **No streak and nothing that breaks.** A skill's [SkillStanding.heat]
/// cools a little each day it is not practised and warms with every session;
/// its hours only ever add up.
/// One goal this week (ADR-0167), as `brain_goals` answers it. Every
/// number and sentence is the core's.
class GoalRow {
  const GoalRow({
    required this.goal,
    required this.title,
    required this.unit,
    required this.own,
    required this.perWeek,
    required this.done,
    required this.said,
    this.toward = 'own',
    this.skill,
    this.by,
    this.weeks = const <int>[],
    this.suggested,
    this.checkIn,
    this.weeksLeft,
  });

  static List<GoalRow> parseAll(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! List) return const <GoalRow>[];
    return <GoalRow>[
      for (final Object? row in decoded)
        if (row is Map<String, dynamic> && _str(row, 'title').isNotEmpty)
          GoalRow(
            goal: _str(row, 'goal'),
            title: _str(row, 'title'),
            unit: _str(row, 'unit'),
            toward: _maybe(row, 'toward') ?? 'own',
            skill: _maybe(row, 'skill'),
            by: _instant(row['by_ms']),
            own: row['own'] == true,
            perWeek: _int(row, 'per_week'),
            done: _int(row, 'done'),
            said: _str(row, 'said'),
            weeks: <int>[
              for (final Object? w
                  in (row['weeks'] as List?) ?? const <Object?>[])
                if (w is num) w.toInt(),
            ],
            suggested: (row['suggested'] as num?)?.toInt(),
            checkIn: _maybe(row, 'check_in'),
            weeksLeft: (row['weeks_left'] as num?)?.toInt(),
          ),
    ];
  }

  final String goal;
  final String title;

  /// `minutes`, `sessions`, `days` or `times`.
  final String unit;

  /// What it is measured by - `skill`, `exercise`, `study` or `own` - and
  /// the skill and date, so changing it can write it back whole.
  final String toward;
  final String? skill;
  final DateTime? by;

  /// Whether the reader counts it themselves, with *Done once*.
  final bool own;
  final int perWeek;
  final int done;
  final String said;

  /// The last four full weeks, oldest first.
  final List<int> weeks;

  /// Next week's size, when another fits better.
  final int? suggested;

  /// The check-in sentence, when there is one.
  final String? checkIn;
  final int? weeksLeft;
}

/// Food and water, today and this week (ADR-0171), as `brain_health`
/// answers it. Every sentence is the core's.
class Health {
  const Health({
    required this.glasses,
    required this.goal,
    required this.meals,
    required this.said,
    required this.weekSaid,
    this.weekLines = const <String>[],
    this.week = const <int>[],
  });

  static const Health none = Health(
    glasses: 0,
    goal: 0,
    meals: <String, bool?>{},
    said: '',
    weekSaid: '',
  );

  static Health parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    final Object? t = decoded['today'];
    final Object? w = decoded['week'];
    if (t is! Map<String, dynamic> || w is! Map<String, dynamic>) return none;
    return Health(
      glasses: _int(t, 'glasses'),
      goal: _int(t, 'goal'),
      meals: <String, bool?>{
        for (final Object? m in (t['meals'] as List?) ?? const <Object?>[])
          if (m is Map<String, dynamic> && _str(m, 'meal').isNotEmpty)
            _str(m, 'meal'): m['ate'] as bool?,
      },
      said: _str(t, 'said'),
      weekSaid: _str(w, 'said'),
      weekLines: <String>[
        for (final Object? l in (w['lines'] as List?) ?? const <Object?>[])
          if (l is String) l,
      ],
      week: <int>[
        for (final Object? g in (w['glasses'] as List?) ?? const <Object?>[])
          if (g is num) g.toInt(),
      ],
    );
  }

  /// Glasses today, and the reader's own goal (0 for none).
  final int glasses;
  final int goal;

  /// Each meal - `breakfast`, `lunch`, `dinner` - eaten, skipped, or null
  /// when not logged.
  final Map<String, bool?> meals;

  /// Today in a sentence.
  final String said;

  /// The week in a sentence, the lines under it, and glasses each day.
  final String weekSaid;
  final List<String> weekLines;
  final List<int> week;
}

/// A letter from Saekhi about a month (ADR-0170), as `brain_letter`
/// answers it. Every sentence is the core's.
class Letter {
  const Letter({
    required this.month,
    required this.opening,
    required this.lines,
    required this.closing,
    required this.signed,
    this.soFar = false,
    this.empty = true,
  });

  static const Letter none = Letter(
    month: '',
    opening: '',
    lines: <String>[],
    closing: '',
    signed: '',
  );

  static Letter parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    return Letter(
      month: _str(decoded, 'month'),
      opening: _str(decoded, 'opening'),
      lines: <String>[
        for (final Object? l
            in (decoded['lines'] as List?) ?? const <Object?>[])
          if (l is String) l,
      ],
      closing: _str(decoded, 'closing'),
      signed: _str(decoded, 'signed'),
      soFar: decoded['so_far'] == true,
      empty: decoded['empty'] != false,
    );
  }

  /// The month it is about: `October`.
  final String month;
  final bool soFar;
  final String opening;

  /// One sentence per part of the record with something in it.
  final List<String> lines;
  final String closing;

  /// The name the reader gave Saekhi.
  final String signed;

  /// Whether the month had nothing in it.
  final bool empty;
}

/// This week's spending (ADR-0168), as `brain_spending` answers it. Every
/// amount arrives written by the core, so nothing here formats money.
class Spending {
  const Spending({
    required this.currency,
    required this.total,
    required this.totalSaid,
    required this.said,
    this.lastWeek = 0,
    this.byKind = const <SpendKindRow>[],
    this.days = const <int>[],
    this.budget,
    this.budgetSaid,
    this.left,
    this.lines = const <String>[],
    this.recent = const <SpendRow>[],
  });

  static const Spending none = Spending(
    currency: 'INR',
    total: 0,
    totalSaid: '',
    said: '',
  );

  static Spending parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    final Map<String, dynamic> m = decoded;
    List<Object?> list(String key) => (m[key] as List?) ?? const <Object?>[];
    return Spending(
      currency: _maybe(m, 'currency') ?? 'INR',
      total: _int(m, 'total'),
      totalSaid: _str(m, 'total_said'),
      said: _str(m, 'said'),
      lastWeek: _int(m, 'last_week'),
      byKind: <SpendKindRow>[
        for (final Object? k in list('by_kind'))
          if (k is Map<String, dynamic>)
            SpendKindRow(
              kind: _str(k, 'kind'),
              minor: _int(k, 'minor'),
              said: _str(k, 'said'),
            ),
      ],
      days: <int>[
        for (final Object? d in list('days'))
          if (d is num) d.toInt(),
      ],
      budget: (m['budget'] as num?)?.toInt(),
      budgetSaid: _maybe(m, 'budget_said'),
      left: (m['left'] as num?)?.toInt(),
      lines: <String>[
        for (final Object? l in list('lines'))
          if (l is String) l,
      ],
      recent: <SpendRow>[
        for (final Object? r in list('recent'))
          if (r is Map<String, dynamic> && _str(r, 'id').isNotEmpty)
            SpendRow(
              id: _str(r, 'id'),
              at: _instant(r['at_ms']),
              amount: _str(r, 'amount'),
              on: _str(r, 'on'),
              kind: _str(r, 'kind'),
            ),
      ],
    );
  }

  /// The three-letter code the week is counted in.
  final String currency;

  /// This week, in the smallest unit, and written.
  final int total;
  final String totalSaid;

  /// The week in a sentence, and a few lines under it.
  final String said;
  final List<String> lines;
  final int lastWeek;

  /// This week by kind, most first.
  final List<SpendKindRow> byKind;

  /// Each day of this week, Monday first, in the smallest unit.
  final List<int> days;

  /// The weekly budget and what is left of it, when one is set.
  final int? budget;
  final String? budgetSaid;
  final int? left;

  /// This week's spends, newest first.
  final List<SpendRow> recent;
}

/// One kind's share of the week.
class SpendKindRow {
  const SpendKindRow({
    required this.kind,
    required this.minor,
    required this.said,
  });

  final String kind;
  final int minor;
  final String said;
}

/// One spend this week. [id] is the `Spent` op's own id, which takes it back.
class SpendRow {
  const SpendRow({
    required this.id,
    required this.at,
    required this.amount,
    required this.on,
    required this.kind,
  });

  final String id;
  final DateTime? at;
  final String amount;
  final String on;
  final String kind;
}

class PracticeView {
  const PracticeView({
    required this.skills,
    required this.firstDay,
    required this.calendar,
    required this.weekMinutes,
  });

  static const PracticeView none = PracticeView(
    skills: <SkillStanding>[],
    firstDay: 0,
    calendar: <int>[],
    weekMinutes: 0,
  );

  factory PracticeView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return PracticeView(
      skills: <SkillStanding>[
        for (final Object? row in (m['skills'] as List?) ?? const <Object?>[])
          if (row is Map<String, dynamic>) SkillStanding.from(row),
      ],
      firstDay: _int(m, 'first_day'),
      calendar: _minutes(m['calendar']),
      weekMinutes: _int(m, 'week_minutes'),
    );
  }

  /// Most recently practised first.
  final List<SkillStanding> skills;

  /// The local day number (days since 1 Jan 1970) the calendars begin on,
  /// always a Monday, so the heatmap's columns are weeks.
  final int firstDay;

  /// Minutes on each day across every skill, oldest first, 26 weeks.
  final List<int> calendar;

  /// Minutes this week across every skill.
  final int weekMinutes;

  /// One skill, or null.
  SkillStanding? find(String skill) {
    for (final SkillStanding s in skills) {
      if (s.skill == skill) return s;
    }
    return null;
  }

  /// The day a calendar cell stands for, as a local date. Counted in UTC so
  /// a change of clocks cannot move a cell by a day.
  DateTime dayOf(int index) {
    final DateTime d = DateTime.utc(1970).add(Duration(days: firstDay + index));
    return DateTime(d.year, d.month, d.day);
  }

  /// The cell that is today, which may be before the end of the calendar:
  /// it runs to the end of this week.
  int todayIndex(DateTime now) =>
      DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).difference(DateTime.utc(1970)).inDays -
      firstDay;
}

List<int> _minutes(Object? held) => <int>[
  for (final Object? n in (held as List?) ?? const <Object?>[])
    (n as num?)?.toInt() ?? 0,
];

/// One skill: its hours, how warm it is, its level and what came of it.
class SkillStanding {
  const SkillStanding({
    required this.skill,
    required this.name,
    required this.minutes,
    required this.targetHours,
    required this.level,
    required this.heat,
    required this.weekMinutes,
    required this.weekDays,
    required this.perWeek,
    required this.sessionMinutes,
    required this.achievements,
    required this.calendar,
    this.nextLevel,
    this.nextLevelMinutes = 0,
    this.last,
    this.next,
    this.pace,
    this.journal = const <JournalEntry>[],
  });

  factory SkillStanding.from(Map<String, dynamic> m) {
    final Object? next = m['next_level'];
    return SkillStanding(
      skill: _str(m, 'skill'),
      name: _str(m, 'name'),
      minutes: _int(m, 'minutes'),
      targetHours: _int(m, 'target_hours'),
      level: _str(m, 'level'),
      nextLevel: next is Map<String, dynamic> ? _maybe(next, 'level') : null,
      nextLevelMinutes: next is Map<String, dynamic>
          ? _int(next, 'minutes')
          : 0,
      heat: _str(m, 'heat'),
      weekMinutes: _int(m, 'week_minutes'),
      weekDays: _int(m, 'week_days'),
      perWeek: _int(m, 'per_week'),
      sessionMinutes: _int(m, 'session_minutes'),
      last: _instant(m['last_ms']),
      next: _maybe(m, 'next'),
      pace: _maybe(m, 'pace'),
      achievements: <Achievement>[
        for (final Object? a
            in (m['achievements'] as List?) ?? const <Object?>[])
          if (a is Map<String, dynamic>)
            Achievement(name: _str(a, 'name'), at: _instant(a['at_ms'])),
      ],
      calendar: _minutes(m['calendar']),
      journal: <JournalEntry>[
        for (final Object? e in _list(m['journal']))
          if (e is Map<String, dynamic>) JournalEntry.from(e),
      ],
    );
  }

  /// The skill's journal (ADR-0159): the latest sessions, newest first.
  final List<JournalEntry> journal;

  final String skill;
  final String name;

  /// Every minute ever practised.
  final int minutes;

  /// The reader's goal, in hours (10,000 unless they chose another).
  final int targetHours;

  /// The level's word, worded by the core: Beginner to Goated.
  final String level;

  /// The next level's word and the minutes still to go, or null at the top.
  final String? nextLevel;
  final int nextLevelMinutes;

  /// Cold, Cool, Warm, Hot or Glowing - how recently and how much.
  final String heat;

  /// This week: minutes, and on how many days.
  final int weekMinutes;
  final int weekDays;

  /// What the reader planned: days a week, minutes a session.
  final int perWeek;
  final int sessionMinutes;

  /// The last session.
  final DateTime? last;

  /// What the last session said to work on next.
  final String? next;

  /// "At this pace, ..." - worded by the core, null when too early to say.
  final String? pace;

  final List<Achievement> achievements;

  /// Minutes on each day, the same 26 weeks as [PracticeView.calendar].
  final List<int> calendar;

  /// Hours, one decimal under ten.
  String get hours {
    final double h = minutes / 60;
    if (h >= 10) return '${h.floor()}';
    return h.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
  }

  /// How far towards the goal, 0 to 1.
  double get towardGoal =>
      targetHours <= 0 ? 0 : math.min(1, minutes / (targetHours * 60));
}

/// Something a skill earned, and when.
class Achievement {
  const Achievement({required this.name, this.at});

  final String name;
  final DateTime? at;
}

/// What fills a reader's days (ADR-0185), as the core's `DaysSaid` words
/// them.
abstract final class Days {
  static const String studying = 'studying';
  static const String working = 'working';
  static const String both = 'both';
  static const String other = 'other';

  /// Every answer, in the order day one offers them.
  static const List<String> words = <String>[studying, working, both, other];
}

/// Day one, answered (ADR-0156). From `brain_start_with`.
///
/// [started] is the one thing the shell reads: until the reader has said
/// what fills their days (ADR-0185) - or, from before it, what they are
/// working towards - the app asks; from then on it shows everything.
class StartView {
  const StartView({
    required this.started,
    this.days,
    required this.exams,
    required this.courses,
    required this.skills,
    required this.topics,
    required this.gym,
    required this.sleep,
    required this.bed,
    required this.wake,
    required this.hoursFrom,
    this.lines = const <String>[],
  });

  /// Nothing said yet, as on an empty log - and the honest default before
  /// the core has answered.
  static const StartView none = StartView(
    started: false,
    exams: 0,
    courses: 0,
    skills: 0,
    topics: 0,
    gym: false,
    sleep: null,
    bed: 23 * 60,
    wake: 7 * 60,
    hoursFrom: 'usual',
  );

  static StartView parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return none;
    final Map<String, dynamic> m = decoded;
    return StartView(
      started: m['started'] == true,
      days: switch (m['days']) {
        final String d when Days.words.contains(d) => d,
        _ => null,
      },
      exams: _int(m, 'exams'),
      courses: _int(m, 'courses'),
      skills: _int(m, 'skills'),
      topics: _int(m, 'topics'),
      gym: m['gym'] == true,
      sleep: m['sleep'] as String?,
      bed: _int(m, 'bed'),
      wake: _int(m, 'wake'),
      hoursFrom: (m['hours_from'] as String?) ?? 'usual',
      lines: <String>[
        for (final Object? line in (m['lines'] as List?) ?? const <Object?>[])
          if (line is String && line.isNotEmpty) line,
      ],
    );
  }

  final bool started;

  /// What fills the reader's days (ADR-0185): one of [Days.words], or null
  /// when they did not say - a reader from before the question, too.
  final String? days;

  /// Whether study fills none of their days: they said working or something
  /// else. Words that assume study give way to "get better at" (ADR-0185).
  bool get notStudying => days == Days.working || days == Days.other;

  final int exams;
  final int courses;
  final int skills;
  final int topics;
  final bool gym;

  /// `fixed`, `not_fixed`, or null when not answered.
  final String? sleep;

  /// Bed, local minutes; past 1440 when it is after midnight.
  final int bed;

  /// Waking, local minutes.
  final int wake;

  /// Where the hours came from: `said`, `nights` or `usual`.
  final String hoursFrom;

  /// What Saekhi will do with the answers, in three lines, for day one's
  /// last page (ADR-0209). The core's words: empty only before it answers.
  final List<String> lines;
}

/// One thing ready for the reader's go-ahead (ADR-0157). From
/// `brain_ready_with`.
class Offer {
  const Offer({
    required this.key,
    required this.helper,
    required this.title,
    required this.said,
    required this.go,
    required this.kind,
    this.other,
    this.task,
    this.course,
  });

  static List<Offer> parseAll(String json) => <Offer>[
    for (final Map<String, dynamic> m in _rows(json))
      Offer(
        key: _str(m, 'key'),
        helper: _str(m, 'helper'),
        title: _str(m, 'title'),
        said: _str(m, 'said'),
        go: _str(m, 'go'),
        kind: _str(m, 'kind'),
        other: m['other'] as String?,
        task: m['task'] as String?,
        course: m['course'] as String?,
      ),
  ];

  /// Stable: what "Not now" remembers.
  final String key;

  /// Who prepared it: `Planner`, `Keeper` or `Coach`.
  final String helper;
  final String title;

  /// Where it came from and why now.
  final String said;

  /// The main button's word.
  final String go;

  /// A second answer's word (a class: `Missed it`), or null.
  final String? other;

  /// `note`, `class`, `way`, `practise` or `sleep`.
  final String kind;

  /// The task, for `way`.
  final String? task;

  /// The course, for `class`.
  final String? course;
}

/// Something said to be done to the day, offered for one tap (ADR-0165):
/// "gym done", "I attended Physics", "done with the fee". Every word is the
/// core's, and nothing is written until [op] is appended.
class Deed {
  const Deed({
    required this.said,
    required this.go,
    required this.done,
    required this.op,
  });

  /// `null` when the words were not something to be done, or named nothing
  /// the log holds.
  static Deed? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    final String said = _str(decoded, 'said');
    final String op = _str(decoded, 'op');
    if (said.isEmpty || op.isEmpty) return null;
    return Deed(
      said: said,
      go: _str(decoded, 'go'),
      done: _str(decoded, 'done'),
      op: op,
    );
  }

  /// What will happen, as a question: "Mark Physics as attended today?"
  final String said;

  /// The one button's words.
  final String go;

  /// What to say once it is written.
  final String done;

  /// The whole op, to append on the tap and never before.
  final String op;
}

/// One of the reader's own rules for their days (ADR-0183): their words,
/// the core's plain sentence, and a watch rule's words to look for.
class RuleSaid {
  const RuleSaid({
    required this.id,
    required this.said,
    required this.plain,
    required this.kind,
    this.words,
  });

  static List<RuleSaid> parseAll(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! List) return const <RuleSaid>[];
    return <RuleSaid>[
      for (final Object? r in decoded)
        if (r is Map<String, dynamic> && _str(r, 'id').isNotEmpty)
          RuleSaid(
            id: _str(r, 'id'),
            said: _str(r, 'said'),
            plain: _str(r, 'plain'),
            kind: _str(r, 'kind'),
            words: r['words'] as String?,
          ),
    ];
  }

  final String id;

  /// What the reader typed.
  final String said;

  /// The rule as the core keeps it: "No study after 11:00 pm."
  final String plain;

  /// `no_study_after`, `no_study_before`, `day_off` or `watch`.
  final String kind;

  /// What a watch rule looks for in what the reader kept.
  final String? words;
}

/// A question about the reader's own day, answered by the core (ADR-0163):
/// what is next, today, a day this week, what is due, free time, classes,
/// attendance, the list, practice or review. Every word is the core's.
class Told {
  const Told({
    required this.topic,
    required this.said,
    this.lines = const <String>[],
    this.door = '',
  });

  /// `null` when the words were not a question about the day.
  static Told? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    final String said = _str(decoded, 'said');
    if (said.isEmpty) return null;
    return Told(
      topic: _str(decoded, 'topic'),
      said: said,
      lines: <String>[
        for (final Object? l
            in (decoded['lines'] as List?) ?? const <Object?>[])
          if (l is String) l,
      ],
      door: _str(decoded, 'door'),
    );
  }

  /// `next`, `today`, `day`, `week`, `due`, `free`, `classes`,
  /// `attendance`, `list`, `practice`, `review`, `goals`, `money`, `wait`,
  /// `health`, `month` or `what_if` (ADR-0173).
  final String topic;

  /// The answer, in a sentence or two.
  final String said;

  /// A few lines under it.
  final List<String> lines;

  /// Where the whole of it is: `today`, `week`, `list`, `courses`,
  /// `practice` or `review`.
  final String door;
}

/// What the phone's own small model understood of a sentence the rules did
/// not, answered as the rules answer it (ADR-0180). The model only named
/// which kind of thing was said; every word here, and the op, is the core's.
class Understood {
  const Understood({
    required this.readAs,
    this.deed,
    this.told,
    this.intention,
  });

  /// `null` when the model wrote no call Saekhi knows, or one that names
  /// nothing the log holds. Exactly one of [deed], [told] and [intention] is
  /// set otherwise.
  static Understood? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    final String readAs = _str(decoded, 'read_as');
    final Object? deed = decoded['deed'];
    final Object? told = decoded['told'];
    final Object? intention = decoded['intention'];
    final Understood read = Understood(
      readAs: readAs,
      deed: deed is Map<String, dynamic> ? Deed.parse(jsonEncode(deed)) : null,
      told: told is Map<String, dynamic> ? Told.parse(jsonEncode(told)) : null,
      intention: intention is Map<String, dynamic>
          ? IntentionRead.from(intention)
          : null,
    );
    if (readAs.isEmpty ||
        (read.deed == null && read.told == null && read.intention == null)) {
      return null;
    }
    return read;
  }

  /// The model's reading in plain words - *done with chem lab* - shown under
  /// the answer, so the reader sees what was understood.
  final String readAs;

  /// A change to the day, offered for one tap.
  final Deed? deed;

  /// An answer about the day.
  final Told? told;

  /// Something to remember, offered for the list.
  final IntentionRead? intention;
}

/// A job read from typed words (ADR-0157). From `brain_job_with`.
class Job {
  const Job({
    required this.kind,
    required this.steps,
    this.helper = '',
    this.channel,
    this.to,
    this.subject,
    this.body,
    this.title,
    this.starts,
    this.minutes,
    this.hour,
    this.minute,
    this.seconds,
    this.label,
    this.place,
    this.who,
    this.number,
  });

  static Job? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    final Map<String, dynamic> m = decoded;
    return Job(
      kind: _str(m, 'kind'),
      helper: _str(m, 'helper'),
      steps: <String>[
        for (final Object? s in (m['steps'] as List?) ?? const <Object?>[])
          if (s is String) s,
      ],
      channel: m['channel'] as String?,
      to: m['to'] as String?,
      subject: m['subject'] as String?,
      body: m['body'] as String?,
      title: m['title'] as String?,
      starts: _instant(m['starts_ms']),
      // Numbers, or null when the kind has none. (`_maybe` reads text only:
      // used here it dropped an event's length, and the card said 60.)
      minutes: (m['minutes'] as num?)?.toInt(),
      hour: (m['hour'] as num?)?.toInt(),
      minute: (m['minute'] as num?)?.toInt(),
      seconds: (m['seconds'] as num?)?.toInt(),
      label: m['label'] as String?,
      place: m['place'] as String?,
      who: m['who'] as String?,
      number: m['number'] as String?,
    );
  }

  /// `draft`, `event`, `plan`, and since ADR-0186 the phone's own things:
  /// `alarm`, `timer`, `directions`, `call`.
  final String kind;

  /// Who did it: `Writer` for a draft, `Planner` otherwise. Empty from an
  /// older core.
  final String helper;

  /// What was done to get here, after the fact.
  final List<String> steps;

  /// For a draft: `email` or `message`.
  final String? channel;
  final String? to;
  final String? subject;
  final String? body;

  /// For an event.
  final String? title;
  final DateTime? starts;
  final int? minutes;

  /// For an alarm: the local hour (0-23) and minute.
  final int? hour;
  final int? minute;

  /// For a timer: how long.
  final int? seconds;

  /// What an alarm or a timer is for; may be empty.
  final String? label;

  /// For directions: where to, as said.
  final String? place;

  /// For a call: who, as said, and the digits when a number was said.
  final String? who;
  final String? number;
}

/// Replies that fit a shared message (ADR-0157). From `brain_replies`.
class ReplyChoices {
  const ReplyChoices({
    required this.kind,
    required this.choices,
    required this.toDo,
    this.when,
    this.task,
    this.due,
    this.starts,
  });

  static ReplyChoices? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    final Map<String, dynamic> m = decoded;
    return ReplyChoices(
      kind: _str(m, 'kind'),
      choices: <String>[
        for (final Object? s in (m['choices'] as List?) ?? const <Object?>[])
          if (s is String) s,
      ],
      toDo: m['to_do'] == true,
      when: m['when'] as String?,
      task: m['task'] as String?,
      due: _instant(m['due_ms']),
      starts: _instant(m['starts_ms']),
    );
  }

  /// `meeting`, `request`, `question`, `thanks` or `note`.
  final String kind;
  final List<String> choices;

  /// Whether it asks for something to put on the list.
  final bool toDo;

  /// The time it names, as written.
  final String? when;

  /// What it asks for, as a line for the list, when it asks.
  final String? task;

  /// When that is wanted by, when it says.
  final DateTime? due;

  /// When a meeting it asks for starts, when it says a time.
  final DateTime? starts;
}

/// The scroll watch (ADR-0157). From `brain_scroll_watch`.
class ScrollWatch {
  const ScrollWatch({
    required this.on,
    required this.minutes,
    required this.apps,
    this.quietFrom = 23 * 60,
    this.quietTo = 7 * 60,
  });

  static const ScrollWatch off = ScrollWatch(
    on: false,
    minutes: 0,
    apps: <String>[],
  );

  static ScrollWatch parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return off;
    final Map<String, dynamic> m = decoded;
    return ScrollWatch(
      on: m['on'] == true,
      minutes: _int(m, 'minutes'),
      apps: <String>[
        for (final Object? s in (m['apps'] as List?) ?? const <Object?>[])
          if (s is String) s,
      ],
      quietFrom: _maybe(m, 'quiet_from') == null
          ? 23 * 60
          : _int(m, 'quiet_from'),
      quietTo: _maybe(m, 'quiet_to') == null ? 7 * 60 : _int(m, 'quiet_to'),
    );
  }

  final bool on;
  final int minutes;
  final List<String> apps;

  /// Bedtime and waking, local minutes after midnight: nothing is said
  /// between them.
  final int quietFrom;
  final int quietTo;
}

/// The week ahead (ADR-0159): seven days the core planned, today first.
class WeekAhead {
  const WeekAhead({required this.said, required this.days});

  static const WeekAhead none = WeekAhead(said: '', days: <DayAhead>[]);

  factory WeekAhead.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return WeekAhead(
      said: _maybe(m, 'said') ?? '',
      days: <DayAhead>[
        for (final Object? row in _list(m['days']))
          if (row is Map<String, dynamic>) DayAhead.from(row),
      ],
    );
  }

  /// One sentence for the week, the core's.
  final String said;

  /// Seven days, today first.
  final List<DayAhead> days;
}

/// One day ahead: its strip, what is due, and its line.
class DayAhead {
  const DayAhead({
    required this.weekday,
    required this.date,
    required this.today,
    required this.line,
    required this.due,
    required this.load,
    required this.stretches,
    this.work = const <Stretch>[],
  });

  factory DayAhead.from(Map<String, dynamic> m) => DayAhead(
    weekday: _maybe(m, 'weekday') ?? '',
    date: _int(m, 'date'),
    today: m['today'] == true,
    line: _maybe(m, 'line') ?? '',
    due: <String>[
      for (final Object? d in _list(m['due']))
        if (d is String) d,
    ],
    load: _int(m, 'load'),
    stretches: <Stretch>[
      for (final Object? row in _list(m['stretches']))
        if (row is Map<String, dynamic>) Stretch.from(row),
    ],
    work: <Stretch>[
      for (final Object? row in _list(m['work']))
        if (row is Map<String, dynamic>)
          Stretch(
            kind: 'work',
            start: _int(row, 'start'),
            minutes: _int(row, 'minutes'),
          ),
    ],
  );

  /// "Mon".
  final String weekday;

  /// The day of the month.
  final int date;
  final bool today;

  /// The core's line for the day.
  final String line;

  /// What falls due that day.
  final List<String> due;

  /// The minutes it holds.
  final int load;

  final List<Stretch> stretches;

  /// Its work hours, cut to the day (ADR-0192), kind `work`. Never in
  /// [load] or [stretches]: work is when the day happens, not what it holds.
  final List<Stretch> work;
}

/// One block of a day ahead, in local minutes past midnight.
class Stretch {
  const Stretch({
    required this.kind,
    required this.start,
    required this.minutes,
  });

  factory Stretch.from(Map<String, dynamic> m) => Stretch(
    kind: _maybe(m, 'kind') ?? '',
    start: _int(m, 'start'),
    minutes: _int(m, 'minutes'),
  );

  final String kind;
  final int start;
  final int minutes;
}

/// Your things (ADR-0159): what the reader kept, counted by kind, the dates
/// found in it that are still ahead, and the newest things.
class ThingsView {
  const ThingsView({
    required this.notes,
    required this.pictures,
    required this.links,
    required this.documents,
    required this.fresh,
    required this.found,
    required this.recent,
  });

  static const ThingsView none = ThingsView(
    notes: 0,
    pictures: 0,
    links: 0,
    documents: 0,
    fresh: 0,
    found: <FoundThing>[],
    recent: <RecentThing>[],
  );

  factory ThingsView.parse(String json) {
    final Map<String, dynamic> m = _obj(json);
    return ThingsView(
      notes: _int(m, 'notes'),
      pictures: _int(m, 'pictures'),
      links: _int(m, 'links'),
      documents: _int(m, 'documents'),
      fresh: _int(m, 'new'),
      found: <FoundThing>[
        for (final Object? row in _list(m['found']))
          if (row is Map<String, dynamic>) FoundThing.from(row),
      ],
      recent: <RecentThing>[
        for (final Object? row in _list(m['recent']))
          if (row is Map<String, dynamic>) RecentThing.from(row),
      ],
    );
  }

  final int notes;
  final int pictures;
  final int links;
  final int documents;

  /// Kept and not yet looked at.
  final int fresh;
  final List<FoundThing> found;
  final List<RecentThing> recent;
}

/// A date found in something kept.
class FoundThing {
  const FoundThing({
    required this.title,
    required this.said,
    required this.from,
    required this.start,
    this.note,
    this.capture,
  });

  factory FoundThing.from(Map<String, dynamic> m) => FoundThing(
    title: _maybe(m, 'title') ?? '',
    said: _maybe(m, 'said') ?? '',
    from: _maybe(m, 'from') ?? '',
    start: DateTime.fromMillisecondsSinceEpoch(_int(m, 'start_ms')),
    note: _maybe(m, 'note'),
    capture: _maybe(m, 'capture'),
  );

  final String title;

  /// When, as written.
  final String said;

  /// Where it was found, worded by the core.
  final String from;
  final DateTime start;
  final String? note;
  final String? capture;
}

/// One of the newest things kept.
class RecentThing {
  const RecentThing({
    required this.title,
    required this.kind,
    required this.at,
    this.note,
    this.capture,
  });

  factory RecentThing.from(Map<String, dynamic> m) => RecentThing(
    title: _maybe(m, 'title') ?? '',
    kind: _maybe(m, 'kind') ?? '',
    at: DateTime.fromMillisecondsSinceEpoch(_int(m, 'at_ms')),
    note: _maybe(m, 'note'),
    capture: _maybe(m, 'capture'),
  );

  final String title;

  /// "Note", "Screenshot", "PDF", "Page", "Video".
  final String kind;
  final DateTime at;
  final String? note;
  final String? capture;
}

/// One session in a skill's journal (ADR-0159).
class JournalEntry {
  const JournalEntry({
    required this.at,
    required this.minutes,
    this.focus,
    this.next,
    this.lesson,
    this.lessonTitle,
  });

  factory JournalEntry.from(Map<String, dynamic> m) => JournalEntry(
    at: _instant(m['at_ms']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    minutes: _int(m, 'minutes'),
    focus: _maybe(m, 'focus'),
    next: _maybe(m, 'next'),
    lesson: _maybe(m, 'lesson'),
    lessonTitle: _maybe(m, 'lesson_title'),
  );

  final DateTime at;
  final int minutes;

  /// What it worked on.
  final String? focus;

  /// What it said to work on next time.
  final String? next;

  /// The saved lesson counted as this practice, and its title.
  final String? lesson;
  final String? lessonTitle;
}

/// What one call into the core has cost on this phone (ADR-0160).
class CoreCost {
  const CoreCost({
    required this.call,
    required this.calls,
    required this.totalUs,
    required this.maxUs,
  });

  /// The call's name at the boundary: `day_with`, `append`, `open`.
  final String call;

  /// How many times it ran.
  final int calls;

  /// The time all of those runs took, in microseconds.
  final int totalUs;

  /// The slowest single run, in microseconds.
  final int maxUs;

  /// The table, costliest first; empty when it cannot be read.
  static List<CoreCost> parseAll(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      return const <CoreCost>[];
    }
    if (decoded is! List) return const <CoreCost>[];
    return <CoreCost>[
      for (final Object? row in decoded)
        if (row is Map)
          CoreCost(
            call: row['call'] is String ? row['call'] as String : '',
            calls: row['calls'] is num ? (row['calls'] as num).toInt() : 0,
            totalUs: row['total_us'] is num
                ? (row['total_us'] as num).toInt()
                : 0,
            maxUs: row['max_us'] is num ? (row['max_us'] as num).toInt() : 0,
          ),
    ];
  }
}
