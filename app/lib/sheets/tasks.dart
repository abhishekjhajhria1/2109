/// What the reader means to do (ADR-0103).
///
/// The one sentence: **what have I said I would do, and when?**
///
/// A line to write one down, the open ones soonest first, and the few most
/// recently done. **Nothing here is counted.** No tally of what was done, no
/// percentage of the list, no streak of days with everything ticked — a list of
/// things done is a record, and a number made from it is a score (ADR-0103
/// section 5). The day plan on Today is where these are given a time; this is
/// where they are kept.
///
/// ## What the reader said, read (ADR-0116)
///
/// The line reads its own words as they are typed: *call Mum tomorrow at 6* is
/// added as *Call Mum*, reminding at six tomorrow, and the row says so before
/// the tap - a chip the reader picks wins. Under it, *In your notes*: lines
/// written lately that say what the reader means to do and are not on the list
/// yet, each one tap from it.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/prefs.dart' show Segmented;
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'note.dart';

/// Opens the list.
void showTasks(BuildContext context) {
  showSheet(context, (BuildContext c) => const TasksSheet());
}

/// The list, opened to add to it: *Add > Reminder*. The keyboard comes up in
/// the line at once (R0) - the tap was the reader saying they have something
/// to write.
void showReminder(BuildContext context) {
  showSheet(context, (BuildContext c) => const TasksSheet(adding: true));
}

/// Opens one task: done, a time, or off the list.
void showTask(BuildContext context, String task) {
  showSheet(context, (BuildContext c) => TaskSheet(task: task));
}

class TasksSheet extends StatefulWidget {
  const TasksSheet({
    super.key,
    this.view,
    this.now,
    this.read,
    this.found,
    this.adding = false,
  });

  /// Opened to add a line: the line takes focus at once.
  final bool adding;

  /// The answers to draw from. Null reads the host's; a sheet with no host —
  /// the camera, a test — draws an empty list rather than failing.
  final CoreView? view;

  /// The moment the dates are said from. Null in the app, where it is now;
  /// the camera fixes it, or "today at 7 pm" makes a golden that fails every
  /// morning.
  final DateTime? now;

  /// What the core reads in typed words, for a test with no live core. Null
  /// in the app, which asks the core.
  final IntentionRead? Function(String text)? read;

  /// What the notes say to do, likewise.
  final NoteIntentions Function()? found;

  @override
  State<TasksSheet> createState() => _TasksSheetState();
}

class _TasksSheetState extends State<TasksSheet> {
  final TextEditingController _title = TextEditingController();

  /// Which deadline the next task gets: none, or one of [dueChoices]' labels.
  String _due = _anyTime;

  /// What the core said when it refused, shown under the field.
  String? _refused;

  static const String _anyTime = 'Any time';

  /// What the core read in the line as typed, or null (ADR-0116).
  IntentionRead? _read;

  /// Whether every line found in the notes is shown, not the first few.
  bool _allFound = false;

  /// How many found lines are shown before *more*.
  static const int _fewFound = 3;

  /// Whether reminders may ring at their exact minute (ADR-0122). Null until
  /// the phone has said; asked only here, where a reader gives tasks times.
  bool? _exact;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_exact == null) unawaited(_lookExact());
  }

  Future<void> _lookExact() async {
    final bool? allowed = await CoreHost.maybeActOn(
      context,
    )?.nudges.exactAllowed();
    if (!mounted || allowed == null) return;
    setState(() => _exact = allowed);
  }

  IntentionRead? _readOf(String text) {
    if (text.trim().isEmpty) return null;
    final IntentionRead? Function(String)? given = widget.read;
    if (given != null) return given(text);
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return null;
    return IntentionRead.parse(brain.intentionRead(text));
  }

  /// [_found]'s last answer, and the core's view it was asked under. The
  /// sheet rebuilds on every keystroke; the notes change only with the log.
  NoteIntentions? _foundCache;
  Object? _foundFor;

  NoteIntentions _found() {
    final NoteIntentions Function()? given = widget.found;
    if (given != null) return given();
    final CoreView? view = CoreHost.maybeOf(context);
    final NoteIntentions? cached = _foundCache;
    if (cached != null && identical(view, _foundFor)) return cached;
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return NoteIntentions.none;
    _foundFor = view;
    return _foundCache = NoteIntentions.parse(brain.noteIntentions());
  }

  /// One line of a note onto the list, and undone from the toast.
  void _take(NoteIntention found) {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    String? made;
    core.act(
      (Brain brain) => made = brain.addNoteIntention(
        noteId: found.note,
        blockId: found.block,
        line: found.line,
        at: DateTime.now(),
      ),
    );
    final String? task = made;
    if (task == null) return;
    Feel.captured();
    // **Asked now, at the moment of value**, and never at launch.
    unawaited(core.nudges.ask());
    setState(() {});
    ShellScope.maybeOf(context)?.say?.call(
      'On your list',
      action: 'Undo',
      onAction: () => core.act((Brain b) => b.dropTask(task, DateTime.now())),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _add() {
    final String title = _title.text.trim();
    if (title.isEmpty) return;
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    final DateTime now = DateTime.now();
    final DateTime? due = _due == _anyTime
        ? null
        : dueChoices(now).firstWhere((WhenChoice c) => c.label == _due).when;
    final IntentionRead? read = _read;
    try {
      if (due == null && read != null && read.timed) {
        // The core titles and times it from the words (ADR-0116).
        core.act((Brain brain) => brain.addIntention(title, now));
        unawaited(core.nudges.ask());
      } else {
        core.act(
          (Brain brain) =>
              brain.setTask(title: read?.title ?? title, due: due, at: now),
        );
      }
    } on BrainError catch (refused) {
      setState(() => _refused = refused.message);
      return;
    }
    Feel.captured();
    // **Cleared only once it is in the log**, so a refusal leaves what was
    // typed where it was (nothing typed is lost).
    _title.clear();
    setState(() {
      _refused = null;
      _read = null;
      _due = _anyTime;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TasksView tasks =
        (widget.view ?? CoreHost.maybeOf(context))?.tasks ?? TasksView.none;
    final DateTime now = widget.now ?? DateTime.now();
    final IntentionRead? read = _read;
    final NoteIntentions found = _found();
    final List<NoteIntention> shownFound = _allFound
        ? found.intentions
        : found.intentions.take(_fewFound).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Things to do'),
        Text(
          'Anything you mean to do, with a date or without. The ones with a '
          'date are planned into your day.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        // **Asked where it matters, once a time has been given** (ADR-0122):
        // without the grant a reminder may ring up to ten minutes late.
        if (_exact == false &&
            tasks.open.any((TaskRow t) => t.planned != null)) ...<Widget>[
          const SizedBox(height: 10),
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                title: 'Ring reminders on time',
                subtitle:
                    'Without this, Android may ring one up to ten '
                    'minutes late',
                subtitleLines: 2,
                onTap: () async {
                  await CoreHost.maybeActOn(context)?.nudges.askExact();
                  if (mounted) setState(() => _exact = null);
                },
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Writing(
          controller: _title,
          hint: 'What needs doing',
          autofocus: widget.adding,
          onChanged: (String text) => setState(() {
            _refused = null;
            _read = _readOf(text);
          }),
        ),
        const SizedBox(height: 12),
        Segmented<String>(
          options: <String>[
            _anyTime,
            for (final WhenChoice c in dueChoices(now)) c.label,
          ],
          selected: _due,
          label: (String option) => option,
          onChanged: (String option) => setState(() => _due = option),
        ),
        if (_refused != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(_refused!, style: Typo.sub.copyWith(color: p.ink)),
        ],
        const SizedBox(height: 4),
        // **A row, not a ledger**: the date control above already ends in a
        // rule, and a ledger's own would draw a second one a few points
        // under it.
        AppRow(
          flat: true,
          chevron: false,
          title: read != null && read.title != _title.text.trim()
              ? 'Add \u201c${read.title}\u201d'
              : 'Add it',
          subtitle: _due != _anyTime
              ? 'Due ${dueChoices(now).firstWhere((WhenChoice c) => c.label == _due).says}'
              : read != null && read.timed
              ? '${intentionSaid(read, now)} · from what you typed'
              : 'No date yet',
          onTap: _add,
        ),
        if (found.intentions.isNotEmpty) ...<Widget>[
          const SizedBox(height: M.blockGap),
          SectionLabel('In your notes · ${found.total}'),
          Ledger(
            children: <Widget>[
              for (final NoteIntention f in shownFound)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: f.read.title,
                  subtitle: <String>[
                    if (f.read.timed) intentionSaid(f.read, now),
                    'From ${f.noteTitle ?? 'a note'}',
                  ].join(' · '),
                  trailing: Text('Add', style: Typo.sub.copyWith(color: p.ink)),
                  onTap: () => _take(f),
                ),
              if (found.intentions.length > shownFound.length)
                AppRow(
                  flat: true,
                  title: '${found.intentions.length - shownFound.length} more',
                  subtitle: 'Every line in your notes that says to do it',
                  onTap: () => setState(() => _allFound = true),
                ),
            ],
          ),
        ],
        if (tasks.open.isNotEmpty) ...<Widget>[
          const SizedBox(height: M.blockGap),
          const SectionLabel('Still to do'),
          Ledger(
            children: <Widget>[
              for (final TaskRow t in tasks.open)
                AppRow(
                  flat: true,
                  title: t.title,
                  subtitle: taskSaid(t, now),
                  onTap: () => showTask(context, t.task),
                ),
            ],
          ),
        ],
        if (tasks.done.isNotEmpty) ...<Widget>[
          const SizedBox(height: M.blockGap),
          const SectionLabel('Done lately'),
          Ledger(
            children: <Widget>[
              for (final TaskRow t in tasks.done)
                AppRow(
                  flat: true,
                  title: t.title,
                  subtitle: 'Done',
                  onTap: () => showTask(context, t.task),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// When what the core read will remind and be due, in one line (ADR-0116).
String intentionSaid(IntentionRead read, DateTime now) {
  final DateTime? planned = read.planned;
  final DateTime? due = read.due;
  return <String>[
    if (planned != null) 'Reminds you ${daySaid(planned, now)}',
    if (due != null)
      read.allDay ? 'Due ${dayNamed(due, now)}' : 'Due ${daySaid(due, now)}',
  ].join(' · ');
}

/// A task's dates and where it came from, in one line.
String taskSaid(TaskRow t, DateTime now) {
  final List<String> parts = <String>[
    if (t.planned != null) 'Planned ${daySaid(t.planned!, now)}',
    if (t.due != null) 'Due ${daySaid(t.due!, now)}',
    if (t.note != null) 'From ${t.noteTitle ?? 'a note'}',
  ];
  return parts.isEmpty ? 'No date' : parts.join(' · ');
}

/// One task, and the four honest answers to it.
///
/// One tap writes the op and closes the sheet, as the remind sheet does: there
/// is no Save to forget. **None of the answers is louder than the others** —
/// taking something off the list is as real an answer as doing it.
class TaskSheet extends StatelessWidget {
  const TaskSheet({super.key, required this.task, this.view});

  final String task;

  /// The answers to draw from; null reads the host's.
  final CoreView? view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TaskRow? t = (view ?? CoreHost.maybeOf(context))?.tasks.find(task);
    // Dropped on another device while this was open: nothing left to decide.
    if (t == null) {
      return Text(
        'This is no longer on your list.',
        style: Typo.body.copyWith(color: p.inkSoft),
      );
    }
    final DateTime now = DateTime.now();
    final String? line = t.line;
    final String? note = t.note;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(taskSaid(t, now), style: Typo.body.copyWith(color: p.inkSoft)),
        if (line != null) ...<Widget>[
          const SizedBox(height: 12),
          Text('“$line”', style: Typo.body.copyWith(color: p.ink, height: 1.5)),
        ],
        const SizedBox(height: 16),
        Ledger(
          children: <Widget>[
            if (!t.done)
              AppRow(
                flat: true,
                chevron: false,
                title: 'Done',
                subtitle: 'Off today’s plan, kept under done',
                onTap: () {
                  Feel.done();
                  _answer(
                    context,
                    (Brain b) => b.markTask(t.task, true, DateTime.now()),
                    said: 'Done',
                    undo: (Brain b) =>
                        b.markTask(t.task, false, DateTime.now()),
                  );
                },
              )
            else
              AppRow(
                flat: true,
                chevron: false,
                title: 'Not done after all',
                subtitle: 'Back on the list',
                onTap: () => _answer(
                  context,
                  (Brain b) => b.markTask(t.task, false, DateTime.now()),
                ),
              ),
            if (!t.done)
              for (final WhenChoice choice in comeBackChoices(now))
                AppRow(
                  flat: true,
                  chevron: false,
                  title: choice.label,
                  subtitle: 'Plan it for ${choice.says}',
                  onTap: () {
                    _answer(
                      context,
                      (Brain b) => b.setTask(
                        task: t.task,
                        title: t.title,
                        due: t.due,
                        planned: choice.when,
                        minutes: t.minutes,
                        concept: t.concept,
                        note: t.note,
                        line: t.line,
                        reply: t.reply,
                        at: DateTime.now(),
                      ),
                    );
                    unawaited(CoreHost.maybeActOn(context)?.nudges.ask());
                  },
                ),
            if (note != null)
              AppRow(
                flat: true,
                title: 'Open the note',
                subtitle: t.noteTitle ?? 'Where the line came from',
                onTap: () {
                  ShellScope.of(context).dismissTop();
                  showNote(context, note);
                },
              ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Take it off the list',
              subtitle: 'Not doing it. Nothing is counted against you.',
              onTap: () => _answer(
                context,
                (Brain b) => b.dropTask(t.task, DateTime.now()),
                said: 'Off the list',
                // **Written again, whole**, rather than an "undrop" op that
                // does not exist: a `TaskSet` after a `TaskDropped` is the
                // task back, and the log keeps both.
                // Done is its own op, so a task that was done comes back done.
                undo: (Brain b) {
                  b.setTask(
                    task: t.task,
                    title: t.title,
                    due: t.due,
                    planned: t.planned,
                    minutes: t.minutes,
                    concept: t.concept,
                    note: t.note,
                    line: t.line,
                    reply: t.reply,
                    at: DateTime.now(),
                  );
                  if (t.done) b.markTask(t.task, true, DateTime.now());
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Writes the answer through the one write path and closes - and, for an
  /// answer that can be taken back, says so at the foot with the way back
  /// (`mobile-ux`: undo beats confirm).
  static void _answer(
    BuildContext context,
    void Function(Brain) op, {
    String? said,
    void Function(Brain)? undo,
  }) {
    final CoreHostState core = CoreHost.actOn(context);
    final ShellScope shell = ShellScope.of(context);
    core.act(op);
    shell.dismissTop();
    if (said != null) {
      shell.say?.call(
        said,
        action: undo == null ? null : 'Undo',
        onAction: undo == null ? null : () => core.act(undo),
      );
    }
  }
}
