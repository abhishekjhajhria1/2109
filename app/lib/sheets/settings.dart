/// Settings: everything the reader can switch, in its own room (ADR-0139).
///
/// **An index, a search, and ten groups**, each its own room: the butler, the
/// path, the rhythm, the signals the app may read, how it learns, how it looks
/// and speaks, the ways things get in, what it connects to, the reader's own
/// AI, and their data. It was a sheet behind You's gear (ADR-0117) until it
/// held too much to scroll; the owner asked for it as its own screen, with a
/// search and groups (20 Oct 2026).
///
/// What is deliberately **not** here is anything the reader kept: notes,
/// pages and tasks live on You, in the Desk. Settings is never a second way to
/// them.
///
/// ## Every control says what it sets
///
/// Six segmented pickers once sat under two headings with **no labels at
/// all**. *Automatic / Light / Dark* is guessable; *Constellation / Stellar
/// stream* is not. Every one carries a caption naming what it changes, and the
/// two whose *consequence* is not obvious carry a second line saying what
/// picking it does.
///
/// **What arrived is a receipt, not a store.** A system that decides what you
/// see owes you the list of what it decided and a switch to overrule it - so
/// the features that have arrived are shown with the true reason each one did,
/// and a single row turns on everything still waiting.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart'
    show MethodChannel, TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../core/lending.dart';
import '../core/ai.dart';
import '../core/opening.dart';
import '../core/rest.dart';
import '../core/screen.dart';
import '../core/answers.dart';
import '../core/brain.dart';
import '../core/calendar.dart';
import '../core/catching.dart';
import '../core/life.dart' show WorkHours;
import '../core/link.dart';
import '../core/party.dart';
import '../core/glance.dart';
import '../core/messages.dart';
import '../core/sleep_sensing.dart';
import '../core/understanding.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import 'connect.dart';
import 'exam_day.dart';
import 'focus.dart';
import 'life.dart' show Act, Choice;
import 'folder.dart';
import 'party.dart' show showParty;
import 'partner.dart' show showPartner;
import 'roadmaps.dart';
import 'devices.dart';
import 'edit_today.dart' show showEditToday;
import 'share.dart';
import 'assistant.dart';
import 'words.dart';
import '../shell/frames.dart';
import '../shell/prefs.dart';
import '../shell/room.dart';
import 'ward.dart';
import 'work_hours.dart';

/// Opens Settings: the index, or straight into [at] when a door names one.
///
/// **A door opens only its group** (ADR-0139): a reader sent here from a
/// prompt came for one switch, and back returns them to where they were.
void showSettings(BuildContext context, {SettingsGroup? at}) {
  final SettingsGroup? group = at;
  if (group != null) {
    showRoom(
      context,
      title: group.title(CoreHost.of(context)),
      body: (BuildContext c) =>
          SettingsGroupBody(group: group, view: CoreHost.of(c)),
    );
    return;
  }
  showRoom(
    context,
    title: 'Settings',
    body: (BuildContext c) => SettingsIndex(view: CoreHost.of(c)),
  );
}

/// The groups, in order. **Their names are the rows and the rooms' titles**,
/// so a door that points at a group and the page it lands on cannot disagree.
enum SettingsGroup {
  butler('Your assistant'),
  path('Your path'),
  rhythm('Your rhythm'),
  signals('Signals and privacy'),
  learns('How it learns'),
  look('Look and voice'),
  ways('Ways in'),
  connectors('Connectors'),
  ai('Your own AI'),
  data('Your data');

  const SettingsGroup(this.heading);

  /// The group's name.
  final String heading;

  /// The group's tile on Settings' first page. Ask's *Go to* drew it too
  /// until ADR-0197, which shows a place's name alone.
  GlyphSpec get glyph => switch (this) {
    butler => Glyphs.ask,
    path => Glyphs.path,
    rhythm => Glyphs.clock,
    signals => Glyphs.shield,
    learns => Glyphs.bars,
    look => Glyphs.drop,
    ways => Glyphs.inbox,
    connectors => Glyphs.plug,
    ai => Glyphs.spark,
    data => Glyphs.archive,
  };

  /// The tile's colour.
  Hue get hue => switch (this) {
    butler => Hue.violet,
    path => Hue.green,
    rhythm => Hue.teal,
    signals => Hue.green,
    learns => Hue.cyan,
    look => Hue.pink,
    ways => Hue.orange,
    connectors => Hue.blue,
    ai => Hue.indigo,
    data => Hue.graphite,
  };

  /// The title its room and row carry: the butler's group is called by the
  /// butler's name, which is the reader's to choose.
  String title(CoreView view) => this == butler ? view.ward.name : heading;

  /// One line under the row, saying what is inside - or, where it is short,
  /// how it is set.
  String summary(CoreView view) => switch (this) {
    butler => switch (view.ward.setting) {
      null =>
        'A brief each morning and a look back each evening, when you '
            'want them',
      final WardSetting s when !s.speaks => 'Quiet. The brief stays on Today',
      final WardSetting s => <String>[
        if (s.morning != null) 'Brief at ${_clock(s.morning!)}',
        if (s.evening != null) 'look back at ${_clock(s.evening!)}',
      ].join(' · ').ifEmpty('Speaks only at the times you choose'),
    },
    path =>
      view.today.exams.isEmpty
          ? 'Choose what you are working towards'
          : <String>[
              for (final String id in view.today.exams)
                view.examNames[id] ?? id,
            ].join(' · '),
    rhythm =>
      view.routine.set
          ? 'The days you mean to work, and for how long'
          : 'Not set yet',
    signals => 'Sleep, screen time, and what you copy',
    learns => 'What it notices, and what it fits to you',
    look => 'Theme, the sky, how it speaks, what Today shows',
    ways => 'Words to listen for, the tiles, the assistant',
    connectors => 'Your devices, AI apps, and people',
    ai => 'Your own AI key',
    data => 'Backup, and what has arrived',
  };
}

String _clock(int minute) =>
    '${minute ~/ 60}:${(minute % 60).toString().padLeft(2, '0')}';

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// What the search looks through: every control's name and the words a
/// reader might type for it, and the group it lives in.
///
/// **Words about the app, not about the reader** (ADR-0139): this is a
/// surface's own vocabulary for its own switches, so it lives here, and it
/// never reaches anything the reader kept - the Desk's search does that.
const List<(String, SettingsGroup, String)> settingsIndex =
    <(String, SettingsGroup, String)>[
      ('Name', SettingsGroup.butler, 'assistant saekhi rename call own'),
      ('Morning brief', SettingsGroup.butler, 'notification wake morning'),
      ('Evening look-back', SettingsGroup.butler, 'night evening mood'),
      ('Speaks first', SettingsGroup.butler, 'quiet nudges notifications'),
      ('Roadmaps', SettingsGroup.path, 'exam path gmat gre cat upsc'),
      ('Exam day', SettingsGroup.path, 'date exam when'),
      (
        'What fills your days',
        SettingsGroup.rhythm,
        'studying working job both student work',
      ),
      ('Days you mean to work', SettingsGroup.rhythm, 'routine week days'),
      ('How long you can give it', SettingsGroup.rhythm, 'minutes length'),
      ('Study mode', SettingsGroup.rhythm, 'focus quiet do not disturb dnd'),
      (
        'Your rules',
        SettingsGroup.rhythm,
        'rules never always keep free plans follow',
      ),
      ('Sleep', SettingsGroup.signals, 'health connect nights rest'),
      ('Screen time', SettingsGroup.signals, 'usage phone digital wellbeing'),
      (
        'Stop the scroll',
        SettingsGroup.signals,
        'doomscroll reels instagram youtube break',
      ),
      ('What you copy', SettingsGroup.signals, 'clipboard catching'),
      ('Adapting to you', SettingsGroup.learns, 'observing fit curve model'),
      ('Theme', SettingsGroup.look, 'dark light dusk night colour'),
      ('Row colour', SettingsGroup.look, 'calm pastel fill rows day colour'),
      (
        'Row spacing',
        SettingsGroup.look,
        'roomy compact dense tight rows spacing',
      ),
      ('The sky', SettingsGroup.look, 'stars constellation stream'),
      ('How it speaks', SettingsGroup.look, 'tone plain warm roast voice'),
      ('Vibration', SettingsGroup.look, 'haptics vibrate buzz touch feel'),
      (
        'Edit Today',
        SettingsGroup.look,
        'today sections setup student work learner customise order',
      ),
      ('Words to listen for', SettingsGroup.ways, 'keywords transcript'),
      ('Quick Settings tile', SettingsGroup.ways, 'tile capture keep screen'),
      ('Phone assistant', SettingsGroup.ways, 'long press power assistant'),
      (
        'Your devices',
        SettingsGroup.connectors,
        'browser extension pair chrome phone tablet laptop sync',
      ),
      ('AI apps', SettingsGroup.connectors, 'connect claude mcp'),
      ('Share your map', SettingsGroup.connectors, 'picture card share'),
      ('Studying with you', SettingsGroup.connectors, 'friends partner group'),
      ('Your own AI', SettingsGroup.ai, 'key claude openai gemini model'),
      (
        'Understand more ways of saying things',
        SettingsGroup.ai,
        'model download hinglish understand offline gemma',
      ),
      (
        'Word answers from your notes',
        SettingsGroup.ai,
        'ask question answer ai notes',
      ),
      (
        'Backup',
        SettingsGroup.data,
        'export save file restore import pocket raindrop instapaper bookmarks',
      ),
      ('Everything that has arrived', SettingsGroup.data, 'features ladder'),
      (
        'Speed on this phone',
        SettingsGroup.data,
        'fast slow lag performance milliseconds meter',
      ),
      (
        'Ring a test reminder',
        SettingsGroup.data,
        'reminders alarm notification test ring battery',
      ),
    ];

/// The rows a search for [query] finds, in index order. Every word typed must
/// be in the name or its words, so *dark theme* finds Theme.
List<(String, SettingsGroup, String)> settingsFound(String query) {
  final List<String> words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((String w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return const <(String, SettingsGroup, String)>[];
  return <(String, SettingsGroup, String)>[
    for (final (String, SettingsGroup, String) row in settingsIndex)
      if (words.every(
        (String w) =>
            '${row.$1} ${row.$2.heading} ${row.$3}'.toLowerCase().contains(w),
      ))
        row,
  ];
}

/// Settings' first page: a search, then every group with what is inside.
class SettingsIndex extends StatefulWidget {
  const SettingsIndex({super.key, required this.view});

  /// Everything the core currently says. Passed in, like every sheet, so a
  /// test can mount this standing alone.
  final CoreView view;

  @override
  State<SettingsIndex> createState() => _SettingsIndexState();
}

class _SettingsIndexState extends State<SettingsIndex> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _open(SettingsGroup group) => showSettings(context, at: group);

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView view = widget.view;
    final List<(String, SettingsGroup, String)> found = settingsFound(
      _query.text,
    );
    final bool searching = _query.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'How the app is set up for you. What you kept is on You.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        Writing(
          controller: _query,
          hint: 'Search settings',
          action: TextInputAction.search,
          capitalization: TextCapitalization.none,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        if (searching && found.isEmpty)
          Text(
            'Nothing in Settings is called that.',
            style: Typo.body.copyWith(color: p.inkSoft),
          ),
        Ledger(
          children: <Widget>[
            if (searching)
              for (final (String name, SettingsGroup group, String _) in found)
                AppRow(
                  flat: true,
                  leading: HueTile(hue: group.hue, glyph: group.glyph),
                  title: name,
                  subtitle: group.title(view),
                  onTap: () => _open(group),
                )
            else
              for (final SettingsGroup group in SettingsGroup.values)
                AppRow(
                  flat: true,
                  leading: HueTile(hue: group.hue, glyph: group.glyph),
                  title: group.title(view),
                  subtitle: group.summary(view),
                  subtitleLines: 2,
                  onTap: () => _open(group),
                ),
          ],
        ),
      ],
    );
  }
}

/// One group's controls, as its room draws them. **Every control keeps its
/// caption and its note**, unchanged from the sheet it moved out of.
class SettingsGroupBody extends StatelessWidget {
  const SettingsGroupBody({super.key, required this.group, required this.view});

  final SettingsGroup group;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (group) {
        // **Ward** (ADR-0138): its name, whether it speaks first, and when.
        SettingsGroup.butler => <Widget>[WardSettings(view: view)],
        // **Your path** (the owner, 19 Oct 2026: roadmaps *"Into
        // Settings"*). The exam date sits with the roadmaps because choosing
        // GMAT and saying when you sit it are one decision.
        SettingsGroup.path => <Widget>[
          _Roadmaps(view: view),
          const SizedBox(height: 16),
          _ExamDay(view: view),
        ],
        // Everything the reader has told the app about their own life: a
        // thing they state, which the app then has to be honest about.
        SettingsGroup.rhythm => <Widget>[
          // Day one's first answer (ADR-0185), changeable here as day one
          // promises.
          DaysRow(days: view.start.days),
          const SizedBox(height: 16),
          // **When the reader works** (ADR-0192): the core's line for the
          // week, and the sheet that writes it whole.
          WorkHoursRow(hours: view.life.workHours),
          const SizedBox(height: 16),
          _Routine(routine: view.routine),
          // The promise, joined to the record - ADR-0035. Directly under the
          // control it measures, because a mirror somewhere else on the
          // screen is a scoreboard.
          _Kept(kept: view.kept, routine: view.routine),
          // A quiet phone for a planned block (ADR-0128).
          const SizedBox(height: 16),
          StudyModeRow(allowed: view.day.focus),
          // **The reader's own rules** (ADR-0183): said once in Ask, kept
          // here to read and take away.
          const SizedBox(height: 16),
          _Rules(opCount: view.opCount),
        ],
        // **Every signal the app may read, beside its switch** (rule 4): the
        // night, the screen, and what the reader copies.
        SettingsGroup.signals => <Widget>[
          _Signal(
            signal: 'sleep',
            label: 'Sleep',
            on: view.signals['sleep'] ?? false,
            note:
                'After a short night the day is lighter and a hard gym '
                'session becomes a walk. When you woke and how long you slept '
                'are read from Health Connect - from a watch or the phone - '
                'and never kept.',
          ),
          if (view.signals['sleep'] ?? false) ...<Widget>[
            // **No watch?** (ADR-0181, M55): most students wear none, and
            // the phone itself can tell when it was put down for the night.
            // Its own yes, under Sleep, because sensing is not reading.
            if (Platform.isAndroid)
              _Signal(
                signal: 'sleep_sensed',
                label: 'No watch? Let the phone tell',
                on: view.signals['sleep_sensed'] ?? false,
                note:
                    'For the nights Health Connect has none, the phone senses '
                    'when you slept from its own movement and light, through '
                    'Google\'s Sleep API. Android asks for Physical activity. '
                    'The times are kept on this phone for fourteen days, never '
                    'sent, and deleted when you turn this off.',
              ),
            _Sleep(opCount: view.opCount),
          ],
          _ScreenTime(watching: view.watching),
          if (view.watching)
            _Signal(
              signal: 'apps',
              label: 'Which apps',
              on: view.signals['apps'] ?? false,
              note:
                  'When a long day on screens leads your plan, it can say '
                  'which app took most of it. The top few are read on this '
                  'phone each time and never kept.',
            ),
          _ScrollRow(watch: view.scrollWatch),
          _Signal(
            signal: 'steps',
            label: 'Steps',
            on: view.signals['steps'] ?? false,
            note:
                'A quiet afternoon on your feet opens the plan with a short '
                'walk. Only today’s total is read, from Health Connect, and '
                'never kept.',
          ),
          _Signal(
            signal: 'workouts',
            label: 'Workouts from your watch',
            on: view.signals['workouts'] ?? false,
            note:
                'A workout your watch or fitness app records - Samsung Health, '
                'Garmin, Google Health and others that share with Health '
                'Connect - counts as that day’s session when it matches your '
                'plan: a gym session for the gym, never a walk to class. Read '
                'from Health Connect and never kept.',
          ),
          _Signal(
            signal: 'calendar',
            label: 'Plan around your calendar',
            on: view.signals['calendar'] ?? false,
            // The Outlook line: Microsoft 365 meetings reach the phone's
            // calendar, which this switch reads, only once Outlook's own
            // *Sync calendars* is on (8 Dec research, how-the-rest §2).
            note:
                'When each event starts and ends, so nothing is planned on '
                'top of it. Never its place or who is there, and nothing is '
                'kept. Use Outlook for work? Turn on Sync calendars in '
                'Outlook’s settings, and your meetings show here.',
          ),
          // **Meeting names, their own yes under the calendar's**
          // (ADR-0192): off until turned on, and gone with the calendar.
          if (view.signals['calendar'] ?? false)
            _Signal(
              signal: 'meeting_titles',
              label: 'Show meeting names',
              on: view.signals['meeting_titles'] ?? false,
              note:
                  'Each event’s name on Today, read on this phone and never '
                  'kept. Never sent to a connected app, a widget or another '
                  'device.',
            ),
          const SizedBox(height: 16),
          const _Catching(),
          // **Messages while you're busy** (ADR-0182): reading before a tap,
          // said out loud, its own switch; replies its own yes on top.
          if (Platform.isAndroid) _BusyMessages(view: view),
        ],
        // **What the app has noticed, beside the switches that stop it**
        // (ADR-0057).
        SettingsGroup.learns => <Widget>[
          _Learning(
            usage: view.usage,
            fit: view.fit,
            weightFit: view.weightFit,
          ),
        ],
        // How the app *presents*. Theme and sky style are ways of looking and
        // live in `settings.json`; tone is said rather than inferred and is an
        // op, because it belongs in the log beside the sentences it changed.
        SettingsGroup.look => <Widget>[
          const _Field(label: 'Theme', child: ThemePicker()),
          const SizedBox(height: 16),
          // **Calm or Pastel** (ADR-0191): how the phone shows the day, so
          // a setting and not an op.
          const _Field(
            label: 'Row colour',
            note:
                'Pastel puts each row of your day on a soft colour by kind, '
                'with its word beside it.',
            child: RowColourPicker(),
          ),
          const SizedBox(height: 16),
          // **Roomy or Compact** (ADR-0195 §5): how tightly Today is
          // packed, a fact about this screen, so a setting and not an op.
          const _Field(
            label: 'Row spacing',
            note: 'Compact fits more of a long day on the screen.',
            child: RowSpacingPicker(),
          ),
          const SizedBox(height: 16),
          const _Field(
            label: 'Background',
            // The pictures say what each is (ADR-0179); the note keeps only
            // what a picture cannot.
            note:
                'Moving light drifts slowly, and holds still when your phone '
                'asks for less motion.',
            child: BackdropPicker(),
          ),
          const SizedBox(height: 16),
          const _Field(
            label: 'The sky',
            note: 'Stellar stream drifts slowly. Constellation holds still.',
            child: SkyStylePicker(),
          ),
          const SizedBox(height: 16),
          _Field(
            label: 'How it speaks',
            note: 'Only ever changes the wording, never what gets said.',
            child: _ToneChoice(tone: view.checkIn?.tone ?? 'plain'),
          ),
          const SizedBox(height: 16),
          // **Six moments, or none** (ADR-0197): a preference of this phone,
          // in `settings.json`, like the theme.
          const _Field(
            label: 'Vibration',
            note:
                'A light touch when you tick, keep, switch or finish. Your '
                "phone's own touch setting still wins.",
            child: VibrationPicker(),
          ),
          const SizedBox(height: 16),
          // **What Today shows, chosen by the reader** (ADR-0195). On Today
          // too, at its foot; here because Settings is where people look.
          _Composition(composition: view.composition),
        ],
        // **How something made elsewhere gets in here**: the words to listen
        // for in all of it, the tiles and the assistant.
        SettingsGroup.ways => <Widget>[
          Ledger(
            children: <Widget>[
              // **From any app's selection menu** (ADR-0121): nothing to
              // switch, so a row that says where it is.
              const AppRow(
                flat: true,
                chevron: false,
                title: 'Keep from any app',
                subtitle:
                    'Select words anywhere, then choose Keep in Saekhi '
                    'from the menu',
                subtitleLines: 2,
              ),
              // **The one folder the reader linked** (ADR-0126).
              const FolderRow(),
              // **Several at once, or from your photos** (ADR-0142,
              // ADR-0126): nothing to switch either.
              const AppRow(
                flat: true,
                chevron: false,
                title: 'Images, up to ten at a time',
                subtitle:
                    'Share them to Saekhi, or tap capture and choose From '
                    'your photos. Each is reviewed; only words are kept',
                subtitleLines: 2,
              ),
              AppRow(
                flat: true,
                title: 'Words to listen for',
                subtitle: view.keywords.isEmpty
                    ? 'The lines that hold them, found in what you keep'
                    : view.keywords.join(', '),
                onTap: () => showWords(context),
              ),
            ],
          ),
          const _QuickTile(),
          const _PhoneAssistant(),
          const _TodayWidget(),
        ],
        // **Everything outside the phone it talks to**: the browser, the
        // reader's AI apps (ADR-0089), and the people they study with.
        SettingsGroup.connectors => <Widget>[
          const _Devices(),
          if (connectHostUrl.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _Connectors(connectors: view.connectors),
          ],
          const SizedBox(height: 16),
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                title: 'Share your map',
                subtitle: 'Drawn on the phone · nothing uploaded',
                onTap: () => showShareCard(context, view),
              ),
            ],
          ),
          _Party(view: view),
        ],
        // Until there is a model of our own, it asks the reader's.
        SettingsGroup.ai => <Widget>[
          // The phone's own model first (ADR-0180): it is this app's, and it
          // asks nobody.
          const _SmallModel(),
          const _Assistant(),
          // **Its own switch** (ADR-0143): lending the passages a question
          // cites to the reader's own AI is a separate disclosure from asking
          // it to explain a concept.
          _Field(
            label: 'Word answers from your notes',
            note:
                'When you ask a question on your Desk, your AI may word the '
                'answer from only the passages it cites - sent to the '
                'provider you chose, on your tap, and nowhere else.',
            child: Segmented<bool>(
              isSwitch: true,
              options: const <bool>[true, false],
              selected: view.lendToAsk,
              label: (bool v) => v ? 'On' : 'Off',
              onChanged: (bool v) => CoreHost.maybeActOn(
                context,
              )?.act((Brain brain) => brain.allowAsking(v, DateTime.now())),
            ),
          ),
        ],
        SettingsGroup.data => <Widget>[
          _Backup(opCount: view.opCount),
          const SizedBox(height: 30),
          _Arrived(ladder: view.ladder),
          const SizedBox(height: 30),
          const _Speed(),
          const SizedBox(height: 30),
          const _TestReminder(),
        ],
      },
    );
  }
}

/// Who the reader studies with, alphabetically, and the way to study with
/// somebody new (ADR-0096).
///
/// **A partner row is two fields and no more** (I-40): what the reader calls
/// them, and the day they were last here. Their landscape is a place the
/// reader goes to, a tap away, never drawn on a screen they open anyway. The
/// door - *Study with someone* - is drawn with nobody in the list too: a verb
/// that is a place, like *Write something*, not an empty state asking to be
/// filled.
class _Party extends StatelessWidget {
  const _Party({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Party? party = CoreHost.maybeActOn(context)?.party;
    if (party == null || !party.configured) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: party,
      builder: (BuildContext context, Widget? _) {
        final DateTime now = DateTime.now();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 34),
            const Heading('Studying with you'),
            Ledger(
              children: <Widget>[
                for (final ({String id, String name}) partner
                    in view.party.partners)
                  AppRow(
                    flat: true,
                    title: partner.name,
                    subtitle: _subline(party.person(partner.id), now),
                    onTap: () => showPartner(context, partner.id, partner.name),
                  ),
                AppRow(
                  flat: true,
                  title: 'Study with someone',
                  subtitle: party.signedIn
                      ? 'Show your code, or enter theirs'
                      : 'Sign in with your email, then share a code',
                  onTap: () => showParty(context),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static String? _subline(Person? person, DateTime now) {
    if (person == null) return null;
    if (!person.sharesWithMe) return 'Shares nothing with you';
    final String here = presence(person.seen, now);
    return here.isEmpty ? null : here;
  }
}

/// Capture from the top of the screen, offered once (ADR-0076).
///
/// A Quick Settings tile is one swipe from anywhere on the phone, including
/// over the lock screen — which is the moment this product's capture story is
/// actually about. **The app cannot add it**; it can only ask the system to
/// ask, which is exactly right for something that would otherwise be an app
/// putting a button on somebody's phone uninvited.
///
/// Absent entirely where the platform has no such thing, rather than drawn as a
/// row that cannot work. Android gives no way to ask whether the tile is
/// already there, so the row stays — offering one that exists costs nothing and
/// the system answers without a dialog.
///
/// **And a second tile, *Keep the screen*** (ADR-0112): what is on screen in
/// any app, kept in two taps - the tile, then Android's own *Start*.
class _QuickTile extends StatefulWidget {
  const _QuickTile();

  @override
  State<_QuickTile> createState() => _QuickTileState();
}

class _QuickTileState extends State<_QuickTile> {
  /// Null until the platform has answered. Nothing is drawn in the meantime.
  bool? _offerable;

  /// The tiles the reader said yes to, so each row can stop being an offer.
  final Set<TileKind> _added = <TileKind>{};

  @override
  void initState() {
    super.initState();
    unawaited(
      canOfferTile().then((bool can) {
        if (mounted) setState(() => _offerable = can);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_offerable != true) return const SizedBox.shrink();
    final Palette p = Skin.of(context);

    Future<void> offer(TileKind tile) async {
      final bool yes = await offerTile(tile);
      if (mounted && yes) setState(() => _added.add(tile));
    }

    final List<String> added = <String>[
      if (_added.contains(TileKind.capture)) 'Capture',
      if (_added.contains(TileKind.keep)) 'Keep the screen',
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (added.length < 2)
            Ledger(
              children: <Widget>[
                if (!_added.contains(TileKind.capture))
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: 'Capture from anywhere',
                    subtitle:
                        'Put it in Quick Settings · one swipe, even from the '
                        'lock screen',
                    subtitleLines: 2,
                    onTap: () => offer(TileKind.capture),
                  ),
                if (!_added.contains(TileKind.keep))
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: 'Keep the screen',
                    subtitle:
                        'Put it in Quick Settings · what is on screen in any '
                        'app, kept after Android asks',
                    subtitleLines: 2,
                    onTap: () => offer(TileKind.keep),
                  ),
              ],
            ),
          if (added.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: added.length < 2 ? 8 : 0),
              child: Text(
                '${added.join(' and ')} ${added.length == 1 ? 'is' : 'are'} '
                'in your Quick Settings.',
                style: Typo.caption.copyWith(color: p.inkFaint),
              ),
            ),
        ],
      ),
    );
  }
}

/// Saekhi as the phone's assistant (ADR-0114), offered once and said plainly.
///
/// **What it replaces is said before the tap**: a long press of the power
/// button opens whatever assistant the reader chose, usually Gemini, and only
/// one app can answer it. The role is chosen in Android's own setting - the
/// app opens the page, and asks again when it comes back to the front.
///
/// Absent where the platform cannot say, rather than a row that does nothing.
class _PhoneAssistant extends StatefulWidget {
  const _PhoneAssistant();

  @override
  State<_PhoneAssistant> createState() => _PhoneAssistantState();
}

class _PhoneAssistantState extends State<_PhoneAssistant>
    with WidgetsBindingObserver {
  /// Null until the platform has answered, and where it cannot.
  bool? _held;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  /// **The role is given in another app**, so the answer arrives as this one
  /// coming back to the front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _look() async {
    final bool? held = await assistantHeld();
    if (mounted) setState(() => _held = held);
  }

  @override
  Widget build(BuildContext context) {
    final bool? held = _held;
    if (held == null) return const SizedBox.shrink();
    final Palette p = Skin.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: held
          ? Text(
              'Saekhi is your assistant. Hold the power button over any app '
              'and it reads what is on screen for you to keep. Change it back '
              'in Settings, Default apps.',
              style: Typo.caption.copyWith(color: p.inkFaint),
            )
          : Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'Make Saekhi your assistant',
                  subtitle:
                      'Hold the power button over any app · it reads what is '
                      'on screen, instead of Gemini',
                  subtitleLines: 2,
                  onTap: () => unawaited(chooseAssistant()),
                ),
              ],
            ),
    );
  }
}

/// The two switches over how the app learns, and what it has concluded.
///
/// - **Noticing** is a consent (ADR-0057): off until the reader said yes, and
///   switching it off makes the core forget what it had concluded.
/// - **Adapting** is a preference (ADR-0056): on until switched off, and off
///   returns the plain plan — the one anybody starting today would get.
///
/// The receipt is the core's sentences, drawn as they arrive. Absent for
/// somebody who said no; one plain line for somebody who said yes and for whom
/// nothing has its evidence yet.
class _Learning extends StatelessWidget {
  const _Learning({
    required this.usage,
    required this.fit,
    required this.weightFit,
  });

  final UsageView usage;

  /// How close this reader is to their own forgetting curve (ADR-0017).
  final FitView fit;

  /// The second, larger fit: all twenty-one weights, which needs whole review
  /// chains and so counts cards as well as reviews.
  final WeightFitView weightFit;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field(
          label: 'Notice how I study',
          note:
              'The pause before you check an answer, where you stop, what you '
              'open. Kept on this phone.',
          child: Segmented<bool>(
            isSwitch: true,
            options: const <bool>[true, false],
            selected: usage.observing,
            label: (bool on) => on ? 'On' : 'Off',
            onChanged: (bool on) => CoreHost.actOn(
              context,
            ).act((brain) => brain.allowObserving(on, DateTime.now())),
          ),
        ),
        if (usage.observing) ...[
          const SizedBox(height: 12),
          if (usage.noticed.isEmpty)
            Text(
              'Nothing concluded yet.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            )
          else
            for (final String line in usage.noticed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(line, style: Typo.sub.copyWith(color: p.ink)),
              ),
        ],
        // **Why nothing has been personalised yet, as a number.**
        //
        // The forgetting curve is fitted to this reader's own reviews once
        // there are enough of them, and until then everyone is on the
        // population default — which is correct, and was completely
        // unexplained. A count is not a target: it is stated once, it is not
        // drawn as a bar, nothing counts up on screen, and **the line
        // disappears the moment it is reached** rather than turning into a
        // badge for having got there.
        if (usage.adapting && fit.more > 0) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            'Your own forgetting curve is fitted after '
            '${fit.more} more ${fit.more == 1 ? "review" : "reviews"}. '
            'Until then the plan uses the one that fits people in general.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
        // **And the second, larger fit — but only once the first is done.**
        //
        // Two waits stated at once would read as a queue to get through, which
        // is exactly the shape this product refuses. The whole model is fitted
        // long after the curve is, so saying so before the curve exists would
        // be describing something months away to somebody in their first week.
        if (usage.adapting && fit.more == 0 && !weightFit.ready) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            _wholeModelWait(weightFit),
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
        const SizedBox(height: 16),
        _Field(
          label: 'Adapt to how I study',
          note:
              'Off gives the plain plan — the same one anybody starting today '
              'would get.',
          child: Segmented<bool>(
            isSwitch: true,
            options: const <bool>[true, false],
            selected: usage.adapting,
            label: (bool on) => on ? 'On' : 'Off',
            onChanged: (bool on) => CoreHost.actOn(
              context,
            ).act((brain) => brain.allowAdapting(on, DateTime.now())),
          ),
        ),
      ],
    );
  }
}

/// One labelled control.
///
/// **A segmented picker with no caption is a puzzle**, and this screen had six
/// of them stacked in two groups. *Automatic / Light / Dark* is guessable;
/// *Constellation / Stellar stream* is not, and nothing else on the screen said
/// what it applied to.
///
/// [note] is for the ones where naming the control is not enough — where a
/// reader would still have to pick one and watch what happened. It says what
/// the choice *does*, in one line, and it is absent where the label already
/// answers that.
/// What fills the reader's days (ADR-0185): day one's first answer, the
/// whole answer written again on a tap. Nothing selected for a reader from
/// before the question, until they pick.
class DaysRow extends StatelessWidget {
  const DaysRow({super.key, required this.days});

  /// The core's answer, or null.
  final String? days;

  static const Map<String, String> _labels = <String, String>{
    Days.studying: 'Studying',
    Days.working: 'Working',
    Days.both: 'Both',
    Days.other: 'Other',
  };

  @override
  Widget build(BuildContext context) => _Field(
    label: 'What fills your days',
    note: 'Saekhi plans around it and speaks of your day in its words.',
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final String d in Days.words)
          Choice(
            label: _labels[d]!,
            on: days == d,
            onTap: () => CoreHost.actOn(context).act(
              (Brain brain) =>
                  brain.lifeOp('days', <String, Object?>{'days': d}),
            ),
          ),
      ],
    ),
  );
}

/// When the reader works (ADR-0192): the core's line for the week - *Mon to
/// Fri, 9 to 6*, *No fixed hours* - and a tap to the sheet that changes it.
/// Never asked is said as that, not drawn as an empty row.
class WorkHoursRow extends StatelessWidget {
  const WorkHoursRow({super.key, required this.hours});

  /// The core's record, or null when the reader was never asked.
  final WorkHours? hours;

  @override
  Widget build(BuildContext context) => Ledger(
    children: <Widget>[
      AppRow(
        flat: true,
        title: 'Work hours',
        subtitle: hours?.said ?? 'Not set',
        onTap: () => showWorkHours(context, hours),
      ),
    ],
  );
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.note});

  /// What this control sets.
  final String label;

  /// What picking one does, when that is not obvious from the options.
  final String? note;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final String? note = this.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 7 * k),
          child: Text(label, style: Typo.section.copyWith(color: p.inkSoft)),
        ),
        child,
        if (note != null)
          Padding(
            padding: EdgeInsets.only(left: 4, top: 7 * k),
            child: Text(note, style: Typo.caption.copyWith(color: p.inkFaint)),
          ),
      ],
    );
  }
}

/// When the reader means to work, as days and a time of day.
///
/// **There is no streak here and there will not be one.** This records when
/// somebody is willing to be spoken to (`RoutineSet`, ADR-0015). It is a
/// commitment they set and can change at any time, not a counter the app holds
/// over them, and nothing about it can be *broken* - the worst that happens is
/// that it stops being true and they change it.
///
/// The hour is stored in the reader's own local time, deliberately: "evenings"
/// is a fact about a person's life, not about a moment, and storing it as an
/// instant would make it wrong the first time they travelled.
class _Routine extends StatelessWidget {
  const _Routine({required this.routine});

  final RoutineView routine;

  /// The seven days, in the order a week is read. The wire name is what the
  /// core parses; the letter is all a chip has room for.
  static const List<(String, String)> _week = [
    ('mon', 'M'),
    ('tue', 'T'),
    ('wed', 'W'),
    ('thu', 'T'),
    ('fri', 'F'),
    ('sat', 'S'),
    ('sun', 'S'),
  ];

  /// Times of day rather than a clock. A picker asking for 07:34 asks a
  /// precision nobody has about their own habits, and the core only wants an
  /// hour.
  static const List<(int, String)> _times = [
    (7, 'Morning'),
    (12, 'Midday'),
    (19, 'Evening'),
    (22, 'Night'),
  ];

  /// **25 is here because the core's default is 25.** An option set that does
  /// not contain the default draws a row with nothing selected in it, which
  /// reads as broken rather than as unset — and the reader cannot tell the
  /// difference between "no choice made" and "your choice is missing".
  static const List<(int, String)> _lengths = [
    (10, '10 min'),
    (25, '25 min'),
    (45, '45 min'),
  ];

  void _write(
    BuildContext context, {
    List<String>? days,
    int? hour,
    int? minutes,
  }) {
    final List<String> next = days ?? routine.days;
    if (next.isEmpty) {
      // An empty routine is refused by the core, and rightly: "never" is said by
      // not setting one, not by setting one with no days in it.
      return;
    }
    CoreHost.actOn(context).act(
      (brain) => brain.setRoutine(
        days: next,
        hour: hour ?? routine.hour,
        minutes: minutes ?? routine.minutes,
        at: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Set<String> chosen = routine.days.toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field(
          label: 'Days you mean to work',
          child: Row(
            children: [
              for (int i = 0; i < _week.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: DayChip(
                    letter: _week[i].$2,
                    wire: _week[i].$1,
                    on: chosen.contains(_week[i].$1),
                    onTap: () {
                      final Set<String> next = {...chosen};
                      if (!next.remove(_week[i].$1)) next.add(_week[i].$1);
                      _write(
                        context,
                        days: [
                          for (final (String wire, _) in _week)
                            if (next.contains(wire)) wire,
                        ],
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Field(
          label: 'When, roughly',
          child: Segmented<int>(
            options: [for (final (int h, _) in _times) h],
            selected: routine.hour,
            label: (int h) => _times
                .firstWhere((t) => t.$1 == h, orElse: () => (h, '$h:00'))
                .$2,
            onChanged: (int h) => _write(context, hour: h),
          ),
        ),
        const SizedBox(height: 16),
        _Field(
          label: 'How long you can give it',
          // The one control on this screen whose number the app actually
          // *uses* for something a reader will notice, so it says so.
          note: 'The plan on Today is sized to this.',
          child: Segmented<int>(
            options: [for (final (int m, _) in _lengths) m],
            selected: routine.minutes,
            label: (int m) => _lengths
                .firstWhere((l) => l.$1 == m, orElse: () => (m, '$m min'))
                .$2,
            onChanged: (int m) => _write(context, minutes: m),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          // Absence is said plainly rather than hedged.
          routine.set
              ? 'The app may speak to you then, and not otherwise.'
              : 'Nothing set. Pick the days you mean to work.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// The exam day, and the row that sets it.
///
/// **Nothing on Today's outlook can draw until this is set**, which is why the
/// absence is stated in words rather than left as a blank row. `brain_outlook`
/// answers `has_date: false` and every number in it is zero until a `GoalSet`
/// op exists, and that is the honest answer: a horizon nobody named is not a
/// horizon, and a deadline the app picked for the reader would be a countdown
/// with extra steps.
///
/// **One date, because the core holds one.** `GoalSet` names an exam and the
/// companion keeps the last target regardless of which — so drawing a date per
/// chosen exam would show the same day twice and call it two facts. The row
/// says so instead.
class _ExamDay extends StatelessWidget {
  const _ExamDay({required this.view});

  final CoreView view;

  /// The date as a person writes it. `12 October 2026`, never `12/10` — half
  /// the people who could read this screen would read that as the tenth of
  /// December.
  static String spell(DateTime day) =>
      '${day.day} ${monthNames[day.month - 1]} ${day.year}';

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<ExamStanding> chosen = [
      for (final ExamStanding e in view.exams)
        if (e.chosen) e,
    ];
    // No exam, no sitting. The picker needs one to name in the op, and a reader
    // who has not chosen a syllabus has not got an exam day to give.
    if (chosen.isEmpty) return const SizedBox.shrink();

    final DateTime? day = view.outlook?.day;
    final int days = (view.outlook?.daysLeft ?? 0).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Ledger(
          children: [
            AppRow(
              flat: true,
              title: 'Exam day',
              subtitle: day == null
                  ? 'Not set'
                  // The count is the second half of the line and never the
                  // first: the date is the fact, the days are context. A
                  // number of days on its own, growing more urgent every
                  // morning whether or not the reader did anything, is the
                  // countdown this product refuses.
                  : '${spell(day)} — $days days',
              onTap: () => showExamDay(
                context,
                chosen.first.id,
                view.examName(chosen.first.id),
                current: day,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          day == null
              ? 'Without one, Today cannot say what will have faded by then.'
              : chosen.length > 1
              ? 'One sitting is held. Setting another replaces it.'
              : 'Used only to say what will have faded by then.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// How the companion words what it noticed.
///
/// **Tone changes the wording and never which notice fires.** The evidence is
/// the same in all three; a companion that softened *what* it had seen rather
/// than how it said it would be lying politely, which is worse than being
/// blunt. See ADR-0015.
class _ToneChoice extends StatelessWidget {
  const _ToneChoice({required this.tone});

  /// `plain`, `warm` or `roast`, as the core reports it.
  final String tone;

  static const List<(String, String)> _tones = [
    ('plain', 'Plain'),
    ('warm', 'Warm'),
    ('roast', 'Roast'),
  ];

  @override
  Widget build(BuildContext context) => Segmented<String>(
    options: [for (final (String wire, _) in _tones) wire],
    // Falls back to the first rather than to nothing: the core's own default is
    // plain, and a control with nothing selected in it reads as broken rather
    // than as unset.
    selected: _tones.any((t) => t.$1 == tone) ? tone : 'plain',
    label: (String wire) =>
        _tones.firstWhere((t) => t.$1 == wire, orElse: () => (wire, wire)).$2,
    onChanged: (String wire) => CoreHost.actOn(
      context,
    ).act((brain) => brain.chooseTone(wire, DateTime.now())),
  );
}

/// The two grants over what this app may notice elsewhere on the phone
/// (ADR-0080).
///
/// ## Two switches, never one
///
/// A screenshot and the clipboard are different intrusions — one wants the
/// phone's photo library, the other sees what people paste, which is where
/// passwords live. Saying yes to the first must never say yes to the second,
/// and neither is folded into *noticing how I study*, which a reader may have
/// allowed months ago about something else entirely (ADR-0057).
///
/// ## What is drawn is what this phone can do
///
/// iOS has **no API** by which an app can learn a screenshot was taken outside
/// itself — not restricted, absent. So on an iPhone there is no screenshot row
/// here at all, rather than a switch that would do nothing. Nothing is drawn
/// locked and there is no list of what you cannot have (ADR-0100 §5).
///
/// **Since ADR-0083 Android answers the same**, so the screenshot row is drawn
/// on no phone at all: a screenshot arrives by share, which needs no switch.
/// The branch is kept rather than deleted because it is the host that decides
/// what it can do, and this screen was right to ask.
///
/// ## The order is: the log first, the phone second
///
/// The grant is recorded from this screen, which says in words what will
/// happen, and only then is Android's permission dialog raised. A reader who
/// allows it here and refuses the phone gets a row saying **the phone is not
/// allowing it** — not a silently dead feature, which is what every one of
/// these looks like when it is wired the other way round.
///
/// Withdrawing is one tap and stops the watcher at once. **The system
/// permission is deliberately not revoked with it**: this app cannot revoke a
/// permission, and pretending otherwise would be a lie. The row says where.
class _Catching extends StatefulWidget {
  const _Catching();

  @override
  State<_Catching> createState() => _CatchingState();
}

class _CatchingState extends State<_Catching> {
  Catching? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Catching? host = CoreHost.maybeActOn(context)?.catching;
    if (identical(host, _host)) return;
    _host?.removeListener(_changed);
    _host = host?..addListener(_changed);
  }

  @override
  void dispose() {
    _host?.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // **`maybeOf`, not `of`.** This row is inside a screen the camera
    // photographs standing alone and several tests pump with no core above
    // them, and a `!` on a missing scope is a crash rather than a blank row.
    // It still subscribes, so a grant withdrawn from anywhere redraws this.
    final CatchingView allowed =
        CoreHost.maybeOf(context)?.catching ?? CatchingView.none;
    final Catching? host = _host;

    // No host at all — the camera, a test, a platform with no channel. An app
    // that cannot catch still runs, and this section simply has nothing to say.
    final CatchAbility can = host?.can ?? CatchAbility.none;
    if (!can.screenshot && !can.clipboard) {
      return Text(
        'This phone cannot offer you what you make in other apps.',
        style: Typo.sub.copyWith(color: p.inkSoft),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (can.screenshot) ...<Widget>[
          _Field(
            label: 'Screenshots',
            note:
                'When you screenshot anything, this offers to keep it. '
                'Nothing is read until you say yes.',
            child: Segmented<bool>(
              isSwitch: true,
              options: const <bool>[true, false],
              selected: allowed.screenshot,
              label: (bool on) => on ? 'On' : 'Off',
              onChanged: (bool on) => _set(Catch.screenshot, on),
            ),
          ),
          // **Allowed here, refused by the phone.** The one state that would
          // otherwise be a feature that looks on and does nothing.
          if (allowed.screenshot &&
              !(host?.permitted[Catch.screenshot] ?? true))
            _Refused(
              said:
                  'Your phone is not allowing this. Turn on Photos and '
                  'videos for this app in Android settings.',
            ),
          const SizedBox(height: 16),
        ],
        if (can.clipboard)
          _Field(
            label: 'What you copy',
            // Says exactly when it is read, because "the clipboard" sounds
            // like always and neither phone permits that.
            note:
                'Read when you open this app, and at no other time. Neither '
                'phone allows more than that.',
            child: Segmented<bool>(
              isSwitch: true,
              options: const <bool>[true, false],
              selected: allowed.clipboard,
              label: (bool on) => on ? 'On' : 'Off',
              onChanged: (bool on) => _set(Catch.clipboard, on),
            ),
          ),
        if (allowed.any) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            // The sentence the whole feature rests on, said where the reader
            // is deciding rather than only in an ADR nobody reads.
            'Nothing is kept until you tap Keep. What you ignore leaves no '
            'trace at all.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
      ],
    );
  }

  /// Records the grant, then asks the phone — in that order, always.
  Future<void> _set(String source, bool on) async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    core.act((Brain brain) => brain.allowCatching(source, on, DateTime.now()));

    final Catching? host = _host;
    if (host == null) return;

    if (on) {
      // The dialog comes after the op, so a refusal leaves a grant with a row
      // explaining what the phone did rather than no record of having asked.
      await host.ask(source);
    } else {
      // Turning it off and on again is a reader asking to be shown things
      // afresh, so the last offer is forgotten with it.
      host.forgetLastOffered();
    }
  }
}

/// One line saying the phone is refusing what the reader allowed.
///
/// Not an error and not drawn as one: it is a true statement about where the
/// switch that matters now lives, and the only thing this app can do about it
/// is say so.
class _Refused extends StatelessWidget {
  const _Refused({required this.said});

  final String said;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, top: 7),
    child: Text(
      said,
      style: Typo.caption.copyWith(color: Skin.of(context).inkSoft),
    ),
  );
}

/// The way into Edit Today (ADR-0195) from here as well as from Today's
/// foot: a reader looking for how to change Today looks in Settings first.
/// The subtitle is the core's: *Student*, or *Student, changed*.
class _Composition extends StatelessWidget {
  const _Composition({required this.composition});

  final CompositionView composition;

  @override
  Widget build(BuildContext context) => Ledger(
    children: <Widget>[
      AppRow(
        flat: true,
        title: 'Edit Today',
        subtitle: composition.said.isEmpty ? null : composition.said,
        onTap: () => showEditToday(context),
      ),
    ],
  );
}

/// One day of the week, on or off: the routine's days here, and the days of
/// the work-hours sheet.
class DayChip extends StatelessWidget {
  const DayChip({
    super.key,
    required this.letter,
    required this.wire,
    required this.on,
    required this.onTap,
  });

  final String letter;
  final String wire;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      selected: on,
      // The letter alone is ambiguous - two Ts and two Ss in a week - and a
      // screen reader gets no help at all from the shape.
      label: wire,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          constraints: BoxConstraints(
            minHeight: (M.touch - 6) * drawScale(context),
          ),
          // **A ring, never a fill** (ADR-0058). Chosen is an ink ring and an
          // ink letter; not chosen is a hairline and a faint one. Shape and
          // weight carry the state, so it survives greyscale (I-35), and a row
          // of seven filled pills is no longer the heaviest thing on the page.
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(R.chip),
            border: Border.all(
              color: on ? p.ink : p.rule,
              width: on ? 1.5 : M.hair * 2,
            ),
          ),
          child: Text(
            letter,
            maxLines: 1,
            style: weighted(
              Typo.label,
              on ? 600 : 500,
            ).copyWith(color: on ? p.ink : p.inkFaint),
          ),
        ),
      ),
    );
  }
}

/// Writing the whole log out as a file the reader owns.
///
/// **This is the answer to "what happens if I drop my phone".** Everything a
/// reader has ever done is in the op log, `brain_export` turns it into one
/// portable archive (ADR-0018), and `brain_import` merges it back on any device
/// without destroying anything — ops carry ids, so importing twice adds nothing
/// the second time.
///
/// It writes to the app's external files directory rather than opening a share
/// sheet, because a share sheet needs a platform channel this app does not have
/// yet. The path is shown because a backup nobody can find is not a backup.
class _Backup extends StatefulWidget {
  const _Backup({required this.opCount});

  /// From the core's snapshot, so this row refreshes with everything else.
  final int opCount;

  @override
  State<_Backup> createState() => _BackupState();
}

class _BackupState extends State<_Backup> {
  String? _wrote;
  String? _failed;
  String? _restored;
  bool _busy = false;

  static const MethodChannel _picker = MethodChannel('constellation/backup');

  /// **Merged, never replaced** (ADR-0018): every op carries its id, so a
  /// backup brought back twice adds nothing the second time, and one from
  /// another phone interleaves with this one. Nothing here can lose anything,
  /// so nothing asks *are you sure*.
  Future<void> _restore() async {
    if (_busy) return;
    String? text;
    try {
      text = await _picker.invokeMethod<String>('choose');
    } on Object {
      text = null;
    }
    if (!mounted || text == null) return;
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    String? said;
    String? failed;
    core.act((Brain brain) {
      try {
        final Object? answer = jsonDecode(brain.import(text!));
        final int added = answer is Map
            ? (answer['added'] as num?)?.toInt() ?? 0
            : 0;
        final int had = answer is Map
            ? (answer['already_had'] as num?)?.toInt() ?? 0
            : 0;
        said = added == 0
            ? 'Everything in that backup is already here.'
            : '$added ${added == 1 ? 'entry' : 'entries'} brought back'
                  '${had > 0 ? ', $had already here' : ''}.';
      } on Object catch (e) {
        failed = 'That file is not a backup this app can read. $e';
      }
    });
    if (!mounted) return;
    setState(() {
      _restored = said;
      _failed = failed;
      _wrote = null;
    });
  }

  /// A Pocket, Raindrop or Instapaper export, or a browser's bookmarks file
  /// (ADR-0127): every link not here already, kept as a bookmark to read
  /// later. Nothing is fetched; each page is read when it is opened.
  Future<void> _bookmarks() async {
    if (_busy) return;
    String? text;
    try {
      text = await _picker.invokeMethod<String>('choose');
    } on Object {
      text = null;
    }
    if (!mounted || text == null) return;
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    Map<String, dynamic> found = const <String, dynamic>{};
    core.act(
      (Brain brain) => found = brain.importBookmarks(text!, DateTime.now()),
    );
    if (!mounted) return;
    setState(() {
      _restored = importSaid(found);
      _failed = null;
      _wrote = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = null;
      _wrote = null;
    });
    try {
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      if (brain == null) throw StateError('the core is not open');
      final String archive = brain.export(DateTime.now());
      // External on Android, so a file manager can reach it; documents
      // everywhere else, where external has no meaning.
      final Directory dir =
          await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final String stamp = DateTime.now()
          .toIso8601String()
          .split('.')
          .first
          .replaceAll(':', '-');
      final File file = File(
        '${dir.path}${Platform.pathSeparator}constellation-$stamp.json',
      );
      file.writeAsStringSync(archive, flush: true);
      if (!mounted) return;
      setState(() => _wrote = file.path);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _failed = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final int ops = widget.opCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Ledger(
          children: [
            AppRow(
              flat: true,
              title: _busy ? 'Saving…' : 'Save a backup',
              // The op count is the honest measure of what a backup contains:
              // the log *is* the history, so this is the whole of it.
              subtitle: switch (ops) {
                0 => 'Nothing has been recorded yet',
                1 => 'Everything you have done — 1 entry',
                _ => 'Everything you have done — $ops entries',
              },
              chevron: false,
              onTap: _busy ? null : _save,
            ),
            AppRow(
              flat: true,
              title: 'Restore a backup',
              subtitle:
                  'Choose a backup file. It is added to what is here; '
                  'nothing is lost',
              subtitleLines: 2,
              onTap: _busy ? null : _restore,
            ),
            AppRow(
              flat: true,
              title: 'Bring in your bookmarks',
              subtitle:
                  'An export from Pocket, Raindrop or Instapaper, or a '
                  "browser's bookmarks file. Pages are read when you open them",
              subtitleLines: 2,
              onTap: _busy ? null : _bookmarks,
            ),
          ],
        ),
        if (_restored != null) ...[
          const SizedBox(height: 10),
          Text(_restored!, style: Typo.caption.copyWith(color: p.inkSoft)),
        ],
        if (_wrote != null) ...[
          const SizedBox(height: 10),
          Text(
            'Saved to $_wrote',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ],
        if (_failed != null) ...[
          const SizedBox(height: 10),
          Text(
            'The backup could not be written. $_failed',
            style: Typo.caption.copyWith(color: p.inkSoft),
          ),
        ],
      ],
    );
  }
}

/// The way to the reader's other devices on the same network.
///
/// One row, under the one name the sheet has everywhere, and it says which
/// state it is in: nothing paired, or what is. The work is in the sheet,
/// because pairing is a thing a reader does once and then rarely thinks about
/// again.
class _Devices extends StatelessWidget {
  const _Devices();

  @override
  Widget build(BuildContext context) {
    final List<Peer> peers =
        CoreHost.maybeActOn(context)?.link?.keeper.peers ?? const <Peer>[];
    return Ledger(
      children: <Widget>[
        AppRow(
          flat: true,
          title: 'Your devices',
          subtitle: switch (peers.length) {
            0 => 'Pair a phone, a tablet or the browser',
            1 => peers.first.name,
            _ => '${peers.length} paired',
          },
          onTap: () => showDevices(context),
        ),
      ],
    );
  }
}

/// The two connectors (ADR-0089), each its own switch.
///
/// The sublines say what each lends, in the reader's words, before anything is
/// on: a row that only says "off" would ask somebody to open it to find out
/// what they would be agreeing to.
class _Connectors extends StatelessWidget {
  const _Connectors({required this.connectors});

  final ConnectorsView connectors;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ledger(
          children: <Widget>[
            for (final String which in connectorNames)
              AppRow(
                flat: true,
                title: connectorTitle(which),
                subtitle: connectors.open(which)
                    ? 'On · an AI app you connected can read it'
                    : switch (which) {
                        'studied' =>
                          'Paths and how you stand · never the course itself',
                        'day' =>
                          'Today, the week and what is due · never event names',
                        _ => 'Your notes, and saved pages by title',
                      },
                onTap: () => showConnector(context, which),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Ask Claude, ChatGPT or another AI app about your day and your '
          'studying. Nothing is shared until you turn one on, and each is its '
          'own switch.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// Where the AI comes from, and whose key pays for it (ADR-0070).
///
/// Absent from nothing and loud in nothing: a row that says what it is, and
/// says the honest thing about why it exists — this app has no model of its
/// own yet, so it asks the reader's.
/// What is still missing before the whole model can be fitted, in words.
///
/// **Two ways to be short, and they need different advice.** Missing reviews
/// means keep going. Missing *cards* means keep going will not work: a review
/// chain stops at its cap, so a reader grinding thirty cards can answer them
/// for a year and never arrive. Telling them to keep reviewing would be false
/// advice delivered with a number attached, which is the worst kind.
String _wholeModelWait(WeightFitView fit) {
  const String tail =
      ' Until then the plan uses the schedule that fits people in general.';

  if (fit.needsMoreCards) {
    return 'The rest of your model is fitted once you are working on '
        '${fit.cardsNeeded} cards rather than ${fit.cards} — it needs variety '
        'more than repetition now.$tail';
  }
  if (fit.moreCards > 0) {
    return 'The rest of your model is fitted after ${fit.moreReviews} more '
        '${fit.moreReviews == 1 ? "review" : "reviews"}, across at least '
        '${fit.cardsNeeded} cards.$tail';
  }
  return 'The rest of your model is fitted after ${fit.moreReviews} more '
      '${fit.moreReviews == 1 ? "review" : "reviews"}.$tail';
}

/// Messages while the reader is busy (ADR-0182): read only during a busy
/// stretch, a busy reply only to the people they pick, in their own words,
/// and a text sent by Saekhi only as the phone's assistant. Every part says
/// what it reads and what it sends.
/// The reader's own rules for their days (ADR-0183), each in their words
/// and the core's, a tap away from gone. Rules are made in Ask, the way they
/// are said; this is where they are read back.
class _Rules extends StatelessWidget {
  const _Rules({required this.opCount});

  /// The log's length, so a rule made or taken away redraws the list.
  final int opCount;

  @override
  Widget build(BuildContext context) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return const SizedBox.shrink();
    final List<RuleSaid> rules = host.rules();
    return _Field(
      label: 'Your rules',
      note: rules.isEmpty
          ? 'Tell Ask how your days should go - "never study after 11", '
                '"keep Sundays free", "bring anything about the Infosys drive '
                'to Today" - and every plan follows it until you take it away.'
          : 'Made in Ask. Every plan follows them, on this phone, until you '
                'take one away.',
      child: rules.isEmpty
          ? const SizedBox.shrink()
          : Ledger(
              children: <Widget>[
                for (final RuleSaid rule in rules)
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: rule.plain,
                    subtitle: '\u201c${rule.said}\u201d · tap to take it away',
                    onTap: () =>
                        host.act((Brain brain) => brain.dropRule(rule.id)),
                  ),
              ],
            ),
    );
  }
}

class _BusyMessages extends StatefulWidget {
  const _BusyMessages({required this.view});

  final CoreView view;

  @override
  State<_BusyMessages> createState() => _BusyMessagesState();
}

class _BusyMessagesState extends State<_BusyMessages>
    with WidgetsBindingObserver {
  final TextEditingController _words = TextEditingController();
  Messaging? _messaging;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Messaging? m = CoreHost.maybeActOn(context)?.messaging;
    if (m != null && !identical(m, _messaging)) {
      _messaging = m;
      _words.text = m.words;
      unawaited(
        m.look().then((_) {
          if (mounted) _words.text = m.words;
        }),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _words.dispose();
    super.dispose();
  }

  // Android's settings are another app: look again on the way back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_messaging?.look());
  }

  void _act(void Function(Brain) change) {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    core?.act(change);
    unawaited(core?.sense());
  }

  @override
  Widget build(BuildContext context) {
    final Messaging? m = _messaging;
    if (m == null) return const SizedBox.shrink();
    final Map<String, bool> on = widget.view.signals;
    final bool reading = on['messages'] ?? false;
    final bool replying = on['busy_replies'] ?? false;
    final bool texting = on['send_sms'] ?? false;
    return ListenableBuilder(
      listenable: m,
      builder: (BuildContext context, _) {
        final Palette p = Skin.of(context);
        return Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // **The test APK has no listener** (src/sideload/
              // AndroidManifest.xml): Play Protect in India refuses to
              // install a sideloaded app that declares one. Nothing to
              // switch on, so nothing is offered - and nothing reads.
              if (!m.listener)
                _Field(
                  label: 'Messages while you\'re busy',
                  note:
                      'Not in this test build. Play Protect will not install '
                      'an app that can read notifications unless it comes '
                      'from the Play Store, so this copy leaves it out. It '
                      'comes back once Saekhi installs from the Play Store.',
                  child: const SizedBox.shrink(),
                )
              else
                _Field(
                  label: 'Messages while you\'re busy',
                  note:
                      'During a class, the gym, a busy hour in your calendar, '
                      'Study mode, a practice session or your sleep hours, '
                      'Saekhi reads who wrote and what the message says, from '
                      'WhatsApp, Messages, Telegram, Instagram, Messenger, '
                      'Signal and Discord - never at any other time. Today '
                      'tells you afterwards. Kept on this phone for a day, '
                      'never sent anywhere; login codes are hidden by Android.',
                  child: Segmented<bool>(
                    isSwitch: true,
                    options: const <bool>[true, false],
                    selected: reading,
                    label: (bool v) => v ? 'On' : 'Off',
                    onChanged: (bool v) {
                      _act((Brain brain) => brain.allowSignal('messages', v));
                      if (v && !m.access) unawaited(m.openAccess());
                    },
                  ),
                ),
              if (m.listener && reading && !m.access) ...<Widget>[
                const SizedBox(height: 10),
                Ledger(
                  children: <Widget>[
                    AppRow(
                      flat: true,
                      title: 'Turn on notification access',
                      subtitle:
                          'Android\'s own switch for Saekhi. On an app you '
                          'installed yourself, first allow restricted '
                          'settings in Saekhi\'s app info',
                      subtitleLines: 3,
                      onTap: m.openAccess,
                    ),
                  ],
                ),
              ],
              if (m.listener && reading) ...<Widget>[
                const SizedBox(height: 20),
                _Field(
                  label: 'Tell them you\'re busy',
                  note:
                      'Only the people below, never a group, an unknown '
                      'number or a business - once each while you are busy, '
                      'through the app they wrote from. Only your words go, '
                      'with the time you are free; never where you are, and '
                      'never anything from their message.',
                  child: Segmented<bool>(
                    isSwitch: true,
                    options: const <bool>[true, false],
                    selected: replying,
                    label: (bool v) => v ? 'On' : 'Off',
                    onChanged: (bool v) => _act(
                      (Brain brain) => brain.allowActing('busy_replies', v),
                    ),
                  ),
                ),
                if (replying) ...<Widget>[
                  const SizedBox(height: 12),
                  Ledger(
                    children: <Widget>[
                      for (final Picked person in m.people)
                        AppRow(
                          flat: true,
                          chevron: false,
                          title: person.name,
                          subtitle: person.number.isEmpty
                              ? 'Tap to take off the list'
                              : '${person.number} · tap to take off the list',
                          onTap: () => unawaited(m.forget(person.name)),
                        ),
                      AppRow(
                        flat: true,
                        title: 'Add someone',
                        subtitle: m.people.isEmpty
                            ? 'Nobody gets a reply until you add them'
                            : 'From your contacts, one at a time',
                        onTap: () => unawaited(m.pick()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Field(
                    label: 'Your words',
                    note:
                        'Write {until} where the time you are free goes. '
                        'Empty is: Can\'t reply right now - I\'m busy till '
                        '{until}. I\'ll get back to you.',
                    child: Writing(
                      controller: _words,
                      hint: 'Can\'t reply right now - I\'m busy till {until}.',
                      rows: 2,
                      onSubmitted: (String v) {
                        unawaited(m.setWords(v.trim()));
                        unawaited(CoreHost.maybeActOn(context)?.sense());
                      },
                      onChanged: (String v) => unawaited(m.setWords(v.trim())),
                    ),
                  ),
                ],
              ],
              // **A text sent by Saekhi itself**: only as the phone's
              // assistant, which is the one case Play allows. **The test APK
              // cannot** (src/sideload/AndroidManifest.xml): it leaves
              // SEND_SMS out, so there is no switch to offer.
              const SizedBox(height: 20),
              if (!m.texts)
                _Field(
                  label: 'Send texts for me',
                  note:
                      'Not in this test build, which leaves out sending texts '
                      'so that Play Protect lets it install. A message you '
                      'ask for opens written, in WhatsApp or Messages, for '
                      'you to send. It comes back once Saekhi installs from '
                      'the Play Store.',
                  child: const SizedBox.shrink(),
                )
              else
                _Field(
                  label: 'Send texts for me',
                  note: m.assistant
                      ? 'When you ask Saekhi to message someone you added, '
                            'with a number, it sends the text itself - with a '
                            'few seconds to undo. Android asks for SMS once.'
                      : 'Saekhi can send a text you ask for only while it is '
                            'your phone\'s assistant (Settings > Ways in). '
                            'Until then a message opens written, in WhatsApp '
                            'or Messages, for you to send.',
                  child: m.assistant
                      ? Segmented<bool>(
                          isSwitch: true,
                          options: const <bool>[true, false],
                          selected: texting && m.smsReady,
                          label: (bool v) => v ? 'On' : 'Off',
                          onChanged: (bool v) async {
                            if (v && !m.smsReady) await m.askSms();
                            if (!context.mounted) return;
                            if (!v || m.smsReady) {
                              _act(
                                (Brain brain) =>
                                    brain.allowActing('send_sms', v),
                              );
                            }
                          },
                        )
                      : Text(
                          'Off: Saekhi is not your phone\'s assistant',
                          style: Typo.body.copyWith(color: p.inkSoft),
                        ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The Today widget, put on the home screen from here (ADR-0125, M21): what
/// is next by name, ticked without opening the app. **Android only**, and
/// absent where the launcher cannot be asked.
class _TodayWidget extends StatefulWidget {
  const _TodayWidget();

  @override
  State<_TodayWidget> createState() => _TodayWidgetState();
}

class _TodayWidgetState extends State<_TodayWidget>
    with WidgetsBindingObserver {
  bool? _placed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The launcher's dialog is another app: look again on the way back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  Future<void> _look() async {
    if (!Platform.isAndroid) return;
    final bool placed = await Glance.placed();
    if (mounted) setState(() => _placed = placed);
  }

  @override
  Widget build(BuildContext context) {
    final bool? placed = _placed;
    if (placed == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Ledger(
        children: <Widget>[
          AppRow(
            flat: true,
            chevron: !placed,
            title: 'Today on your home screen',
            subtitle: placed
                ? 'On your home screen: what is next, and Done for a task'
                : 'What is next by name, and Done for a task without '
                      'opening Saekhi',
            subtitleLines: 2,
            onTap: placed
                ? null
                : () async {
                    final bool asked = await Glance.pin();
                    if (!asked && context.mounted) {
                      setState(() => _placed = null);
                    }
                  },
          ),
        ],
      ),
    );
  }
}

/// The phone's own small model (ADR-0180): turn it on, see it arrive, take it
/// away. **Absent from a build that names no model to fetch**, as every row
/// here that cannot work is.
class _SmallModel extends StatelessWidget {
  const _SmallModel();

  @override
  Widget build(BuildContext context) {
    final Understanding? model = CoreHost.maybeActOn(context)?.understanding;
    if (model == null || !model.offered) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: model,
      builder: (BuildContext context, _) {
        final Palette p = Skin.of(context);
        final ModelState state = model.state;
        final (String, VoidCallback) action = switch (state) {
          ModelState.none || ModelState.failed => ('Download', model.fetch),
          ModelState.ready => ('Remove', model.forget),
          _ => ('Stop', model.cancel),
        };
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _Field(
            label: 'Understand more ways of saying things',
            note:
                'A small model on this phone reads what Ask would otherwise '
                'miss - "finally wrapped up the chem lab thing", "aaj physics '
                'nahi gaya" - and Saekhi offers the change for one tap, as '
                'it does now. It never writes anything itself, and nothing '
                'you type leaves the phone. Everything works without it.',
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    model.line,
                    style: Typo.body.copyWith(color: p.ink),
                  ),
                ),
                const SizedBox(width: 12),
                Act(label: action.$1, onTap: action.$2, soft: true),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Assistant extends StatelessWidget {
  const _Assistant();

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final AiSetup? setup = CoreHost.maybeActOn(context)?.assistant?.setup;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: setup == null ? 'Bring your own AI' : 'Your own AI',
              subtitle: setup == null
                  ? 'Until this app has a model of its own, it asks yours'
                  : '${setup.provider} · ${setup.model}',
              onTap: () => showAssistant(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // **Where it actually appears**, which nothing else on the screen says.
        // The assistant is deliberately not a chat box — it is offered on the
        // two things it can be grounded in — and a feature with no front door
        // needs its two doors naming, or a reader sets a key up and then never
        // finds the thing they paid for.
        Text(
          setup == null
              ? 'With a key, two things gain a line you can ask for: a concept '
                    'you have open, and something you saved that has come back '
                    'as a task. Nothing is ever asked without a tap.'
              : 'Offered on a concept you have open, and on something you '
                    'saved that has come back as a task. Nothing is asked '
                    'without a tap, and an answer you paid for is kept.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// What this reader's nights did to what they remembered (ADR-0073).
///
/// **Absent entirely on a phone with no health store**, rather than drawn as a
/// row that cannot work — the same rule the rest of this screen follows. And
/// silent until the core has enough of both kinds of night to compare, which
/// for somebody who sleeps well is forever.
///
/// Nothing read here is stored. The nights are fetched, handed to the core to
/// answer one question, and dropped.
///
/// **And on a log too short to hold a finding, the health store is never woken
/// at all** (ADR-0074). Three platform calls, sixty days of sleep sessions and
/// a core call, on every cold start, to be told `null` — that is what every new
/// reader was paying for a row they cannot see yet.
class _Sleep extends StatefulWidget {
  const _Sleep({required this.opCount});

  /// How much is in the log, from the same snapshot everything else reads.
  final int opCount;

  @override
  State<_Sleep> createState() => _SleepState();
}

class _SleepState extends State<_Sleep> {
  final Rest _rest = Rest();
  RestFinding? _found;
  bool _looked = false;

  /// Whether the store has been asked, in flight or not — so the floor being
  /// crossed mid-session cannot start a second look over the first.
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _rest.addListener(_changed);
    _maybeLook();
  }

  @override
  void didUpdateWidget(_Sleep old) {
    super.didUpdateWidget(old);
    // The log crossed the floor while this screen was open. Waiting for the
    // next launch to notice would hold a row back for a day for no reason.
    _maybeLook();
  }

  void _maybeLook() {
    if (_asked || !Rest.couldSayAnything(widget.opCount)) return;
    _asked = true;
    unawaited(_look());
  }

  @override
  void dispose() {
    _rest.removeListener(_changed);
    _rest.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    await _rest.look();
    if (!mounted) return;
    setState(() => _looked = true);
    if (_rest.allowed) await _read();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (_rest.allowed && _found == null) unawaited(_read());
  }

  Future<void> _read() async {
    final List<Night> nights = await _rest.nights();
    if (!mounted) return;
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return;
    final RestFinding? found = RestFinding.parse(
      brain.rested(Rest.encode(nights), DateTime.now()),
    );
    if (!mounted) return;
    setState(() => _found = found);
  }

  @override
  Widget build(BuildContext context) {
    // A phone without Health Connect gets no row at all. A row that cannot
    // work is a list of what you cannot have.
    if (!_looked || _rest.store != HealthStore.available) {
      return const SizedBox.shrink();
    }

    final Palette p = Skin.of(context);
    final String? said = _found?.said;

    // Sits in *Your rhythm* now, so it keeps the same air above it that the
    // record of kept days does — the two are the same kind of statement and
    // should read as a pair rather than as a row that wandered in.
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: switch ((_rest.allowed, said)) {
        (false, _) => Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: 'What your nights cost you',
              subtitle: 'Reads sleep only · nothing about it is kept',
              onTap: () => unawaited(_rest.ask()),
            ),
          ],
        ),
        (true, null) => Text(
          'Not enough nights yet to say anything about sleep.',
          style: Typo.sub.copyWith(color: p.inkFaint),
        ),
        (true, final String line) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(line, style: Typo.body.copyWith(color: p.ink, height: 1.55)),
            const SizedBox(height: 6),
            Text(
              'Your own reviews, against your own nights. Nothing is stored.',
              style: Typo.caption.copyWith(color: p.inkFaint),
            ),
          ],
        ),
      },
    );
  }
}

/// **Stop the scroll** (ADR-0157): a word when the reader has been in an
/// app they named for longer than they said - once a stretch, never in their
/// quiet hours.
///
/// The choice is the consent (rule 4): `ScrollWatchSet` with the minutes
/// and the apps, off by default, off again with *Off*. Android's *Usage
/// access* is the phone's half; when the reader has said yes here and the
/// phone has not, the row says where that switch lives, as screen time
/// does.
class _ScrollRow extends StatefulWidget {
  const _ScrollRow({required this.watch});

  final ScrollWatch watch;

  /// The apps offered to pick from: the ones people most often lose an
  /// hour in. Any the reader already picked are offered too.
  static const List<String> usual = <String>[
    'Instagram',
    'YouTube',
    'Snapchat',
    'Reddit',
    'X',
    'Facebook',
  ];

  @override
  State<_ScrollRow> createState() => _ScrollRowState();
}

class _ScrollRowState extends State<_ScrollRow> with WidgetsBindingObserver {
  bool? _can;
  bool _granted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _look() async {
    final ScreenTime? screen = CoreHost.maybeActOn(context)?.screen;
    if (screen == null) {
      if (mounted) setState(() => _can = false);
      return;
    }
    final bool can = await screen.available();
    final bool granted = can && await screen.granted();
    if (mounted) {
      setState(() {
        _can = can;
        _granted = granted;
      });
    }
  }

  /// Writes the reader's choice whole; asks the phone for what it needs the
  /// first time it is turned on.
  Future<void> _set(int minutes, List<String> apps) async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    final bool turning = minutes > 0 && !widget.watch.on;
    core.act((Brain brain) => brain.setScrollWatch(minutes, apps));
    if (!turning) return;
    await core.nudges.ask();
    if (!_granted) await core.screen.ask();
  }

  @override
  Widget build(BuildContext context) {
    if (_can != true) return const SizedBox.shrink();
    final ScrollWatch w = widget.watch;
    final int minutes = w.on ? w.minutes : 0;
    final List<String> offered = <String>[
      ..._ScrollRow.usual,
      for (final String a in w.apps)
        if (!_ScrollRow.usual.contains(a)) a,
    ];
    final List<String> picked = w.apps;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Field(
            label: 'Stop the scroll',
            note: w.on
                ? 'A word after $minutes minutes in one of these, once a '
                      'stretch, never in your quiet hours. Which app is in '
                      'front is read on this phone and never kept.'
                : 'A word when you have been in an app you name for longer '
                      'than you meant. Off until you pick how long.',
            child: Segmented<int>(
              options: const <int>[0, 15, 20, 30],
              selected: minutes,
              label: (int m) => m == 0 ? 'Off' : '$m min',
              onChanged: (int m) => unawaited(
                _set(
                  m,
                  picked.isEmpty && m > 0
                      ? const <String>['Instagram', 'YouTube']
                      : picked,
                ),
              ),
            ),
          ),
          if (w.on) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String app in offered)
                  Choice(
                    label: app,
                    on: picked.contains(app),
                    onTap: () => unawaited(
                      _set(
                        minutes,
                        picked.contains(app)
                            ? <String>[
                                for (final String a in picked)
                                  if (a != app) a,
                              ]
                            : <String>[...picked, app],
                      ),
                    ),
                  ),
              ],
            ),
            if (picked.isEmpty)
              const _Refused(said: 'Pick at least one app to watch.'),
          ],
          if (w.on && !_granted) ...<Widget>[
            const _Refused(
              said:
                  'Your phone is not allowing this yet. Turn on Usage access '
                  'for Saekhi in Android settings.',
            ),
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: 'Open Usage access',
                  subtitle: 'The system’s own switch',
                  onTap: () =>
                      unawaited(CoreHost.maybeActOn(context)?.screen.ask()),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Today's screen time, given to the plan (ADR-0103 section 4).
///
/// **Two switches, and this row is honest about both.** The one drawn here is
/// the log's — `WatchingAllowed`, the grant that has always meant signals from
/// outside the app. The other is Android's *Usage access*, which only the
/// system's own screen can turn on; when the reader has said yes here and the
/// phone has not, the row says where the switch that matters now lives.
///
/// Absent on a phone that cannot report screen time at all, rather than a
/// switch that does nothing.
class _ScreenTime extends StatefulWidget {
  const _ScreenTime({required this.watching});

  /// Whether the log holds the grant.
  final bool watching;

  @override
  State<_ScreenTime> createState() => _ScreenTimeState();
}

class _ScreenTimeState extends State<_ScreenTime> with WidgetsBindingObserver {
  /// Whether this phone can be asked. Null until it has been.
  bool? _can;
  bool _granted = false;
  bool _sideloaded = false;
  int? _minutes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  @override
  void didUpdateWidget(_ScreenTime old) {
    super.didUpdateWidget(old);
    if (old.watching != widget.watching) unawaited(_look());
  }

  /// **Usage access is switched in another app**, so the answer arrives as
  /// this one coming back to the front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _look() async {
    final ScreenTime? screen = CoreHost.maybeActOn(context)?.screen;
    if (screen == null) {
      if (mounted) setState(() => _can = false);
      return;
    }
    final bool can = await screen.available();
    final bool granted = can && await screen.granted();
    final bool sideloaded = can && !granted && await screen.sideloaded();
    // Read only with the grant in the log as well as the phone's.
    final int? minutes = granted && widget.watching
        ? await screen.today()
        : null;
    if (!mounted) return;
    setState(() {
      _can = can;
      _granted = granted;
      _sideloaded = sideloaded;
      _minutes = minutes;
    });
  }

  /// Records the grant first, then sends the reader to the system's switch —
  /// the order catching uses, so a refusal there still leaves a record here.
  Future<void> _set(bool on) async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    core.act((Brain brain) => brain.allowWatching(on, DateTime.now()));
    if (on && !_granted) await core.screen.ask();
    unawaited(core.sense());
  }

  @override
  Widget build(BuildContext context) {
    if (_can != true) return const SizedBox.shrink();
    final int? minutes = _minutes;
    final String note = widget.watching && _granted && minutes != null
        ? '${_spoken(minutes)} on screens today. Only the total is read, and '
              'nothing is kept.'
        : 'After a long day on screens, the plan starts with a rest away from '
              'them. Only today’s total is read — which apps only if you turn '
              'that on below — and nothing is kept.';

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Field(
            label: 'Screen time',
            note: note,
            child: Segmented<bool>(
              isSwitch: true,
              options: const <bool>[true, false],
              selected: widget.watching,
              label: (bool on) => on ? 'On' : 'Off',
              onChanged: (bool on) => unawaited(_set(on)),
            ),
          ),
          if (widget.watching && !_granted && !_sideloaded) ...<Widget>[
            const _Refused(
              said:
                  'Your phone is not allowing this yet. Turn on Usage access '
                  'for Saekhi in Android settings.',
            ),
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: 'Open Usage access',
                  subtitle: 'The system’s own switch',
                  onTap: () =>
                      unawaited(CoreHost.maybeActOn(context)?.screen.ask()),
                ),
              ],
            ),
          ],
          // **Installed outside a store, Android greys the switch out and
          // says nothing about why** (the owner's phone, 20 Oct 2026). The
          // way through is on the app info page, so it is said as steps.
          if (widget.watching && !_granted && _sideloaded) ...<Widget>[
            const _Refused(
              said:
                  'Android is blocking this because Saekhi was installed '
                  'outside a store. Three steps let it through.',
            ),
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: '1  Open Saekhi’s app info',
                  subtitle: 'The system’s page for this app',
                  onTap: () =>
                      unawaited(CoreHost.maybeActOn(context)?.screen.appInfo()),
                ),
                const AppRow(
                  flat: true,
                  chevron: false,
                  title:
                      '2  Tap the three dots, then Allow restricted settings',
                  subtitle: 'At the top right of that page',
                ),
                AppRow(
                  flat: true,
                  title: '3  Turn on Usage access',
                  subtitle: 'Then come back here',
                  onTap: () =>
                      unawaited(CoreHost.maybeActOn(context)?.screen.ask()),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// "45 minutes", "3 hours and 10 minutes".
  static String _spoken(int minutes) {
    if (minutes < 60) return '$minutes minutes';
    final int hours = minutes ~/ 60;
    final int rest = minutes % 60;
    final String h = hours == 1 ? 'An hour' : '$hours hours';
    return rest == 0 ? h : '$h and $rest minutes';
  }
}

/// One signal's switch (ADR-0141): the op first, then the phone's own grant.
class _Signal extends StatelessWidget {
  const _Signal({
    required this.signal,
    required this.label,
    required this.on,
    required this.note,
  });

  /// The core's word: `apps`, `steps`, `calendar`, `meeting_titles`,
  /// `sleep`, `workouts` or `sleep_sensed`.
  final String signal;
  final String label;
  final bool on;
  final String note;

  Future<void> _set(BuildContext context, bool allowed) async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    // Sensing sleep needs Android's permission before it can mean anything:
    // asked first, and a no records nothing (ADR-0181).
    if (allowed && signal == 'sleep_sensed' && !await SleepSensing.ask()) {
      return;
    }
    core.act((Brain brain) => brain.allowSignal(signal, allowed));
    if (allowed && signal == 'apps') await core.screen.ask();
    if (allowed && signal == 'steps' && !await Rest.stepsGranted()) {
      await Rest.askForSteps();
    }
    if (allowed && signal == 'sleep' && !await Rest.sleepGranted()) {
      await Rest.askForSleep();
    }
    if (allowed && signal == 'workouts' && !await Rest.workoutsGranted()) {
      await Rest.askForWorkouts();
    }
    if (allowed && signal == 'calendar' && !await calendarReadable()) {
      await askToReadCalendar();
    }
    unawaited(core.sense());
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: _Field(
      label: label,
      note: note,
      child: Segmented<bool>(
        isSwitch: true,
        options: const <bool>[true, false],
        selected: on,
        label: (bool v) => v ? 'On' : 'Off',
        onChanged: (bool v) => unawaited(_set(context, v)),
      ),
    ),
  );
}

/// The receipt: what has arrived, most recent first, each with the reason it
/// did, and one row that turns on everything still waiting.
/// **Speed on this phone** (ADR-0160): what Saekhi's own work costs here,
/// read off the meter in the core's boundary.
///
/// Everything Saekhi works out, it works out on the phone - so whether that
/// work is felt is a fact about *this* phone and *this* reader's year of
/// things, and no test machine can answer it. This block does: how long the
/// log took to open, what the screens cost to refresh after the last tap,
/// and the three slowest answers. Nothing here is sent anywhere; a reader
/// who wants to tell us shares a screenshot.
class _Speed extends StatelessWidget {
  const _Speed();

  static String _ms(int micros) {
    final double ms = micros / 1000;
    return ms >= 10 ? '${ms.round()} ms' : '${ms.toStringAsFixed(1)} ms';
  }

  @override
  Widget build(BuildContext context) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return const SizedBox.shrink();
    final List<CoreCost> costs = host.costs();
    if (costs.isEmpty) return const SizedBox.shrink();
    final FrameMeter frames = FrameMeter.instance;
    CoreCost? open;
    final List<CoreCost> answers = <CoreCost>[];
    for (final CoreCost c in costs) {
      if (c.call == 'open') {
        open = c;
      } else if (c.calls > 0) {
        answers.add(c);
      }
    }
    // Slowest by one run, which is what a tap waits for - the meter's own
    // order is by total time, which favours whatever is asked most.
    answers.sort((CoreCost a, CoreCost b) => b.maxUs.compareTo(a.maxUs));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Heading('Speed on this phone'),
        Ledger(
          children: <Widget>[
            if (open != null)
              AppRow(
                flat: true,
                title: 'Opening everything you have',
                subtitle: _ms(open.totalUs),
                chevron: false,
              ),
            // The redo is judged on this phone (ADR-0191): late frames and
            // the last tap, counted by the engine, not guessed.
            if (frames.frames > 0)
              AppRow(
                flat: true,
                title: 'Frames that came late',
                subtitle:
                    '${frames.late} of ${frames.frames} over '
                    '${_ms(frames.budgetUs)} · slowest ${_ms(frames.worstUs)}',
                subtitleLines: 2,
                chevron: false,
              ),
            if (frames.lastTapUs > 0)
              AppRow(
                flat: true,
                title: 'Your last tap, to the screen',
                subtitle:
                    '${_ms(frames.lastTapUs)} · '
                    'slowest ${_ms(frames.worstTapUs)}',
                chevron: false,
              ),
            if (host.refreshes > 0)
              AppRow(
                flat: true,
                title: 'After your last tap',
                subtitle:
                    '${_ms(host.lastRefreshUs)} · '
                    'slowest ${_ms(host.worstRefreshUs)}',
                chevron: false,
              ),
            // The part of it the screen waited for (ADR-0199): the rest is
            // read on the core's own isolate while the screen keeps drawing.
            if (host.refreshes > 0)
              AppRow(
                flat: true,
                title: 'Of that, the screen waited',
                subtitle:
                    '${_ms(host.lastApplyUs)} · '
                    'longest ${_ms(host.worstApplyUs)}',
                chevron: false,
              ),
            if (answers.isNotEmpty)
              AppRow(
                flat: true,
                title: 'Slowest parts',
                subtitle: <String>[
                  for (final CoreCost c in answers.take(3))
                    '${c.call} ${_ms(c.maxUs)}',
                ].join(' · '),
                subtitleLines: 2,
                chevron: false,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Measured on this phone since you opened Saekhi. Nothing here is '
          'sent anywhere.',
          style: Typo.caption.copyWith(color: Skin.of(context).inkSoft),
        ),
      ],
    );
  }
}

class _Arrived extends StatelessWidget {
  const _Arrived({required this.ladder});

  final List<LadderRung> ladder;

  @override
  Widget build(BuildContext context) {
    // Arrived, newest first. Without a per-feature arrival time the ladder's own
    // position is the honest proxy — later rungs became relevant later — so it
    // is stated as a proxy and not dressed up as a timeline.
    final List<LadderRung> arrived = [
      for (final LadderRung r in ladder)
        if (r.arrived) r,
    ]..sort((a, b) => b.position.compareTo(a.position));

    final bool anyWaiting = ladder.any((LadderRung r) => !r.arrived);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('What arrived'),
        if (arrived.isEmpty && !anyWaiting)
          Text(
            'Nothing has been held back.',
            style: Typo.body.copyWith(color: Skin.of(context).inkSoft),
          )
        else
          Ledger(
            children: [
              for (final LadderRung rung in arrived)
                AppRow(
                  flat: true,
                  title: _featureName(rung.feature),
                  subtitle: _receipt(rung),
                  // A receipt is read, not followed. No arrow, no tap — the
                  // feature already lives wherever it lives.
                  chevron: false,
                ),
              if (anyWaiting)
                AppRow(
                  flat: true,
                  title: 'Turn everything on',
                  subtitle: 'Reveal every feature now, without waiting for it.',
                  chevron: false,
                  onTap: () => _enableAll(context),
                ),
            ],
          ),
      ],
    );
  }

  /// Enables every feature not already here, in one op-batch and one re-read.
  /// This is the switch that discharges the obligation: nothing on the ladder
  /// gates anything, and a reader may say so all at once.
  void _enableAll(BuildContext context) {
    final DateTime now = DateTime.now();
    CoreHost.actOn(context).act((brain) {
      for (final LadderRung r in ladder) {
        if (!r.arrived) brain.enableFeature(r.feature, now);
      }
    });
  }

  /// Why a feature arrived, in a phrase. When the reader switched it on early,
  /// the receipt says so rather than inventing a trigger it never met.
  static String _receipt(LadderRung r) {
    if (r.enabled && !r.met) return 'Turned on by you';
    return switch (r.needs) {
      'captures_saved' => 'After saving ${r.count} things',
      'highlights_made' => 'After ${r.count} highlights',
      'cards_reviewed' =>
        r.count == 1 ? 'After your first review' : 'After ${r.count} reviews',
      'concepts_lit' => 'After lighting ${r.count} concepts',
      'same_card_failed' => 'After a card slipped ${r.count} times',
      'something_cooling' => 'When something began to cool',
      'inbox_unread' => 'When ${r.count} were waiting unread',
      'videos_saved' => 'After saving ${r.count} videos',
      'notes_written' => 'After your first note',
      'active_days' => 'After ${r.count} active days',
      // **The count, not a hardcoded 'second'.** Two rungs use this trigger
      // now — the map at one roadmap and subject filters at two — and the
      // wording said "with a second exam" for both, so the map's receipt named
      // a condition the reader had not met.
      'exams_chosen' =>
        r.count <= 1 ? 'After choosing a roadmap' : 'With a second roadmap',
      _ => 'Available now',
    };
  }

  /// A feature id as a reader would read it. A fixed vocabulary, like the exam
  /// names — the core sends the id and holds no display string for it.
  static String _featureName(String id) => switch (id) {
    'highlighting' => 'Highlighting',
    'flashcards' => 'Flashcards',
    'review_queue' => 'Review queue',
    'map' => 'The map',
    'roadmap_lens' => 'Roadmap lens',
    'prerequisite_diagnosis' => 'Prerequisite diagnosis',
    'decay_view' => 'Decay view',
    'triage_tools' => 'Triage tools',
    'watch_queue' => 'Watch queue',
    'linking' => 'Linking',
    'progress_over_time' => 'Progress over time',
    'subject_filters' => 'Subject filters',
    'free_recall' => 'Free recall',
    'overlap_view' => 'Overlap view',
    'weekly_review' => 'Look back at your week',
    _ => id,
  };
}

/// The way in to the roadmaps, and what is chosen right now.
///
/// **A row rather than the list.** There are thirty-seven roadmaps; drawn out in
/// full they were the longest thing on the screen by a wide margin, and they sat
/// at the bottom of a settings page where nobody scrolls to browse. A screen
/// does not get better by having more of everything on it.
///
/// So the row says what is chosen — which is the fact somebody opening You
/// actually wants — and opens the full list as a sheet, where it has the whole
/// window and the same shelves the picker uses.
class _Roadmaps extends StatelessWidget {
  const _Roadmaps({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final List<ExamStanding> chosen = <ExamStanding>[
      for (final ExamStanding e in view.exams)
        if (e.chosen) e,
    ];
    final List<String> names =
        chosen.map((ExamStanding e) => view.examName(e.id)).toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: names.isEmpty ? 'Nothing chosen' : names.join(' · '),
              // The count is the *other* roadmaps, not all of them: the row
              // above already names what is chosen, and "37 more" is the number
              // that answers what tapping does.
              subtitle: _more(view.exams.length - chosen.length),
              onTap: () => showRoadmaps(context, view),
            ),
          ],
        ),
      ],
    );
  }

  String _more(int rest) => switch (rest) {
    <= 0 => 'The only one there is',
    1 => '1 more to add',
    _ => '$rest more to add',
  };
}

/// What the routine came to — the promise joined to the record (ADR-0035).
///
/// **This is the one thing in the app that measures the reader**, and every
/// decision in it is about making that a mirror rather than a scoreboard:
///
/// - **Nothing is drawn until there is something true to say.** No routine, or
///   a routine set too recently for a single occasion to have come round, and
///   this renders nothing at all. A `0 of 0` in front of somebody who never
///   promised anything is an accusation, and an empty progress bar is the same
///   accusation with a shape.
/// - **The split, not the total.** "4 of 8" alone is a scold. "4 of 8, and
///   never once on a Wednesday" is a fact with an obvious next move.
/// - **The move is offered.** The only action here *removes* a day from the
///   promise. A promise made smaller is a promise made true, and it is the
///   opposite of a nag — every other app in this category escalates, and
///   escalation is what teaches people to turn notifications off.
///
/// There is deliberately no bar, no ring and no percentage. All three read as
/// completion, and a distribution is not a completion.
class _Kept extends StatelessWidget {
  const _Kept({required this.kept, required this.routine});

  final KeptView? kept;
  final RoutineView routine;

  /// A weekday as the reader reads it, from the wire word the core sends.
  static const Map<String, String> _named = <String, String>{
    'mon': 'Monday',
    'tue': 'Tuesday',
    'wed': 'Wednesday',
    'thu': 'Thursday',
    'fri': 'Friday',
    'sat': 'Saturday',
    'sun': 'Sunday',
  };

  /// Drops one day from the routine, keeping everything else exactly as it is.
  void _drop(BuildContext context, String day) {
    final List<String> left = [
      for (final String kept in routine.days)
        if (kept != day) kept,
    ];
    // The core refuses an empty routine, and rightly — "never" is said by
    // turning every day off, which is a different act from this one. Dropping
    // the last remaining day would be that act by accident.
    if (left.isEmpty) return;
    CoreHost.maybeActOn(context)?.act(
      (brain) => brain.setRoutine(
        days: left,
        hour: routine.hour,
        minutes: routine.minutes,
        at: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KeptView? k = kept;
    if (k == null || !k.tested) return const SizedBox.shrink();
    final Palette p = Skin.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Figure(
            value: '${k.kept} of ${k.asked}',
            label: 'kept, over the last four weeks',
          ),
          const SizedBox(height: 12),
          // Each day the promise names, with its own count. Wrapped rather than
          // laid out in a row: at 200% type a seven-day promise is wider than
          // any phone, and a row would clip the last day silently.
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final DayKept day in k.byDay)
                Text(
                  '${_named[day.day] ?? day.day} ${day.kept}/${day.asked}',
                  style: Typo.caption.copyWith(
                    // The days they never manage are not shouted at in red.
                    // They are simply quieter, and named underneath.
                    color: day.kept == 0 ? p.inkFaint : p.inkSoft,
                  ),
                ),
            ],
          ),
          for (final String day in k.never) ...[
            const SizedBox(height: 14),
            // **The action is the title**, because the row is a tap and a
            // tappable row says what it does. Leading with the failure would
            // make the app's one offer of help read as its one telling-off.
            // Both lines are short enough to survive `AppRow` truncating to a
            // single line at 200% type - the row is where a long sentence gets
            // silently eaten.
            AppRow(
              flat: true,
              title: 'Drop ${_named[day] ?? day}',
              subtitle: 'Never once managed, in four weeks',
              onTap: () => _drop(context, day),
            ),
          ],
        ],
      ),
    );
  }
}

/// What an import found, in a sentence: never a zero said as a number.
String importSaid(Map<String, dynamic> found) {
  int n(String key) => (found[key] as num?)?.toInt() ?? 0;
  final String from = switch (found['format']) {
    'pocket' => ' from Pocket',
    'raindrop' => ' from Raindrop',
    'instapaper' => ' from Instapaper',
    _ => '',
  };
  if (n('new') == 0 && n('already') == 0) {
    return 'No links could be read from that file. Choose an export from '
        'Pocket, Raindrop or Instapaper, or a bookmarks file.';
  }
  final List<String> parts = <String>[
    if (n('new') == 0)
      'Every link in that file is already here.'
    else
      n('new') == 1
          ? '1 link$from is in To read.'
          : '${n('new')} links$from are in To read.',
    if (n('already') > 0 && n('new') > 0) '${n('already')} already here.',
    if (n('unreadable') > 0)
      '${n('unreadable')} ${n('unreadable') == 1 ? 'row was' : 'rows were'} '
          'not a link.',
    if (n('left') > 0)
      '${n('left')} more are past the first five thousand: import the file '
          'again to bring them.',
  ];
  return parts.join(' ');
}

/// **Ring a test reminder** (plan gap f): whether this phone rings a
/// reminder at all, which no test machine can answer. Some phones stop an
/// app's alarms once it is swiped away or the battery saver is on; this
/// shows whether this one does, before a reader misses a real one.
///
/// The test goes through the same alarm, channel and notification as a
/// reminder the reader set (`Nudges.ringTest`), a minute out. It is never an
/// op and never a heard nudge. Nothing polls for the answer: the row looks
/// again when the reader comes back to the app.
class _TestReminder extends StatefulWidget {
  const _TestReminder();

  @override
  State<_TestReminder> createState() => _TestReminderState();
}

class _TestReminderState extends State<_TestReminder>
    with WidgetsBindingObserver {
  DateTime? _tapped;
  DateTime? _setFor;
  DateTime? _rang;
  bool _exact = true;
  bool _refused = false;

  // A safe start sets no reminders, so no test either: it would replace them.
  bool _notYet = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The answer arrives while the reader is away: look again on the way back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  Future<void> _look() async {
    final DateTime? rang = await CoreHost.maybeActOn(
      context,
    )?.nudges.testRang();
    if (mounted) setState(() => _rang = rang);
  }

  Future<void> _ring() async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    if (!await host.nudges.ask()) {
      if (mounted) setState(() => _refused = true);
      return;
    }
    final bool exact = await host.nudges.exactAllowed();
    final DateTime now = DateTime.now();
    final DateTime? at = await host.nudges.ringTest(now);
    if (!mounted) return;
    setState(() {
      _refused = false;
      _notYet = at == null;
      if (at == null) return;
      _tapped = now;
      _setFor = at;
      _exact = exact;
    });
  }

  static String _hm(DateTime t) {
    final int h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final String m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour < 12 ? 'am' : 'pm'}';
  }

  String get _said {
    if (_refused) {
      return 'Notifications are off for Saekhi. Allow them, then try again';
    }
    if (_notYet) {
      return 'Reminders are not set yet this time Saekhi opened. Try again '
          'after a restart';
    }
    final DateTime? tapped = _tapped;
    final DateTime? setFor = _setFor;
    final DateTime? rang = _rang;
    if (tapped == null || setFor == null) {
      return rang == null
          ? 'Rings in a minute, the way your reminders do'
          : 'Last rang at ${_hm(rang)}';
    }
    if (rang != null && !rang.isBefore(tapped)) {
      return 'Rang at ${_hm(rang)}. Reminders ring on this phone';
    }
    // A reminder without Alarms & reminders keeps a ten-minute window.
    final DateTime late = setFor.add(Duration(minutes: _exact ? 2 : 11));
    if (DateTime.now().isAfter(late)) {
      return 'Did not ring by ${_hm(late)}. This phone may be stopping '
          'Saekhi in the background';
    }
    return _exact
        ? 'Set for ${_hm(setFor)}. Lock the phone and wait'
        : 'Set for ${_hm(setFor)}, up to ten minutes late without Alarms '
              '& reminders. Lock the phone and wait';
  }

  @override
  Widget build(BuildContext context) {
    if (CoreHost.maybeActOn(context) == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Heading('Reminders on this phone'),
        Ledger(
          children: <Widget>[
            AppRow(
              title: 'Ring a test reminder',
              subtitle: _said,
              subtitleLines: 3,
              chevron: false,
              onTap: _ring,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Some phones stop reminders once an app is closed or the battery '
          'saver is on. Close Saekhi after you tap, and come back to see.',
          style: Typo.caption.copyWith(color: Skin.of(context).inkSoft),
        ),
      ],
    );
  }
}
