/// Every place in the app, as a door Ask can offer (ADR-0155, after
/// ADR-0154).
///
/// The one sentence: **where is the thing I want to do?**
///
/// Saekhi has some forty places - the list, classes and the gym, the next
/// three months, a look back, Study mode, a skill, the connectors - and most
/// are reached one way. ADR-0154 put them all on a sheet behind an *All*
/// button; the owner found that cartoonish and asked for the button to go
/// (6 Nov 2026: *"remove that everything/ all button from navigation bar
/// just make things we already have easy to navigate and use"*). So the
/// doors stay, and **Ask finds them**: typing *gym*, *map* or *settings*
/// in Ask offers the place above the box, one tap away (`screens/chat.dart`).
/// No new button, no new screen.
///
/// Every door opens what already existed; nothing is decided here.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../shell/navbar.dart';
import '../shell/shell.dart';
import 'assistant.dart';
import 'devices.dart';
import 'capture.dart';
import 'card.dart';
import 'health.dart';
import 'letter.dart';
import 'money.dart';
import 'focus.dart';
import 'life.dart';
import 'listen.dart';
import 'look_back.dart';
import 'party.dart';
import 'practice.dart';
import 'quarterly.dart';
import 'roadmaps.dart';
import 'settings.dart';
import 'share.dart';
import 'speak.dart';
import 'tasks.dart';
import 'week.dart';
import 'words.dart';
import 'yours.dart';

/// The two doors only the app's root can open: the Atlas, a room built over
/// the core's live view, and Review, a mode run from today's sitting.
@immutable
class RootDoors {
  const RootDoors({required this.atlas, required this.review});

  final void Function(BuildContext context) atlas;
  final void Function(BuildContext context) review;
}

/// One door: a name, its tile, the words it is also found by, and what it
/// opens.
@immutable
class Door {
  const Door({
    required this.name,
    required this.glyph,
    required this.hue,
    required this.open,
    this.also = '',
  });

  /// The name under the tile. Short: two lines at most, under a 52pt tile.
  final String name;
  final GlyphSpec glyph;
  final Hue hue;

  /// Other words a reader might search for it by.
  final String also;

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

/// A folder of doors under one heading.
@immutable
class Folder {
  const Folder(this.name, this.doors);

  final String name;
  final List<Door> doors;
}

/// Goes to a destination, closing any sheet first: a destination is not
/// opened over anything.
void Function(BuildContext) goTo(Dest d) => (BuildContext context) {
  final ShellScope shell = ShellScope.of(context);
  while (shell.dismissTop()) {}
  shell.go(d);
};

/// Every folder, in the order a day runs: the day itself, what comes in,
/// what is learned, what is practised, who and what it connects to, and how
/// it is set up. The skills the reader keeps are doors of their own.
List<Folder> allDoors(CoreView? view, RootDoors doors) {
  final List<SkillStanding> skills =
      view?.practice.skills ?? const <SkillStanding>[];
  return <Folder>[
    Folder('Your day', <Door>[
      Door(
        name: 'Today',
        glyph: Glyphs.today,
        hue: Hue.blue,
        also: 'plan now next home',
        open: goTo(Dest.today),
      ),
      Door(
        name: 'Your list',
        glyph: Glyphs.list,
        hue: Hue.coral,
        also: 'tasks to do todo reminders',
        open: showTasks,
      ),
      Door(
        name: 'Food and water',
        glyph: Glyphs.drop,
        hue: Hue.cyan,
        also: 'water glasses meals breakfast lunch dinner health food',
        open: showHealth,
      ),
      Door(
        name: 'Your letter',
        glyph: Glyphs.page,
        hue: Hue.violet,
        also: 'month monthly letter october november look back',
        open: showLetter,
      ),
      Door(
        name: 'Money',
        glyph: Glyphs.tag,
        hue: Hue.green,
        also: 'spending spent budget expenses rupees',
        open: showMoney,
      ),
      Door(
        name: 'Classes and gym',
        glyph: Glyphs.calendar,
        hue: Hue.blue,
        also: 'week timetable exercise attendance marks grades',
        open: showLife,
      ),
      Door(
        name: 'Next three months',
        glyph: Glyphs.months,
        hue: Hue.indigo,
        also: 'quarter semester timetable import calendar',
        open: (BuildContext c) => showQuarterly(c),
      ),
      Door(
        name: 'Week in review',
        glyph: Glyphs.bars,
        hue: Hue.cyan,
        also: 'sunday look back stats',
        open: showWeek,
      ),
      Door(
        name: 'Look back',
        glyph: Glyphs.moon,
        hue: Hue.indigo,
        also: 'evening mood how today went',
        open: showLookBack,
      ),
      Door(
        name: 'Study mode',
        glyph: Glyphs.focus,
        hue: Hue.teal,
        also: 'focus quiet do not disturb',
        open: (BuildContext c) => showFocusConsent(c),
      ),
    ]),
    Folder('Keep', <Door>[
      Door(
        name: 'Keep something',
        glyph: Glyphs.plus,
        hue: Hue.pink,
        also: 'capture add note photo screenshot pdf link import',
        open: showCapture,
      ),
      Door(
        name: 'Say it',
        glyph: Glyphs.voice,
        hue: Hue.pink,
        also: 'speak voice dictate',
        open: showSpeak,
      ),
      Door(
        name: 'Record a room',
        glyph: Glyphs.wave,
        hue: Hue.coral,
        also: 'lecture class listen audio',
        open: showListen,
      ),
      Door(
        name: 'What you kept',
        glyph: Glyphs.inbox,
        hue: Hue.orange,
        also: 'desk notes saved library read inbox',
        open: goTo(Dest.you),
      ),
      Door(
        name: 'Words to watch',
        glyph: Glyphs.tag,
        hue: Hue.violet,
        also: 'listen for keywords',
        open: showWords,
      ),
      Door(
        name: 'Make a card',
        glyph: Glyphs.cards,
        hue: Hue.violet,
        also: 'flashcard question answer',
        open: (BuildContext c) => showCardMaker(c),
      ),
    ]),
    Folder('Learn', <Door>[
      Door(
        name: 'Review',
        glyph: Glyphs.review,
        hue: Hue.violet,
        also: 'cards recall revise due',
        open: doors.review,
      ),
      Door(
        name: 'Path',
        glyph: Glyphs.path,
        hue: Hue.green,
        also: 'grow roadmap syllabus progress skills goals courses',
        open: goTo(Dest.path),
      ),
      Door(
        name: 'Atlas',
        glyph: Glyphs.map,
        hue: Hue.indigo,
        also: 'map sky what i know concepts',
        open: doors.atlas,
      ),
      if (view != null)
        Door(
          name: 'Roadmaps',
          glyph: Glyphs.path,
          hue: Hue.teal,
          also: 'exams syllabi gmat gre cat choose follow',
          open: (BuildContext c) => showRoadmaps(c, view),
        ),
      Door(
        name: 'Your own topics',
        glyph: Glyphs.star,
        hue: Hue.orange,
        also: 'yours own subjects',
        open: showYours,
      ),
    ]),
    Folder('Practise', <Door>[
      for (final SkillStanding s in skills.take(5))
        Door(
          name: s.name,
          glyph: Glyphs.flame,
          hue: Hue.orange,
          also: 'skill practice hours ${s.level}',
          open: (BuildContext c) => showSkill(c, s.skill),
        ),
      Door(
        name: 'Add a skill',
        glyph: Glyphs.plus,
        hue: Hue.orange,
        also: 'practice hours goated 10000 guitar code',
        open: (BuildContext c) => showSkillForm(c),
      ),
      Door(
        name: 'Study together',
        glyph: Glyphs.people,
        hue: Hue.pink,
        also: 'friends party group circle',
        open: (BuildContext c) => showParty(c),
      ),
      if (view != null)
        Door(
          name: 'Share your card',
          glyph: Glyphs.share,
          hue: Hue.cyan,
          also: 'send image friend',
          open: (BuildContext c) => showShareCard(c, view),
        ),
    ]),
    Folder('Connect', <Door>[
      Door(
        name: 'Your own AI',
        glyph: SettingsGroup.ai.glyph,
        hue: SettingsGroup.ai.hue,
        also: 'key model provider gemini openai claude grok',
        open: showAssistant,
      ),
      Door(
        name: 'Connectors',
        glyph: SettingsGroup.connectors.glyph,
        hue: SettingsGroup.connectors.hue,
        also: 'chatgpt claude apps lend',
        open: (BuildContext c) => showSettings(c, at: SettingsGroup.connectors),
      ),
      Door(
        name: 'Your devices',
        glyph: Glyphs.window,
        hue: Hue.cyan,
        also: 'browser extension chrome pair phone tablet laptop join sync',
        open: showDevices,
      ),
      Door(
        name: 'Privacy',
        glyph: SettingsGroup.signals.glyph,
        hue: SettingsGroup.signals.hue,
        also: 'signals permissions screen time sleep calendar clipboard',
        open: (BuildContext c) => showSettings(c, at: SettingsGroup.signals),
      ),
    ]),
    Folder('Set up', <Door>[
      Door(
        name: 'Settings',
        glyph: Glyphs.gear,
        hue: Hue.graphite,
        also: 'preferences options',
        open: (BuildContext c) => showSettings(c),
      ),
      Door(
        name: 'Your rhythm',
        glyph: SettingsGroup.rhythm.glyph,
        hue: SettingsGroup.rhythm.hue,
        also: 'routine wake sleep hours rules',
        open: (BuildContext c) => showSettings(c, at: SettingsGroup.rhythm),
      ),
      Door(
        name: 'Look and voice',
        glyph: SettingsGroup.look.glyph,
        hue: SettingsGroup.look.hue,
        also: 'theme dark light dusk text size',
        open: (BuildContext c) => showSettings(c, at: SettingsGroup.look),
      ),
      Door(
        name: 'Ways in',
        glyph: SettingsGroup.ways.glyph,
        hue: SettingsGroup.ways.hue,
        also: 'share folder screenshots tile clipboard',
        open: (BuildContext c) => showSettings(c, at: SettingsGroup.ways),
      ),
      Door(
        name: 'Your data',
        glyph: SettingsGroup.data.glyph,
        hue: SettingsGroup.data.hue,
        also: 'export backup delete',
        open: (BuildContext c) => showSettings(c, at: SettingsGroup.data),
      ),
    ]),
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
  'review' => ('Begin review', doors.review),
  'money' => ('Open your money', showMoney),
  'letter' => ('Read the whole letter', showLetter),
  'health' => ('Open food and water', showHealth),
  _ => null,
};

/// The doors the words find, each once, at most [limit]. Nothing for
/// fewer than two letters: one letter matches half the app.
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
    for (final Folder f in allDoors(view, doors))
      for (final Door d in f.doors)
        if (d.matches(q) && seen.add(d.name)) d,
  ].take(limit).toList();
}
