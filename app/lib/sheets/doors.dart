/// Every place Ask's *Go to* offers, as a door (ADR-0155, cut to thirteen by
/// ADR-0197).
///
/// The one sentence: **where is the thing I want to do?**
///
/// ADR-0154 put some forty places on a sheet behind an *All* button; the
/// owner found that cartoonish and asked for the button to go (6 Nov 2026:
/// *"remove that everything/ all button from navigation bar just make
/// things we already have easy to navigate and use"*). So **Ask finds the
/// places**: typing *gym*, *map* or *settings* in + Ask offers the place
/// under the box, one tap away (`sheets/plus.dart`).
///
/// On 7 Dec 2026 the owner asked for the app to be easier (`q-simple-lovely`)
/// and approved a drawing that cut the 34 doors to about a dozen: three had
/// repeated the bar's tabs, thirteen sat inside another door, six were
/// Settings groups. Thirteen are left, one flat list, each a different
/// place; after them, Settings' own rows, so what was cut stays one search
/// away as the row that holds it.
///
/// Every door opens what already existed; nothing is decided here.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../shell/navbar.dart';
import '../shell/shell.dart';
import 'capture.dart';
import 'card.dart';
import 'health.dart';
import 'letter.dart';
import 'money.dart';
import 'life.dart';
import 'party.dart';
import 'practice.dart';
import 'skill_form.dart' show showSkillForm;
import 'roadmaps.dart';
import 'settings.dart';
import 'tasks.dart';
import 'week.dart';

/// The two doors only the app's root can open: the Atlas, a room built over
/// the core's live view, and Review, a mode run from today's sitting.
@immutable
class RootDoors {
  const RootDoors({required this.atlas, required this.review});

  final void Function(BuildContext context) atlas;
  final void Function(BuildContext context) review;
}

/// One door: a name, the words it is also found by, and what it opens.
@immutable
class Door {
  const Door({
    required this.name,
    required this.open,
    this.also = '',
    this.room,
  });

  /// The name Go to shows. Short: eighteen characters at most.
  final String name;

  /// Other words a reader might search for it by - among them every name
  /// the place had before ADR-0197, so an old word still finds it.
  final String also;

  /// For a row of Settings, the room it is in, shown beside its name; null
  /// for a door of its own.
  final String? room;

  final void Function(BuildContext context) open;

  /// Whether every word of [query] is in the name or the other words.
  bool matches(String query) {
    final String hay = '$name $also'.toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((String w) => w.isNotEmpty)
        .every(hay.contains);
  }
}

/// Goes to a destination, closing any sheet first: a destination is not
/// opened over anything.
void Function(BuildContext) goTo(Dest d) => (BuildContext context) {
  final ShellScope shell = ShellScope.of(context);
  while (shell.dismissTop()) {}
  shell.go(d);
};

/// The thirteen doors, in the order ADR-0197 lists them, and the skills
/// the reader keeps as doors of their own after Add a skill.
List<Door> allDoors(CoreView? view, RootDoors doors) {
  final List<SkillStanding> skills =
      view?.practice.skills ?? const <SkillStanding>[];
  return <Door>[
    const Door(
      name: 'To do',
      also:
          'your list things to do something to do tasks todo reminders '
          'reminder',
      open: showTasks,
    ),
    const Door(
      name: 'Timetable',
      also:
          'classes and gym your week class exercise attendance marks grades '
          'sgpa courses shifts coaching next three months quarter semester '
          'import calendar',
      open: showLife,
    ),
    const Door(
      name: 'Money',
      also: 'spending spent budget expenses rupees',
      open: showMoney,
    ),
    const Door(
      name: 'Food and water',
      also: 'water glasses meals breakfast lunch dinner health food',
      open: showHealth,
    ),
    const Door(
      name: 'Look back',
      also: 'week in review your week sunday stats how the week went',
      open: showWeek,
    ),
    Door(name: 'Review', also: 'cards recall revise due', open: doors.review),
    Door(
      name: 'Atlas',
      also: 'map sky what i know concepts',
      open: doors.atlas,
    ),
    if (view != null)
      Door(
        name: 'Roadmaps',
        also: 'exams syllabi syllabus gmat gre cat choose follow path',
        open: (BuildContext c) => showRoadmaps(c, view),
      ),
    Door(
      name: 'Add a skill',
      also: 'practice hours goated 10000 guitar code skills',
      open: (BuildContext c) => showSkillForm(c),
    ),
    for (final SkillStanding s in skills.take(5))
      Door(
        name: s.name,
        also: 'skill practice hours ${s.level}',
        open: (BuildContext c) => showSkill(c, s.skill),
      ),
    const Door(
      name: 'Keep something',
      also:
          'capture add note photo screenshot pdf link import say it speak '
          'voice dictate record a room lecture listen audio',
      open: showCapture,
    ),
    Door(
      name: 'Make a card',
      also: 'flashcard question answer',
      open: (BuildContext c) => showCardMaker(c),
    ),
    Door(
      name: 'Study together',
      also: 'friends party group circle',
      open: (BuildContext c) => showParty(c),
    ),
    Door(
      name: 'Settings',
      also: 'preferences options',
      open: (BuildContext c) => showSettings(c),
    ),
  ];
}

/// Settings' rooms and rows as doors into Settings (ADR-0197): each room
/// whose title the words name, then each row of Settings' own index they
/// find, opening the room that holds it.
List<Door> settingsDoors(String query, [CoreView? view]) {
  final String q = query.toLowerCase();
  // A room by the title it shows: the assistant's room is the name the
  // reader gave it, and is still found as *your assistant*.
  String room(SettingsGroup g) => view == null ? g.heading : g.title(view);
  return <Door>[
    for (final SettingsGroup g in SettingsGroup.values)
      if (Door(name: room(g), also: g.heading, open: (_) {}).matches(q))
        Door(
          name: room(g),
          room: 'Settings',
          open: (BuildContext c) => showSettings(c, at: g),
        ),
    for (final (String name, SettingsGroup g, String _) in settingsFound(q))
      Door(
        name: name,
        room: room(g),
        open: (BuildContext c) => showSettings(c, at: g),
      ),
  ];
}

/// Where an answer about the day can be seen whole (ADR-0163), keyed by the
/// place word the core names in it (`Told.door`): the words for the link and
/// what it opens. Keyed by that word and not by a door's name (ADR-0197), so
/// cutting or renaming a door cannot drop Ask's link. Null for a word the
/// app has no place for.
(String, void Function(BuildContext))? placeFor(
  String? word,
  RootDoors doors,
) => switch (word) {
  'today' => ('Open Today', goTo(Dest.today)),
  'week' => ('See it on Today', goTo(Dest.today)),
  'list' => ('Open To do', showTasks),
  'courses' => ('Open your timetable', showLife),
  'practice' => ('Open your skills on Path', goTo(Dest.path)),
  'path' => ('Open Path', goTo(Dest.path)),
  'review' => ('Begin review', doors.review),
  'money' => ('Open your money', showMoney),
  'letter' => ('Read the whole letter', showLetter),
  'health' => ('Open food and water', showHealth),
  _ => null,
};

/// What Go to offers for the words: the doors they find, then Settings'
/// rooms and rows, each name once, at most [limit]. Nothing for fewer than
/// two letters: one letter matches half the app.
List<Door> doorsFound(
  CoreView? view,
  RootDoors doors,
  String query, {
  int limit = 3,
}) {
  final String q = query.trim();
  if (q.length < 2) return const <Door>[];
  final Set<String> seen = <String>{};
  return <Door>[
    for (final Door d in allDoors(view, doors))
      if (d.matches(q) && seen.add(d.name)) d,
    for (final Door d in settingsDoors(q, view))
      if (seen.add(d.name)) d,
  ].take(limit).toList();
}
