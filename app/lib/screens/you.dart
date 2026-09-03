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
import 'arrival.dart' show examName;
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
                  const Heading('Your data'),
                  const _Backup(),
                  const SizedBox(height: 30),
                  _Arrived(ladder: view.ladder),
                  const SizedBox(height: 30),
                  _Exams(exams: view.exams),
                ],
              ),
            ),
          ),
        ),
      ],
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
  const _Backup();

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
    // Optional on purpose: this row renders with no core above it, which is how
    // the camera sees it. Zero entries reads as an honest "nothing yet" rather
    // than taking the screen down.
    final int ops = CoreHost.maybeActOn(context)?.brain?.opCount ?? 0;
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
  const _Exams({required this.exams});

  final List<ExamStanding> exams;

  @override
  Widget build(BuildContext context) {
    final List<ExamStanding> ordered = [
      ...exams.where((ExamStanding e) => e.chosen),
      ...exams.where((ExamStanding e) => !e.chosen),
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
              _ExamRow(exam: ordered[i]),
            ],
          ],
        ),
      ],
    );
  }
}

class _ExamRow extends StatelessWidget {
  const _ExamRow({required this.exam});

  final ExamStanding exam;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    if (exam.chosen) {
      return AppRow(
        title: examName(exam.id),
        subtitle: '${exam.concepts} concepts',
        trailing: Text(
          'Chosen',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        chevron: false,
      );
    }
    return AppRow(
      title: examName(exam.id),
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
