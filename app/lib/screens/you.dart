/// You: the person, and the switches.
///
/// The order is the argument, and it is the one from the phone design: your
/// standing, then your sky, then what the app decided to show you and why, then
/// the exams it is all for. What is deliberately **not** here is a level, a
/// rank, a score, a badge shelf, or a comparison against another person — this
/// product refuses those permanently, and You is the screen where a lesser app
/// would have grown them.
///
/// **What arrived is a receipt, not a store.** A system that decides what you
/// see owes you the list of what it decided and a switch to overrule it — so the
/// features that have arrived are shown with the true reason each one did, and a
/// single row turns on everything still waiting. Nothing here is a locked door
/// with a price under it; the earlier design that did that was deleted.
library;

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../shell/prefs.dart';
import 'today.dart' show Census;

/// The fourth destination. Present from day one, once an exam is chosen.
class You extends StatelessWidget {
  const You({super.key, required this.view});

  /// Everything the core currently says.
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TodayView today = view.today;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Measured(
            child: Padding(
              padding: EdgeInsets.only(
                left: M.margin,
                right: M.margin,
                top: MediaQuery.paddingOf(context).top + 12,
                bottom: bottomRoom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('You', style: Typo.hero(context).copyWith(color: p.ink)),
                  const SizedBox(height: 20),
                  // Standing: the sky counted. Not a claim the surface
                  // composed.
                  Census(census: today.census),
                  const SizedBox(height: 18),
                  // **One figure, where there were three statements of the same
                  // fact.** The census above already says how many concepts are
                  // mastered and how many encoded; `concepts lit` was that sum
                  // restated, and `held` was the first of them restated again as
                  // a fraction. What the census genuinely cannot say is how much
                  // of the *syllabus* that adds up to, so that is what stays.
                  Figure(
                    value: '${(today.mastered * 100).round()}%',
                    label: 'of your syllabus held',
                  ),
                  const SizedBox(height: 30),
                  // Both of these are ways of *looking*, not facts about what is
                  // known, which is why neither is an op and both live in
                  // `settings.json` beside the log.
                  const Heading('Appearance'),
                  const ThemePicker(),
                  const SizedBox(height: 12),
                  const SkyStylePicker(),
                  const SizedBox(height: 30),
                  // The honest form of a habit feature: a commitment the
                  // reader sets, which the app can be measured against. **Not a
                  // streak** - nothing here counts days they did not miss, and
                  // nothing can be broken.
                  const Heading('When you study'),
                  _Routine(routine: view.routine),
                  // The promise, joined to the record - ADR-0035. Directly
                  // under the control it measures, because a mirror somewhere
                  // else on the screen is a scoreboard.
                  _Kept(kept: view.kept, routine: view.routine),
                  const SizedBox(height: 30),
                  const Heading('Your data'),
                  _Backup(opCount: view.opCount),
                  const SizedBox(height: 30),
                  _Arrived(ladder: view.ladder),
                  const SizedBox(height: 30),
                  _Exams(exams: view.exams, names: view.examName),
                ],
              ),
            ),
          ),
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
        Row(
          children: [
            for (int i = 0; i < _week.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _DayChip(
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
        const SizedBox(height: 12),
        Segmented<int>(
          options: [for (final (int h, _) in _times) h],
          selected: routine.hour,
          label: (int h) =>
              _times.firstWhere((t) => t.$1 == h, orElse: () => (h, '$h:00')).$2,
          onChanged: (int h) => _write(context, hour: h),
        ),
        const SizedBox(height: 12),
        Segmented<int>(
          options: [for (final (int m, _) in _lengths) m],
          selected: routine.minutes,
          label: (int m) => _lengths
              .firstWhere((l) => l.$1 == m, orElse: () => (m, '$m min'))
              .$2,
          onChanged: (int m) => _write(context, minutes: m),
        ),
        const SizedBox(height: 10),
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

/// One day of the week, on or off.
class _DayChip extends StatelessWidget {
  const _DayChip({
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
          decoration: BoxDecoration(
            color: on ? p.surfaceSunk : p.surface,
            borderRadius: BorderRadius.circular(R.chip),
            border: on
                ? Border.all(color: p.inkFaint, width: M.hair * 2)
                : (p.isDark
                      ? Border.all(color: p.rule, width: M.hair)
                      : null),
          ),
          child: Text(
            letter,
            maxLines: 1,
            style: Typo.label.copyWith(color: on ? p.ink : p.inkFaint),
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
  bool _busy = false;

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
        Panel(
          children: [
            AppRow(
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
          ],
        ),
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

/// The receipt: what has arrived, most recent first, each with the reason it
/// did, and one row that turns on everything still waiting.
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
          Panel(
            children: [
              for (int i = 0; i < arrived.length; i++) ...[
                if (i > 0)
                  RowRule(inset: RowRule.forRow(context, hasTile: false)),
                AppRow(
                  title: _featureName(arrived[i].feature),
                  subtitle: _receipt(arrived[i]),
                  // A receipt is read, not followed. No chevron, no tap — the
                  // feature already lives wherever it lives.
                  chevron: false,
                ),
              ],
              if (anyWaiting) ...[
                if (arrived.isNotEmpty)
                  RowRule(inset: RowRule.forRow(context, hasTile: false)),
                AppRow(
                  title: 'Turn everything on',
                  subtitle: 'Reveal every feature now, without waiting for it.',
                  chevron: false,
                  onTap: () => _enableAll(context),
                ),
              ],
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
      'exams_chosen' => 'With a second exam',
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
    _ => id,
  };
}

/// The exams this is all for. Chosen ones first; the rest addable, each showing
/// how much of it is already yours — because a second exam is an overlay on the
/// first, not a second syllabus from scratch (ADR-0003).
class _Exams extends StatelessWidget {
  const _Exams({required this.exams, required this.names});

  final List<ExamStanding> exams;

  /// **Passed down rather than looked up.** `CoreHost.of` throws where there is
  /// no host, and the camera shoots this screen standing on its own.
  final String Function(String) names;

  @override
  Widget build(BuildContext context) {
    // Chosen first, because those are the ones a reader came to check - then
    // everything else. Within each group, by the name on the row rather than
    // the id behind it; the core answers in id order and that is not what
    // anybody is reading. See the same rule in `arrival.dart`.
    int byName(ExamStanding a, ExamStanding b) =>
        names(a.id).toLowerCase().compareTo(names(b.id).toLowerCase());
    final List<ExamStanding> ordered = [
      ...exams.where((ExamStanding e) => e.chosen).toList()..sort(byName),
      ...exams.where((ExamStanding e) => !e.chosen).toList()..sort(byName),
    ];
    if (ordered.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Exams'),
        Panel(
          children: [
            for (int i = 0; i < ordered.length; i++) ...[
              if (i > 0)
                RowRule(inset: RowRule.forRow(context, hasTile: false)),
              _ExamRow(exam: ordered[i], names: names),
            ],
          ],
        ),
      ],
    );
  }
}

class _ExamRow extends StatelessWidget {
  const _ExamRow({required this.exam, required this.names});

  final ExamStanding exam;
  final String Function(String) names;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    if (exam.chosen) {
      return AppRow(
        title: names(exam.id),
        subtitle: '${exam.concepts} concepts',
        trailing: Text(
          'Chosen',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        chevron: false,
      );
    }
    return AppRow(
      title: names(exam.id),
      // Lead with the overlap when there is one — the number that makes "an
      // overlay, not a restart" true rather than a promise.
      subtitle: exam.shares > 0
          ? '${exam.shares} shared with your syllabus'
          : '${exam.concepts} concepts',
      trailing: Text('Add', style: Typo.caption.copyWith(color: p.inkSoft)),
      chevron: false,
      onTap: () => CoreHost.actOn(
        context,
      ).act((brain) => brain.chooseExam(exam.id, DateTime.now())),
    );
  }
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
