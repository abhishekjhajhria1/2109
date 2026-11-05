/// Everything: every place in the app on one sheet, like a phone's app
/// drawer (ADR-0154).
///
/// The one sentence: **where is the thing I want to do?**
///
/// The owner, 5 Nov 2026: *"can we make app more easily navigate able rn we
/// have kept wayy too minimal ... let's take inspiration from apple's app
/// drawer and other apps in market"*. Saekhi had grown some forty doors -
/// Tasks, the week, the three months, a look back, Study mode, a skill, the
/// connectors, the reader's own AI - and most were a row on one screen, a
/// button in one sheet, or a group three levels into Settings. Hidden
/// navigation is found about half as often as visible navigation (Nielsen
/// Norman Group, 2016); a door nobody finds is a feature nobody has.
///
/// So this sheet does what iOS's App Library does: **search at the top**,
/// **what is useful right now** under it, then **every door in folders**,
/// each a coloured tile with its name (`design/hue.dart`). It rises from the
/// bar's All button, or a swipe up from the bar.
///
/// ## What it is not
///
/// - **Not a fifth destination.** It holds no state of its own and nothing is
///   decided here; every tile opens the sheet, room or destination that
///   already existed, exactly as the row elsewhere does.
/// - **Not a guess about the reader.** *Right now* holds only what the core
///   can prove - cards due, a practice clock running, things on the list,
///   things kept to read - each with its own number. A day with none of them
///   draws no *Right now* at all.
/// - **Not a list of what you cannot have.** Every tile opens something real
///   on day one (ADR-0071).
///
/// Opened sheets stack on it, so closing one comes back here - as a phone
/// comes back to its App Library - and a destination closes it.
library;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/practice_clock.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../screens/chat.dart' show AskScreen;
import '../shell/navbar.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'assistant.dart';
import 'browser.dart';
import 'capture.dart';
import 'card.dart';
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
class EverythingDoors {
  const EverythingDoors({required this.atlas, required this.review});

  final void Function(BuildContext context) atlas;
  final void Function(BuildContext context) review;
}

/// Opens Everything over whatever is showing.
void showEverything(BuildContext context, EverythingDoors doors) {
  ShellScope.of(context).pushSheet(
    (BuildContext c) => Everything(doors: doors, view: CoreHost.maybeOf(c)),
  );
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
    this.note,
  });

  /// The name under the tile. Short: two lines at most, under a 52pt tile.
  final String name;
  final GlyphSpec glyph;
  final Hue hue;

  /// Other words a reader might search for it by.
  final String also;

  /// A fact under the name, from the core - only in *Right now*.
  final String? note;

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

/// Goes to a destination, closing this sheet first: a destination is not
/// opened over anything.
void Function(BuildContext) _go(Dest d) => (BuildContext context) {
  final ShellScope shell = ShellScope.of(context);
  shell.dismissTop();
  shell.go(d);
};

/// Every folder, in the order a day runs: the day itself, what comes in,
/// what is learned, what is practised, who and what it connects to, and how
/// it is set up. The skills the reader keeps are doors of their own.
List<Folder> everythingFolders(CoreView? view, EverythingDoors doors) {
  final List<SkillStanding> skills =
      view?.practice.skills ?? const <SkillStanding>[];
  return <Folder>[
    Folder('Your day', <Door>[
      Door(
        name: 'Today',
        glyph: Glyphs.today,
        hue: Hue.blue,
        also: 'plan now next home',
        open: _go(Dest.today),
      ),
      Door(
        name: 'Your list',
        glyph: Glyphs.list,
        hue: Hue.coral,
        also: 'tasks to do todo reminders',
        open: showTasks,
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
        open: _go(Dest.you),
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
        name: 'Your path',
        glyph: Glyphs.path,
        hue: Hue.green,
        also: 'roadmap syllabus progress',
        open: _go(Dest.path),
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
      Door(
        name: 'Ask',
        glyph: Glyphs.ask,
        hue: Hue.indigo,
        also: 'question chat search ai',
        open: _go(Dest.ask),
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
        name: 'Your browser',
        glyph: Glyphs.window,
        hue: Hue.cyan,
        also: 'extension chrome pair laptop',
        open: showBrowser,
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
        also: 'routine wake sleep hours',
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

/// What is useful now, from what the core can prove: cards due, the clock
/// running, the list, what waits to be read. Empty on a day with none.
List<Door> rightNow(CoreView? view, EverythingDoors doors, {Running? running}) {
  if (view == null) return const <Door>[];
  final int due = view.today.dueCards;
  final int open = view.tasks.open.length;
  final int toRead = view.library.inbox.length;
  return <Door>[
    if (running != null)
      Door(
        name: running.name.isEmpty ? 'Practice' : running.name,
        glyph: Glyphs.flame,
        hue: Hue.orange,
        note: 'Running',
        open: (BuildContext c) => showSkill(c, running.skill),
      ),
    if (due > 0)
      Door(
        name: 'Review',
        glyph: Glyphs.review,
        hue: Hue.violet,
        note: '$due due',
        open: doors.review,
      ),
    if (open > 0)
      Door(
        name: 'Your list',
        glyph: Glyphs.list,
        hue: Hue.coral,
        note: '$open open',
        open: showTasks,
      ),
    if (toRead > 0)
      Door(
        name: 'To read',
        glyph: Glyphs.inbox,
        hue: Hue.orange,
        note: '$toRead kept',
        open: _go(Dest.you),
      ),
  ];
}

/// The sheet.
class Everything extends StatefulWidget {
  const Everything({super.key, required this.doors, this.view});

  final EverythingDoors doors;

  /// The core's view when opened; the sheet re-reads it as it changes.
  final CoreView? view;

  @override
  State<Everything> createState() => _EverythingState();
}

class _EverythingState extends State<Everything> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _ask(BuildContext context, String said) {
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    shell.go(Dest.ask);
    AskScreen.handed.value = said;
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView? view = CoreHost.maybeOf(context) ?? widget.view;
    final List<Folder> folders = everythingFolders(view, widget.doors);
    final String q = _query.text.trim();

    return Sheet(
      tall: true,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(M.margin, 0, M.margin, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                'Everything',
                style: Typo.title(context).copyWith(color: p.ink),
              ),
            ),
            const SizedBox(height: 12),
            _Search(
              controller: _query,
              onChanged: () => setState(() {}),
              onSubmit: () {
                final List<Door> found = _found(folders, q);
                if (found.length == 1) {
                  found.single.open(context);
                } else if (found.isEmpty && q.isNotEmpty) {
                  _ask(context, q);
                }
              },
            ),
          ],
        ),
      ),
      child: q.isEmpty
          ? ValueListenableBuilder<Running?>(
              valueListenable: PracticeClock.running,
              builder: (BuildContext context, Running? running, _) {
                final List<Door> now = rightNow(
                  view,
                  widget.doors,
                  running: running,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (now.isNotEmpty)
                      _FolderPane(name: 'Right now', doors: now),
                    for (final Folder f in folders)
                      if (f.doors.isNotEmpty)
                        _FolderPane(name: f.name, doors: f.doors),
                  ],
                );
              },
            )
          : _Results(
              found: _found(folders, q),
              query: q,
              onAsk: () => _ask(context, q),
            ),
    );
  }

  /// Every door the words find, each once.
  static List<Door> _found(List<Folder> folders, String q) {
    final Set<String> seen = <String>{};
    return <Door>[
      for (final Folder f in folders)
        for (final Door d in f.doors)
          if (d.matches(q) && seen.add(d.name)) d,
    ];
  }
}

/// The field at the top: a lens, the words, nothing else.
class _Search extends StatelessWidget {
  const _Search({
    required this.controller,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Writing(
    controller: controller,
    hint: 'Search everything',
    lead: Glyphs.search,
    action: TextInputAction.search,
    capitalization: TextCapitalization.none,
    onChanged: (_) => onChanged(),
    onSubmitted: (_) => onSubmit(),
  );
}

/// What a search found, in one grid, and asking Saekhi beneath it - the
/// words were maybe a question, not a place.
class _Results extends StatelessWidget {
  const _Results({
    required this.found,
    required this.query,
    required this.onAsk,
  });

  final List<Door> found;
  final String query;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 2),
            child: Text(
              'No place in Saekhi is called that.',
              style: Typo.body.copyWith(color: p.inkSoft),
            ),
          )
        else
          _FolderPane(name: 'Found', doors: found),
        AppRow(
          leading: HueTile(hue: Hue.indigo, glyph: Glyphs.ask),
          title: 'Ask “$query”',
          subtitle: 'Answered from your day and what you kept',
          onTap: onAsk,
        ),
      ],
    );
  }
}

/// A folder: a pane with its name and its doors in a grid, as the App
/// Library draws one. Columns follow the room and the text size: four on a
/// phone at the usual size, two at 200%.
class _FolderPane extends StatelessWidget {
  const _FolderPane({required this.name, required this.doors});

  final String name;
  final List<Door> doors;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool solid = MediaQuery.highContrastOf(context);
    final double k = drawScale(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          // A lighter pane on the sheet's glass: grouping, not another layer
          // of blur - glass never samples glass.
          color: solid
              ? p.surface
              : (p.isDark ? const Color(0x0FFFFFFF) : const Color(0x99FFFFFF)),
          borderRadius: BorderRadius.circular(R.card),
          border: Border.all(
            color: solid
                ? p.rule
                : (p.isDark
                      ? const Color(0x1AFFFFFF)
                      : const Color(0xE6FFFFFF)),
            width: M.hair * 2,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 10),
                child: Semantics(
                  header: true,
                  child: Text(
                    name,
                    style: weighted(Typo.section, 600).copyWith(color: p.ink),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final int columns = (box.maxWidth / (80 * k)).floor().clamp(
                    2,
                    5,
                  );
                  final double cell = box.maxWidth / columns;
                  return Wrap(
                    children: <Widget>[
                      for (final Door d in doors)
                        SizedBox(
                          width: cell,
                          child: _DoorTile(door: d),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One door: its tile, its name under it, and the core's fact under that
/// when there is one.
class _DoorTile extends StatelessWidget {
  const _DoorTile({required this.door});

  final Door door;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? note = door.note;
    return Semantics(
      button: true,
      label: note == null ? door.name : '${door.name}, $note',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => door.open(context),
        builder: (BuildContext context, bool down, Duration follow) =>
            AnimatedScale(
              scale: down && !reduced(context) ? 0.94 : 1,
              duration: follow,
              curve: ease,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12, left: 2, right: 2),
                child: Column(
                  children: <Widget>[
                    HueTile(hue: door.hue, glyph: door.glyph, size: 52),
                    const SizedBox(height: 7),
                    Text(
                      door.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: weighted(
                        Typo.label,
                        500,
                      ).copyWith(color: p.ink, height: 1.15),
                    ),
                    if (note != null)
                      Text(
                        note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Typo.caption.copyWith(color: p.inkSoft),
                      ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}
