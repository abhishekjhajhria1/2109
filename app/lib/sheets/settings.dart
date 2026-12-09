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
import '../design/paper/kit.dart';
import '../design/paper/tile.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import 'connect.dart';
import 'exam_day.dart';
import 'focus.dart';
import 'life.dart' show Act, Choice;
import 'folder.dart';
import 'party.dart' show showParty;
import 'partner.dart' show showPartner;
import 'roadmaps.dart';
import 'sleep_times.dart';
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

/// Opens Settings: the five rooms, or straight into [at] when a door names
/// one.
///
/// **A door opens only its room** (ADR-0139): a reader sent here from a
/// prompt came for one switch, and back returns them to where they were.
void showSettings(BuildContext context, {SettingsGroup? at}) {
  final SettingsGroup? group = at;
  showRoom(
    context,
    title: group?.heading ?? 'Settings',
    body: (BuildContext c) => group == null
        ? SettingsIndex(view: CoreHost.of(c))
        : SettingsGroupBody(group: group, view: CoreHost.of(c)),
  );
}

/// The five rooms, in order, as the owner-approved redo drawing has them
/// (q-redo-look, M6 of the simple-first plan). **Their names are the rows
/// and the rooms' titles**, so a door that points at a room and the page it
/// lands on cannot disagree.
enum SettingsGroup {
  days('Your days'),
  assistant('Assistant'),
  privacy('Privacy'),
  connections('Connections'),
  look('Look and data');

  const SettingsGroup(this.heading);

  /// The room's name.
  final String heading;

  /// Other words a door is found by: the assistant's room answers to the
  /// name the reader gave it, as it did when the room was called by it.
  String also(CoreView? view) => switch (this) {
    days => 'routine sleep work days rhythm path exam',
    assistant => 'your assistant butler ${view?.ward.name ?? ''}',
    privacy => 'signals permissions consent',
    connections => 'connectors ways in devices',
    look => 'look voice theme data',
  };

  /// One line under the room's row, true to what is inside it.
  String summary(CoreView view) => switch (this) {
    days => 'Sleep, work hours, Study mode, your rules and your exam',
    assistant => '${view.ward.name}: the brief, how it speaks, your own AI',
    privacy => 'Every signal, next to its switch',
    connections => 'Ways in, devices, the widget, people',
    look => 'Theme, rows, vibration, backup',
  };
}

/// What the search looks through: every control's name and the words a
/// reader might type for it, and the room it lives in.
///
/// **Words about the app, not about the reader** (ADR-0139): this is a
/// surface's own vocabulary for its own switches, so it lives here, and it
/// never reaches anything the reader kept - the Desk's search does that.
/// **Every consent has a line** (AGENTS.md rule 4): `settings_room_test`
/// reads the core's consent ops and fails when one has no row here.
const List<(String, SettingsGroup, String)>
settingsIndex = <(String, SettingsGroup, String)>[
  ('Sleep times', SettingsGroup.days, 'bed bedtime wake up night hours'),
  (
    'What fills your days',
    SettingsGroup.days,
    'studying working job both student work',
  ),
  ('Work hours', SettingsGroup.days, 'office job shift nine six meetings'),
  ('Days you mean to work', SettingsGroup.days, 'routine week days'),
  ('How long you can give it', SettingsGroup.days, 'minutes length'),
  ('Study mode', SettingsGroup.days, 'focus quiet do not disturb dnd'),
  (
    'Your rules',
    SettingsGroup.days,
    'rules never always keep free plans follow',
  ),
  ('Roadmaps', SettingsGroup.days, 'exam path gmat gre cat upsc'),
  ('Exam day', SettingsGroup.days, 'date exam when sitting'),
  ('Name', SettingsGroup.assistant, 'assistant saekhi rename call own'),
  ('Speaks first', SettingsGroup.assistant, 'quiet nudges notifications'),
  ('Morning brief', SettingsGroup.assistant, 'notification wake morning'),
  ('Evening look-back', SettingsGroup.assistant, 'night evening mood'),
  ('Look back at your week', SettingsGroup.assistant, 'weekly review'),
  ('How it speaks', SettingsGroup.assistant, 'tone plain warm roast voice'),
  (
    'Adapt to how I study',
    SettingsGroup.assistant,
    'adapting fit forgetting curve model',
  ),
  ('Your own AI', SettingsGroup.assistant, 'key claude openai gemini'),
  (
    'Understand more ways of saying things',
    SettingsGroup.assistant,
    'model download hinglish understand offline gemma',
  ),
  (
    'Word answers from your notes',
    SettingsGroup.assistant,
    'ask question answer ai notes',
  ),
  ('Sleep', SettingsGroup.privacy, 'health connect nights rest'),
  (
    'No watch? Let the phone tell',
    SettingsGroup.privacy,
    'sleep sensing movement light',
  ),
  ('Steps', SettingsGroup.privacy, 'walk walking health connect'),
  (
    'Workouts from your watch',
    SettingsGroup.privacy,
    'gym fitness samsung garmin health connect',
  ),
  ('Screen time', SettingsGroup.privacy, 'usage phone digital wellbeing'),
  ('Which apps', SettingsGroup.privacy, 'apps usage screen time'),
  (
    'Stop the scroll',
    SettingsGroup.privacy,
    'doomscroll reels instagram youtube break',
  ),
  (
    'Plan around your calendar',
    SettingsGroup.privacy,
    'calendar events meetings outlook google',
  ),
  (
    'Show meeting names',
    SettingsGroup.privacy,
    'meeting titles names calendar events',
  ),
  ('What you copy', SettingsGroup.privacy, 'clipboard catching paste'),
  (
    'Your screenshots folder',
    SettingsGroup.privacy,
    'screenshots folder pictures link',
  ),
  (
    'Messages while you\'re busy',
    SettingsGroup.privacy,
    'whatsapp notifications telegram busy',
  ),
  (
    'Tell them you\'re busy',
    SettingsGroup.privacy,
    'busy replies auto reply whatsapp',
  ),
  ('Send texts for me', SettingsGroup.privacy, 'sms text message send'),
  ('Notice how I study', SettingsGroup.privacy, 'observing noticing'),
  ('Keep from any app', SettingsGroup.connections, 'select menu text share'),
  (
    'Images, up to ten at a time',
    SettingsGroup.connections,
    'photos pictures share several',
  ),
  ('Words to listen for', SettingsGroup.connections, 'keywords transcript'),
  (
    'Quick Settings tile',
    SettingsGroup.connections,
    'tile capture keep screen',
  ),
  (
    'Phone assistant',
    SettingsGroup.connections,
    'long press power assistant gemini',
  ),
  (
    'Today on your home screen',
    SettingsGroup.connections,
    'widget home screen',
  ),
  (
    'Your devices',
    SettingsGroup.connections,
    'browser extension pair chrome phone tablet laptop sync',
  ),
  ('AI apps', SettingsGroup.connections, 'connect claude chatgpt mcp'),
  ('Share your map', SettingsGroup.connections, 'picture card share'),
  (
    'Studying with you',
    SettingsGroup.connections,
    'friends partner group party',
  ),
  ('Theme', SettingsGroup.look, 'dark light night colour automatic'),
  ('Row colour', SettingsGroup.look, 'calm pastel fill rows day colour'),
  ('Row spacing', SettingsGroup.look, 'roomy compact dense tight rows spacing'),
  ('The sky', SettingsGroup.look, 'stars constellation stream'),
  ('Vibration', SettingsGroup.look, 'haptics vibrate buzz touch feel'),
  (
    'Edit Today',
    SettingsGroup.look,
    'today sections setup student work learner customise order',
  ),
  (
    'Backup',
    SettingsGroup.look,
    'export save file restore import pocket raindrop instapaper bookmarks',
  ),
  ('Everything that has arrived', SettingsGroup.look, 'features ladder'),
  (
    'Speed on this phone',
    SettingsGroup.look,
    'fast slow lag performance milliseconds meter',
  ),
  (
    'Ring a test reminder',
    SettingsGroup.look,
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

/// Settings' first page: a search, then the five rooms with what is inside.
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

  void _open(BuildContext row, SettingsGroup group) =>
      showSettings(row, at: group);

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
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
          style: PaperType.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: PaperSpace.s4),
        PaperField(
          controller: _query,
          hint: 'Search settings',
          action: TextInputAction.search,
          capitalization: TextCapitalization.none,
          clear: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: PaperSpace.s3),
        if (searching && found.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: PaperSpace.s3),
            child: Text(
              'Nothing in Settings is called that.',
              style: PaperType.body.copyWith(color: p.inkSoft),
            ),
          ),
        if (searching)
          for (final (String name, SettingsGroup group, String _) in found)
            PaperRow(
              title: name,
              titleLines: 2,
              sub: group.heading,
              chevron: true,
              onTap: (BuildContext row) => _open(row, group),
            )
        else ...<Widget>[
          const SizedBox(height: PaperSpace.s2),
          // **The five rooms as tiles** (ADR-0206): each with the one
          // figure a reader comes to check - when they sleep, how many
          // signals are on, how the app looks - and a tap into the room.
          PaperTiles(
            tiles: <Widget>[
              for (final SettingsGroup group in SettingsGroup.values)
                _RoomTile(group: group, view: view, onOpen: _open),
            ],
          ),
        ],
      ],
    );
  }
}

/// One room on Settings' first page, as a tile (ADR-0206).
class _RoomTile extends StatelessWidget {
  const _RoomTile({
    required this.group,
    required this.view,
    required this.onOpen,
  });

  final SettingsGroup group;
  final CoreView view;
  final void Function(BuildContext tile, SettingsGroup group) onOpen;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Settings? look = SettingsHost.maybeOf(context);
    final int on = view.signals.values.where((bool v) => v).length;
    final (
      String figure,
      bool words,
      String line,
      Color kind,
    ) = switch (group) {
      SettingsGroup.days => (
        sleepClock(view.start.bed),
        false,
        'to bed, up at ${sleepClock(view.start.wake)}',
        p.fillClass,
      ),
      SettingsGroup.assistant => (
        view.ward.name,
        true,
        'The brief, how it speaks, your own AI',
        p.fillStudy,
      ),
      SettingsGroup.privacy => (
        on == 0 ? 'All off' : '$on on',
        on == 0,
        'Every signal, next to its switch',
        p.fillDeadline,
      ),
      SettingsGroup.connections => (
        'Devices and apps',
        true,
        'The widget, people, ways in',
        p.fillExercise,
      ),
      SettingsGroup.look => (
        look?.theme.label ?? 'Automatic',
        true,
        look == null
            ? 'Theme, rows, backup'
            : '${look.rows.label} rows · ${look.surfaces.label} tiles',
        p.fillPersonal,
      ),
    };
    return PaperTile(
      name: group.heading,
      figure: figure,
      words: words,
      line: line,
      kind: kind,
      onTap: (BuildContext tile) => onOpen(tile, group),
    );
  }
}

/// A room's own heading over a run of its controls, with the room between
/// it and what came before.
class _Part extends StatelessWidget {
  const _Part(this.title, {this.first = false});

  final String title;

  /// The first heading in a room sits under the room's title, not under
  /// another run of controls.
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? PaperSpace.s3 : PaperSpace.s6),
    child: PaperLabel(title, gutter: 0),
  );
}

/// One room's controls. **Every control keeps its caption and its note**,
/// unchanged from the group it moved out of.
class SettingsGroupBody extends StatelessWidget {
  const SettingsGroupBody({super.key, required this.group, required this.view});

  final SettingsGroup group;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (group) {
        // **Your days**: everything the reader has told the app about their
        // own life - a thing they state, which the app then has to be honest
        // about.
        SettingsGroup.days => <Widget>[
          // When the reader sleeps (ADR-0156): asked on day one, and the
          // ready card promises it can be changed here.
          SleepTimesRow(start: view.start),
          // **When the reader works** (ADR-0192): the core's line for the
          // week, and the sheet that writes it whole.
          WorkHoursRow(hours: view.life.workHours),
          // A quiet phone for a planned block (ADR-0128).
          StudyModeRow(allowed: view.day.focus),
          const SizedBox(height: PaperSpace.s5),
          // Day one's first answer (ADR-0185), changeable here as day one
          // promises.
          DaysRow(days: view.start.days),
          const _Part('When you mean to work'),
          const SizedBox(height: PaperSpace.s4),
          _Routine(routine: view.routine),
          // The promise, joined to the record - ADR-0035. Directly under the
          // control it measures, because a mirror somewhere else on the
          // screen is a scoreboard.
          _Kept(kept: view.kept, routine: view.routine),
          // **The reader's own rules** (ADR-0183): said once in Ask, kept
          // here to read and take away.
          const SizedBox(height: PaperSpace.s6),
          _Rules(opCount: view.opCount),
          // **What the reader is working towards** (the owner, 19 Oct 2026:
          // roadmaps *"Into Settings"*). The exam date sits with the
          // roadmaps because choosing GMAT and saying when you sit it are one
          // decision.
          const _Part('What you are working towards'),
          _Roadmaps(view: view),
          _ExamDay(view: view),
        ],
        // **Assistant** (ADR-0138): its name, whether it speaks first and
        // when, how it words things, how it fits the plan to the reader,
        // and the AI it may ask.
        SettingsGroup.assistant => <Widget>[
          WardSettings(view: view),
          const _Part('How it speaks'),
          const SizedBox(height: PaperSpace.s4),
          _Field(
            label: 'Tone',
            note: 'Only ever changes the wording, never what gets said.',
            child: _ToneChoice(tone: view.checkIn?.tone ?? 'plain'),
          ),
          const _Part('How it plans for you'),
          const SizedBox(height: PaperSpace.s4),
          _Adapting(
            on: view.usage.adapting,
            fit: view.fit,
            weightFit: view.weightFit,
          ),
          // Until there is a model of our own, it asks the reader's.
          const _Part('Your own AI'),
          const SizedBox(height: PaperSpace.s4),
          // The phone's own model first (ADR-0180): it is this app's, and it
          // asks nobody.
          const _SmallModel(),
          const _Assistant(),
          const SizedBox(height: PaperSpace.s5),
          // **Its own switch** (ADR-0143): lending the passages a question
          // cites to the reader's own AI is a separate disclosure from asking
          // it to explain a concept.
          _Field(
            label: 'Word answers from your notes',
            note:
                'When you ask a question on your Desk, your AI may word the '
                'answer from only the passages it cites - sent to the '
                'provider you chose, on your tap, and nowhere else.',
            child: PaperChoice<bool>(
              options: PaperChoice.onOff,
              chosen: view.lendToAsk,
              switches: true,
              onChoose: (bool v) => CoreHost.maybeActOn(
                context,
              )?.act((Brain brain) => brain.allowAsking(v, DateTime.now())),
            ),
          ),
        ],
        // **Every signal the app may read, beside its switch** (rule 4).
        // Each was off until the reader said yes; the sentence at the top
        // says so, and is true of everything under it.
        SettingsGroup.privacy => <Widget>[
          Text(
            'Each of these was off until you turned it on. Turn one off and '
            'it stops at once.',
            style: PaperType.body.copyWith(color: Paper.of(context).inkSoft),
          ),
          const _Part('Sleep and your body'),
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
          const _Part('Your screen'),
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
          const _Part('Your calendar'),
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
          const _Part('What you copy and keep'),
          const SizedBox(height: PaperSpace.s4),
          const _Catching(),
          // **The one folder the reader linked** (ADR-0126): a source that
          // is caught, so its switch sits with the clipboard's.
          const SizedBox(height: PaperSpace.s3),
          const FolderRow(),
          // **Messages while you're busy** (ADR-0182): reading before a tap,
          // said out loud, its own switch; replies its own yes on top.
          if (Platform.isAndroid) ...<Widget>[
            const _Part('Messages'),
            _BusyMessages(view: view),
          ],
          // **What the app has noticed, beside the switch that stops it**
          // (ADR-0057).
          const _Part('How you study'),
          const SizedBox(height: PaperSpace.s4),
          _Noticing(usage: view.usage),
        ],
        // **Everything outside the app it talks to**: the ways something
        // made elsewhere gets in, the reader's other devices, the home
        // screen, their AI apps (ADR-0089), and the people they study with.
        SettingsGroup.connections => <Widget>[
          const _Part('Ways in', first: true),
          // **From any app's selection menu** (ADR-0121): nothing to switch,
          // so a row that says where it is.
          const PaperRow(
            title: 'Keep from any app',
            sub:
                'Select words anywhere, then choose Keep in Saekhi from the '
                'menu',
            subLines: 2,
          ),
          // **Several at once, or from your photos** (ADR-0142, ADR-0126):
          // nothing to switch either.
          const PaperRow(
            title: 'Images, up to ten at a time',
            titleLines: 2,
            sub:
                'Share them to Saekhi, or tap capture and choose From your '
                'photos. Each is reviewed; only words are kept',
            subLines: 2,
          ),
          PaperRow(
            title: 'Words to listen for',
            sub: view.keywords.isEmpty
                ? 'The lines that hold them, found in what you keep'
                : view.keywords.join(', '),
            chevron: true,
            onTap: (BuildContext row) => showWords(row),
          ),
          const _QuickTile(),
          const _PhoneAssistant(),
          const _TodayWidget(),
          const _Part('Devices and apps'),
          const _Devices(),
          if (connectHostUrl.isNotEmpty)
            _Connectors(connectors: view.connectors),
          PaperRow(
            title: 'Share your map',
            sub: 'Drawn on the phone · nothing uploaded',
            chevron: true,
            onTap: (BuildContext row) => showShareCard(row, view),
          ),
          _Party(view: view),
        ],
        // How the app *presents*, and the reader's data. Theme, rows and
        // vibration are ways of looking and live in `settings.json`.
        SettingsGroup.look => <Widget>[
          const SizedBox(height: PaperSpace.s3),
          const _Field(label: 'Theme', child: ThemePicker()),
          const SizedBox(height: PaperSpace.s5),
          // **Sharp or Frosted** (ADR-0206): the owner wanted both drawings
          // as a choice. How the phone draws a tile, so a setting.
          const _Field(
            label: 'Tiles',
            note:
                'Frosted puts the tiles on soft glass over colour. Sharp is '
                'plain paper.',
            child: SurfacesPicker(),
          ),
          const SizedBox(height: PaperSpace.s5),
          // **Calm or Pastel** (ADR-0191): how the phone shows the day, so
          // a setting and not an op.
          const _Field(
            label: 'Row colour',
            note:
                'Pastel puts each row of your day on a soft colour by kind, '
                'with its word beside it.',
            child: RowColourPicker(),
          ),
          const SizedBox(height: PaperSpace.s5),
          // **Roomy or Compact** (ADR-0195 §5): how tightly Today is
          // packed, a fact about this screen, so a setting and not an op.
          const _Field(
            label: 'Row spacing',
            note: 'Compact fits more of a long day on the screen.',
            child: RowSpacingPicker(),
          ),
          const SizedBox(height: PaperSpace.s5),
          const _Field(
            label: 'The sky',
            note: 'Stellar stream drifts slowly. Constellation holds still.',
            child: SkyStylePicker(),
          ),
          const SizedBox(height: PaperSpace.s5),
          // **Six moments, or none** (ADR-0197): a preference of this phone,
          // in `settings.json`, like the theme.
          const _Field(
            label: 'Vibration',
            note:
                'A light touch when you tick, keep, switch or finish. Your '
                "phone's own touch setting still wins.",
            child: VibrationPicker(),
          ),
          const SizedBox(height: PaperSpace.s5),
          // **What Today shows, chosen by the reader** (ADR-0195). On Today
          // too, at its foot; here because Settings is where people look.
          _Composition(composition: view.composition),
          const _Part('Your data'),
          _Backup(opCount: view.opCount),
          const SizedBox(height: PaperSpace.s6),
          _Arrived(ladder: view.ladder),
          const SizedBox(height: PaperSpace.s6),
          const _Speed(),
          const SizedBox(height: PaperSpace.s6),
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
            const PaperLabel('Studying with you', gutter: 0),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final ({String id, String name}) partner
                    in view.party.partners)
                  PaperRow(
                    title: partner.name,
                    sub: _subline(party.person(partner.id), now),
                    onTap: (BuildContext row) =>
                        showPartner(row, partner.id, partner.name),
                    chevron: true,
                  ),
                PaperRow(
                  title: 'Study with someone',
                  sub: party.signedIn
                      ? 'Show your code, or enter theirs'
                      : 'Sign in with your email, then share a code',
                  onTap: (BuildContext row) => showParty(row),
                  chevron: true,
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
    final Paper p = Paper.of(context);

    Future<void> offer(TileKind tile) async {
      final bool yes = await offerTile(tile);
      if (mounted && yes) setState(() => _added.add(tile));
    }

    final List<String> added = <String>[
      if (_added.contains(TileKind.capture)) 'Capture',
      if (_added.contains(TileKind.keep)) 'Keep the screen',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!_added.contains(TileKind.capture))
          PaperRow(
            title: 'Capture from anywhere',
            sub:
                'Put it in Quick Settings · one swipe, even from the '
                'lock screen',
            subLines: 2,
            onTap: (_) => offer(TileKind.capture),
          ),
        if (!_added.contains(TileKind.keep))
          PaperRow(
            title: 'Keep the screen',
            sub:
                'Put it in Quick Settings · what is on screen in any '
                'app, kept after Android asks',
            subLines: 2,
            onTap: (_) => offer(TileKind.keep),
          ),
        if (added.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: PaperSpace.s3),
            child: Text(
              '${added.join(' and ')} ${added.length == 1 ? 'is' : 'are'} '
              'in your Quick Settings.',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          ),
      ],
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
    final Paper p = Paper.of(context);

    return held
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: PaperSpace.s3),
            child: Text(
              'Saekhi is your assistant. Hold the power button over any app '
              'and it reads what is on screen for you to keep. Change it back '
              'in Settings, Default apps.',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          )
        : PaperRow(
            title: 'Make Saekhi your assistant',
            sub:
                'Hold the power button over any app · it reads what is '
                'on screen, instead of Gemini',
            subLines: 2,
            onTap: (_) => unawaited(chooseAssistant()),
          );
  }
}

/// The switch over what the app may notice about how the reader studies,
/// and what it has concluded (ADR-0057): a consent, off until the reader
/// said yes, and switching it off makes the core forget what it had
/// concluded.
///
/// The receipt is the core's sentences, drawn as they arrive. Absent for
/// somebody who said no; one plain line for somebody who said yes and for
/// whom nothing has its evidence yet.
class _Noticing extends StatelessWidget {
  const _Noticing({required this.usage});

  final UsageView usage;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Field(
          label: 'Notice how I study',
          note:
              'The pause before you check an answer, where you stop, what you '
              'open. Kept on this phone.',
          child: PaperChoice<bool>(
            options: PaperChoice.onOff,
            chosen: usage.observing,
            switches: true,
            onChoose: (bool on) => CoreHost.actOn(
              context,
            ).act((brain) => brain.allowObserving(on, DateTime.now())),
          ),
        ),
        if (usage.observing) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          if (usage.noticed.isEmpty)
            Text(
              'Nothing concluded yet.',
              style: PaperType.body.copyWith(color: p.inkSoft),
            )
          else
            for (final String line in usage.noticed)
              Padding(
                padding: const EdgeInsets.only(bottom: PaperSpace.s2),
                child: Text(line, style: PaperType.body.copyWith(color: p.ink)),
              ),
        ],
      ],
    );
  }
}

/// Whether the plan is fitted to the reader (ADR-0056): a preference, on
/// until switched off, and off returns the plain plan - the one anybody
/// starting today would get. Under it, how far the fit still has to go.
class _Adapting extends StatelessWidget {
  const _Adapting({
    required this.on,
    required this.fit,
    required this.weightFit,
  });

  final bool on;

  /// How close this reader is to their own forgetting curve (ADR-0017).
  final FitView fit;

  /// The second, larger fit: all twenty-one weights, which needs whole review
  /// chains and so counts cards as well as reviews.
  final WeightFitView weightFit;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Field(
          label: 'Adapt to how I study',
          note:
              'Off gives the plain plan — the same one anybody starting today '
              'would get.',
          child: PaperChoice<bool>(
            options: PaperChoice.onOff,
            chosen: on,
            switches: true,
            onChoose: (bool on) => CoreHost.actOn(
              context,
            ).act((brain) => brain.allowAdapting(on, DateTime.now())),
          ),
        ),
        // **Why nothing has been personalised yet, as a number.**
        //
        // The forgetting curve is fitted to this reader's own reviews once
        // there are enough of them, and until then everyone is on the
        // population default — which is correct, and was completely
        // unexplained. A count is not a target: it is stated once, it is not
        // drawn as a bar, nothing counts up on screen, and **the line
        // disappears the moment it is reached** rather than turning into a
        // badge for having got there.
        if (on && fit.more > 0) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(
            'Your own forgetting curve is fitted after '
            '${fit.more} more ${fit.more == 1 ? "review" : "reviews"}. '
            'Until then the plan uses the one that fits people in general.',
            style: PaperType.small.copyWith(color: p.inkSoft),
          ),
        ],
        // **And the second, larger fit — but only once the first is done.**
        //
        // Two waits stated at once would read as a queue to get through, which
        // is exactly the shape this product refuses. The whole model is fitted
        // long after the curve is, so saying so before the curve exists would
        // be describing something months away to somebody in their first week.
        if (on && fit.more == 0 && !weightFit.ready) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(
            _wholeModelWait(weightFit),
            style: PaperType.small.copyWith(color: p.inkSoft),
          ),
        ],
      ],
    );
  }
}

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
  Widget build(BuildContext context) => PaperRow(
    title: 'Work hours',
    sub: hours?.said ?? 'Not set',
    onTap: (BuildContext row) => showWorkHours(row, hours),
    chevron: true,
  );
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
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.note});

  /// What this control sets.
  final String label;

  /// What picking one does, when that is not obvious from the options.
  final String? note;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? note = this.note;
    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FieldLabel(label),
          child,
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: PaperSpace.s2),
              child: Text(
                note,
                style: PaperType.small.copyWith(color: p.inkSoft),
              ),
            ),
        ],
      ),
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
    final Paper p = Paper.of(context);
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
          // An hour set elsewhere - Ask, an older build - is shown as its
          // clock time rather than leaving nothing chosen.
          child: PaperChoice<int>(
            options: <(int, String)>[
              ..._times,
              if (!_times.any(((int, String) t) => t.$1 == routine.hour))
                (routine.hour, '${routine.hour}:00'),
            ],
            chosen: routine.hour,
            onChoose: (int h) => _write(context, hour: h),
          ),
        ),
        const SizedBox(height: 16),
        _Field(
          label: 'How long you can give it',
          // The one control on this screen whose number the app actually
          // *uses* for something a reader will notice, so it says so.
          note: 'The plan on Today is sized to this.',
          child: PaperChoice<int>(
            options: <(int, String)>[
              ..._lengths,
              if (!_lengths.any(((int, String) l) => l.$1 == routine.minutes))
                (routine.minutes, '${routine.minutes} min'),
            ],
            chosen: routine.minutes,
            onChoose: (int m) => _write(context, minutes: m),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          // Absence is said plainly rather than hedged.
          routine.set
              ? 'The app may speak to you then, and not otherwise.'
              : 'Nothing set. Pick the days you mean to work.',
          style: PaperType.small.copyWith(color: p.inkFaint),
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
    final Paper p = Paper.of(context);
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PaperRow(
              title: 'Exam day',
              sub: day == null
                  ? 'Not set'
                  // The count is the second half of the line and never the
                  // first: the date is the fact, the days are context. A
                  // number of days on its own, growing more urgent every
                  // morning whether or not the reader did anything, is the
                  // countdown this product refuses.
                  : '${spell(day)} — $days days',
              onTap: (BuildContext row) => showExamDay(
                row,
                chosen.first.id,
                view.examName(chosen.first.id),
                current: day,
              ),
              chevron: true,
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
          style: PaperType.small.copyWith(color: p.inkFaint),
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
  Widget build(BuildContext context) => PaperChoice<String>(
    options: _tones,
    // Falls back to the first rather than to nothing: the core's own default is
    // plain, and a control with nothing selected in it reads as broken rather
    // than as unset.
    chosen: _tones.any((t) => t.$1 == tone) ? tone : 'plain',
    onChoose: (String wire) => CoreHost.actOn(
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
    final Paper p = Paper.of(context);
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
        style: PaperType.small.copyWith(color: p.inkSoft),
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
            child: PaperChoice<bool>(
              options: PaperChoice.onOff,
              chosen: allowed.screenshot,
              switches: true,
              onChoose: (bool on) => _set(Catch.screenshot, on),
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
            child: PaperChoice<bool>(
              options: PaperChoice.onOff,
              chosen: allowed.clipboard,
              switches: true,
              onChoose: (bool on) => _set(Catch.clipboard, on),
            ),
          ),
        if (allowed.any) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            // The sentence the whole feature rests on, said where the reader
            // is deciding rather than only in an ADR nobody reads.
            'Nothing is kept until you tap Keep. What you ignore leaves no '
            'trace at all.',
            style: PaperType.small.copyWith(color: p.inkFaint),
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
      style: PaperType.small.copyWith(color: Paper.of(context).inkSoft),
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
  Widget build(BuildContext context) => PaperRow(
    title: 'Edit Today',
    sub: composition.said.isEmpty ? null : composition.said,
    onTap: (BuildContext row) => showEditToday(row),
    chevron: true,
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
    final Paper p = Paper.of(context);
    return Semantics(
      button: true,
      selected: on,
      // The letter alone is ambiguous - two Ts and two Ss in a week - and a
      // screen reader gets no help at all from the shape.
      label: wire,
      excludeSemantics: true,
      child: PaperPress(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          // 44 for the finger, growing with the letter at the reader's size.
          constraints: BoxConstraints(
            minHeight: MediaQuery.textScalerOf(context).scale(44),
          ),
          // **A ring, never a fill** (ADR-0058). Chosen is an ink ring and an
          // ink letter; not chosen is a hairline and a soft one. Shape and
          // weight carry the state, so it survives greyscale (I-35), and a row
          // of seven filled pills is no longer the heaviest thing on the page.
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PaperRadius.action),
            border: Border.all(color: on ? p.ink : p.rule, width: on ? 1.5 : 1),
          ),
          child: Text(
            letter,
            maxLines: 1,
            style: PaperType.label.copyWith(
              color: on ? p.ink : p.inkSoft,
              fontWeight: on ? FontWeight.w600 : FontWeight.w500,
              fontVariations: <FontVariation>[
                FontVariation('wght', on ? 600 : 500),
              ],
            ),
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
    final Paper p = Paper.of(context);
    final int ops = widget.opCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PaperRow(
              title: _busy ? 'Saving…' : 'Save a backup',
              // The op count is the honest measure of what a backup contains:
              // the log *is* the history, so this is the whole of it.
              sub: switch (ops) {
                0 => 'Nothing has been recorded yet',
                1 => 'Everything you have done — 1 entry',
                _ => 'Everything you have done — $ops entries',
              },
              onTap: _busy ? null : (_) => _save(),
            ),
            PaperRow(
              title: 'Restore a backup',
              sub:
                  'Choose a backup file. It is added to what is here; '
                  'nothing is lost',
              subLines: 2,
              onTap: _busy ? null : (_) => _restore(),
              chevron: true,
            ),
            PaperRow(
              title: 'Bring in your bookmarks',
              sub:
                  'An export from Pocket, Raindrop or Instapaper, or a '
                  "browser's bookmarks file. Pages are read when you open them",
              subLines: 2,
              onTap: _busy ? null : (_) => _bookmarks(),
              chevron: true,
            ),
          ],
        ),
        if (_restored != null) ...[
          const SizedBox(height: 10),
          Text(_restored!, style: PaperType.small.copyWith(color: p.inkSoft)),
        ],
        if (_wrote != null) ...[
          const SizedBox(height: 10),
          Text(
            'Saved to $_wrote',
            style: PaperType.small.copyWith(color: p.inkFaint),
          ),
        ],
        if (_failed != null) ...[
          const SizedBox(height: 10),
          Text(
            'The backup could not be written. $_failed',
            style: PaperType.small.copyWith(color: p.inkSoft),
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
    return PaperRow(
      title: 'Your devices',
      sub: switch (peers.length) {
        0 => 'Pair a phone, a tablet or the browser',
        1 => peers.first.name,
        _ => '${peers.length} paired',
      },
      onTap: (BuildContext row) => showDevices(row),
      chevron: true,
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
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final String which in connectorNames)
              PaperRow(
                title: connectorTitle(which),
                sub: connectors.open(which)
                    ? 'On · an AI app you connected can read it'
                    : switch (which) {
                        'studied' =>
                          'Paths and how you stand · never the course itself',
                        'day' =>
                          'Today, the week and what is due · never event names',
                        _ => 'Your notes, and saved pages by title',
                      },
                onTap: (BuildContext row) => showConnector(row, which),
                chevron: true,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Ask Claude, ChatGPT or another AI app about your day and your '
          'studying. Nothing is shared until you turn one on, and each is its '
          'own switch.',
          style: PaperType.small.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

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
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final RuleSaid rule in rules)
                  PaperRow(
                    title: rule.plain,
                    sub: '\u201c${rule.said}\u201d · tap to take it away',
                    onTap: (_) =>
                        host.act((Brain brain) => brain.dropRule(rule.id)),
                  ),
              ],
            ),
    );
  }
}

/// Messages while the reader is busy (ADR-0182): read only during a busy
/// stretch, a busy reply only to the people they pick, in their own words,
/// and a text sent by Saekhi only as the phone's assistant. Every part says
/// what it reads and what it sends.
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
        final Paper p = Paper.of(context);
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
                  child: PaperChoice<bool>(
                    options: PaperChoice.onOff,
                    chosen: reading,
                    switches: true,
                    onChoose: (bool v) {
                      _act((Brain brain) => brain.allowSignal('messages', v));
                      if (v && !m.access) unawaited(m.openAccess());
                    },
                  ),
                ),
              if (m.listener && reading && !m.access) ...<Widget>[
                const SizedBox(height: 10),
                PaperRow(
                  title: 'Turn on notification access',
                  sub:
                      'Android\'s own switch for Saekhi. On an app you '
                      'installed yourself, first allow restricted '
                      'settings in Saekhi\'s app info',
                  subLines: 3,
                  onTap: (_) => m.openAccess(),
                  chevron: true,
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
                  child: PaperChoice<bool>(
                    options: PaperChoice.onOff,
                    chosen: replying,
                    switches: true,
                    onChoose: (bool v) => _act(
                      (Brain brain) => brain.allowActing('busy_replies', v),
                    ),
                  ),
                ),
                if (replying) ...<Widget>[
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final Picked person in m.people)
                        PaperRow(
                          title: person.name,
                          sub: person.number.isEmpty
                              ? 'Tap to take off the list'
                              : '${person.number} · tap to take off the list',
                          onTap: (_) => unawaited(m.forget(person.name)),
                        ),
                      PaperRow(
                        title: 'Add someone',
                        sub: m.people.isEmpty
                            ? 'Nobody gets a reply until you add them'
                            : 'From your contacts, one at a time',
                        onTap: (_) => unawaited(m.pick()),
                        chevron: true,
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
                    child: PaperField(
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
                      ? PaperChoice<bool>(
                          options: PaperChoice.onOff,
                          chosen: texting && m.smsReady,
                          switches: true,
                          onChoose: (bool v) async {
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
                          style: PaperType.body.copyWith(color: p.inkSoft),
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
    return PaperRow(
      chevron: !placed,
      title: 'Today on your home screen',
      sub: placed
          ? 'On your home screen: what is next, and Done for a task'
          : 'What is next by name, and Done for a task without '
                'opening Saekhi',
      subLines: 2,
      onTap: placed
          ? null
          : (_) async {
              final bool asked = await Glance.pin();
              if (!asked && context.mounted) {
                setState(() => _placed = null);
              }
            },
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
        final Paper p = Paper.of(context);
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
                    style: PaperType.body.copyWith(color: p.ink),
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

/// Where the AI comes from, and whose key pays for it (ADR-0070).
///
/// Absent from nothing and loud in nothing: a row that says what it is, and
/// says the honest thing about why it exists — this app has no model of its
/// own yet, so it asks the reader's.
class _Assistant extends StatelessWidget {
  const _Assistant();

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final AiSetup? setup = CoreHost.maybeActOn(context)?.assistant?.setup;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaperRow(
          title: setup == null ? 'Bring your own AI' : 'Your own AI',
          sub: setup == null
              ? 'Until this app has a model of its own, it asks yours'
              : '${setup.provider} · ${setup.model}',
          onTap: (BuildContext row) => showAssistant(row),
          chevron: true,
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
          style: PaperType.small.copyWith(color: p.inkFaint),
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

    final Paper p = Paper.of(context);
    final String? said = _found?.said;

    // Sits in *Your rhythm* now, so it keeps the same air above it that the
    // record of kept days does — the two are the same kind of statement and
    // should read as a pair rather than as a row that wandered in.
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: switch ((_rest.allowed, said)) {
        (false, _) => PaperRow(
          title: 'What your nights cost you',
          sub: 'Reads sleep only · nothing about it is kept',
          onTap: (_) => unawaited(_rest.ask()),
          chevron: true,
        ),
        (true, null) => Text(
          'Not enough nights yet to say anything about sleep.',
          style: PaperType.small.copyWith(color: p.inkFaint),
        ),
        (true, final String line) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              line,
              style: PaperType.body.copyWith(color: p.ink, height: 1.55),
            ),
            const SizedBox(height: 6),
            Text(
              'Your own reviews, against your own nights. Nothing is stored.',
              style: PaperType.small.copyWith(color: p.inkFaint),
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
            child: PaperChoice<int>(
              options: <(int, String)>[
                for (final int m in <int>[
                  0,
                  15,
                  20,
                  30,
                  if (!const <int>[0, 15, 20, 30].contains(minutes)) minutes,
                ])
                  (m, m == 0 ? 'Off' : '$m min'),
              ],
              chosen: minutes,
              onChoose: (int m) => unawaited(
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
            PaperRow(
              title: 'Open Usage access',
              sub: 'The system’s own switch',
              onTap: (_) =>
                  unawaited(CoreHost.maybeActOn(context)?.screen.ask()),
              chevron: true,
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
            child: PaperChoice<bool>(
              options: PaperChoice.onOff,
              chosen: widget.watching,
              switches: true,
              onChoose: (bool on) => unawaited(_set(on)),
            ),
          ),
          if (widget.watching && !_granted && !_sideloaded) ...<Widget>[
            const _Refused(
              said:
                  'Your phone is not allowing this yet. Turn on Usage access '
                  'for Saekhi in Android settings.',
            ),
            PaperRow(
              title: 'Open Usage access',
              sub: 'The system’s own switch',
              onTap: (_) =>
                  unawaited(CoreHost.maybeActOn(context)?.screen.ask()),
              chevron: true,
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PaperRow(
                  title: '1  Open Saekhi’s app info',
                  sub: 'The system’s page for this app',
                  onTap: (_) =>
                      unawaited(CoreHost.maybeActOn(context)?.screen.appInfo()),
                  chevron: true,
                ),
                const PaperRow(
                  title:
                      '2  Tap the three dots, then Allow restricted settings',
                  sub: 'At the top right of that page',
                ),
                PaperRow(
                  title: '3  Turn on Usage access',
                  sub: 'Then come back here',
                  onTap: (_) =>
                      unawaited(CoreHost.maybeActOn(context)?.screen.ask()),
                  chevron: true,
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
      child: PaperChoice<bool>(
        options: PaperChoice.onOff,
        chosen: on,
        switches: true,
        onChoose: (bool v) => unawaited(_set(context, v)),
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
        const PaperLabel('Speed on this phone', gutter: 0),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (open != null)
              PaperRow(
                title: 'Opening everything you have',
                sub: _ms(open.totalUs),
              ),
            // The redo is judged on this phone (ADR-0191): late frames and
            // the last tap, counted by the engine, not guessed.
            if (frames.frames > 0)
              PaperRow(
                title: 'Frames that came late',
                sub:
                    '${frames.late} of ${frames.frames} over '
                    '${_ms(frames.budgetUs)} · slowest ${_ms(frames.worstUs)}',
                subLines: 2,
              ),
            if (frames.lastTapUs > 0)
              PaperRow(
                title: 'Your last tap, to the screen',
                sub:
                    '${_ms(frames.lastTapUs)} · '
                    'slowest ${_ms(frames.worstTapUs)}',
              ),
            if (host.refreshes > 0)
              PaperRow(
                title: 'After your last tap',
                sub:
                    '${_ms(host.lastRefreshUs)} · '
                    'slowest ${_ms(host.worstRefreshUs)}',
              ),
            // The part of it the screen waited for (ADR-0199): the rest is
            // read on the core's own isolate while the screen keeps drawing.
            if (host.refreshes > 0)
              PaperRow(
                title: 'Of that, the screen waited',
                sub:
                    '${_ms(host.lastApplyUs)} · '
                    'longest ${_ms(host.worstApplyUs)}',
              ),
            if (answers.isNotEmpty)
              PaperRow(
                title: 'Slowest parts',
                sub: <String>[
                  for (final CoreCost c in answers.take(3))
                    '${c.call} ${_ms(c.maxUs)}',
                ].join(' · '),
                subLines: 2,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Measured on this phone since you opened Saekhi. Nothing here is '
          'sent anywhere.',
          style: PaperType.small.copyWith(color: Paper.of(context).inkSoft),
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
        const PaperLabel('What arrived', gutter: 0),
        if (arrived.isEmpty && !anyWaiting)
          Text(
            'Nothing has been held back.',
            style: PaperType.body.copyWith(color: Paper.of(context).inkSoft),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final LadderRung rung in arrived)
                PaperRow(
                  title: _featureName(rung.feature),
                  sub: _receipt(rung),
                ),
              if (anyWaiting)
                PaperRow(
                  title: 'Turn everything on',
                  sub: 'Reveal every feature now, without waiting for it.',
                  onTap: (_) => _enableAll(context),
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
        PaperRow(
          title: names.isEmpty ? 'Nothing chosen' : names.join(' · '),
          // The count is the *other* roadmaps, not all of them: the row
          // above already names what is chosen, and "37 more" is the number
          // that answers what tapping does.
          sub: _more(view.exams.length - chosen.length),
          onTap: (BuildContext row) => showRoadmaps(row, view),
          chevron: true,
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
    final Paper p = Paper.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The figure large, in numbers that line up, and what it counts
          // under it - as a concept's figures are.
          Text(
            '${k.kept} of ${k.asked}',
            style: PaperType.sheet.copyWith(
              color: p.ink,
              fontSize: PaperSize.figure,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          Text(
            'kept, over the last four weeks',
            style: PaperType.small.copyWith(color: p.inkSoft),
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
                  style: PaperType.small.copyWith(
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
            // Both lines are short enough to survive the row truncating to a
            // single line at 200% type - the row is where a long sentence gets
            // silently eaten.
            PaperRow(
              title: 'Drop ${_named[day] ?? day}',
              sub: 'Never once managed, in four weeks',
              onTap: (_) => _drop(context, day),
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
        const PaperLabel('Reminders on this phone', gutter: 0),
        PaperRow(
          title: 'Ring a test reminder',
          sub: _said,
          subLines: 3,
          onTap: (_) => _ring(),
        ),
        const SizedBox(height: 10),
        Text(
          'Some phones stop reminders once an app is closed or the battery '
          'saver is on. Close Saekhi after you tap, and come back to see.',
          style: PaperType.small.copyWith(color: Paper.of(context).inkSoft),
        ),
      ],
    );
  }
}
