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
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'note.dart';

/// Opens the list, grown out of [origin].
void showTasks(BuildContext origin) {
  showGrown(
    origin,
    title: 'To do',
    body: (BuildContext c) => const TasksSheet(),
  );
}

/// Opens one task, grown out of [origin] - stacked on the list when it is
/// opened from it: done, a time, or off the list.
void showTask(BuildContext origin, String task) {
  showGrown(
    origin,
    title: CoreHost.maybeOf(origin)?.tasks.find(task)?.title ?? 'To do',
    body: (BuildContext c) => TaskSheet(task: task),
  );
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
    Feel.done();
    // **Asked now, at the moment of value**, and never at launch.
    unawaited(core.nudges.ask());
    setState(() {});
    ShellScope.maybeOf(context)?.say?.call(
      'Added to To do',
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
      Feel.refused();
      setState(() => _refused = refused.message);
      return;
    }
    Feel.done();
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
    final Paper p = Paper.of(context);
    final TasksView tasks =
        (widget.view ?? CoreHost.maybeOf(context))?.tasks ?? TasksView.none;
    final DateTime now = widget.now ?? DateTime.now();
    final IntentionRead? read = _read;
    final NoteIntentions found = _found();
    final List<NoteIntention> shownFound = _allFound
        ? found.intentions
        : found.intentions.take(_fewFound).toList();
    final String? refused = _refused;

    return ListSheet(
      lead:
          'Anything you mean to do, with a date or without. The ones with a '
          'date are planned into your day.',
      head: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // **Asked where it matters, once a time has been given**
          // (ADR-0122): without the grant a reminder may ring up to ten
          // minutes late.
          if (_exact == false &&
              tasks.open.any((TaskRow t) => t.planned != null)) ...<Widget>[
            PaperRow(
              title: 'Ring reminders on time',
              sub:
                  'Without this, Android may ring one up to ten '
                  'minutes late',
              subLines: 2,
              onTap: (BuildContext _) async {
                await CoreHost.maybeActOn(context)?.nudges.askExact();
                if (mounted) setState(() => _exact = null);
              },
            ),
            const SizedBox(height: PaperSpace.s4),
          ],
          PaperField(
            controller: _title,
            hint: 'What needs doing',
            autofocus: widget.adding,
            onChanged: (String text) => setState(() {
              _refused = null;
              _read = _readOf(text);
            }),
          ),
          const SizedBox(height: PaperSpace.s3),
          PaperChoice<String>(
            heard: 'Due',
            options: <(String, String)>[
              (_anyTime, _anyTime),
              for (final WhenChoice c in dueChoices(now)) (c.label, c.label),
            ],
            chosen: _due,
            onChoose: (String option) => setState(() => _due = option),
          ),
          if (refused != null) ...<Widget>[
            const SizedBox(height: PaperSpace.s2),
            Text(refused, style: PaperType.small.copyWith(color: p.ink)),
          ],
          PaperRow(
            title: read != null && read.title != _title.text.trim()
                ? 'Add \u201c${read.title}\u201d'
                : 'Add it',
            sub: _due != _anyTime
                ? 'Due ${dueChoices(now).firstWhere((WhenChoice c) => c.label == _due).says}'
                : read != null && read.timed
                ? '${intentionSaid(read, now)} · from what you typed'
                : 'No date yet',
            onTap: (BuildContext _) => _add(),
          ),
        ],
      ),
      sections: <SheetSection>[
        SheetSection(
          label: 'In your notes · ${found.total}',
          rows: <Widget>[
            for (final NoteIntention f in shownFound)
              PaperRow(
                title: f.read.title,
                sub: <String>[
                  if (f.read.timed) intentionSaid(f.read, now),
                  'From ${f.noteTitle ?? 'a note'}',
                ].join(' · '),
                value: 'Add',
                onTap: (BuildContext _) => _take(f),
              ),
            if (found.intentions.length > shownFound.length)
              PaperRow(
                title: '${found.intentions.length - shownFound.length} more',
                sub: 'Every line in your notes that says to do it',
                onTap: (BuildContext _) => setState(() => _allFound = true),
              ),
          ],
        ),
        SheetSection(
          label: 'Still to do',
          rows: <Widget>[
            for (final TaskRow t in tasks.open)
              PaperRow(
                title: t.title,
                sub: taskSaid(t, now),
                chevron: true,
                onTap: (BuildContext row) => showTask(row, t.task),
              ),
          ],
        ),
        SheetSection(
          label: 'Done lately',
          rows: <Widget>[
            for (final TaskRow t in tasks.done)
              PaperRow(
                title: t.title,
                sub: 'Done',
                chevron: true,
                onTap: (BuildContext row) => showTask(row, t.task),
              ),
          ],
        ),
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
  const TaskSheet({super.key, required this.task, this.view, this.write});

  final String task;

  /// The answers to draw from; null reads the host's.
  final CoreView? view;

  /// The answer, in place of the core, in a test: `done`, `not_done`,
  /// `planned` (with when) or `dropped` - and `undo` from the toast.
  final void Function(String answer, DateTime? planned)? write;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final TaskRow? t = (view ?? CoreHost.maybeOf(context))?.tasks.find(task);
    // Dropped on another device while this was open: nothing left to decide.
    if (t == null) return const PaperEmpty('This is no longer in To do.');
    final DateTime now = DateTime.now();
    final String? line = t.line;
    final String? note = t.note;

    return ListSheet(
      head: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            taskSaid(t, now),
            style: PaperType.body.copyWith(color: p.inkSoft),
          ),
          if (line != null) ...<Widget>[
            const SizedBox(height: PaperSpace.s3),
            Text(
              '“$line”',
              style: PaperType.body.copyWith(color: p.ink, height: 1.5),
            ),
          ],
        ],
      ),
      sections: <SheetSection>[
        SheetSection(
          rows: <Widget>[
            if (!t.done)
              PaperRow(
                title: 'Done',
                sub: 'Off today’s plan, kept under done',
                onTap: (BuildContext row) => _answer(
                  row,
                  'done',
                  (Brain b) => b.markTask(t.task, true, DateTime.now()),
                  said: 'Done',
                  undo: (Brain b) => b.markTask(t.task, false, DateTime.now()),
                ),
              )
            else
              PaperRow(
                title: 'Not done after all',
                sub: 'Back in To do',
                onTap: (BuildContext row) => _answer(
                  row,
                  'not_done',
                  (Brain b) => b.markTask(t.task, false, DateTime.now()),
                ),
              ),
            if (!t.done)
              for (final WhenChoice choice in comeBackChoices(now))
                PaperRow(
                  title: choice.label,
                  sub: 'Plan it for ${choice.says}',
                  onTap: (BuildContext row) {
                    final CoreHostState? core = CoreHost.maybeActOn(row);
                    if (_answer(
                      row,
                      'planned',
                      planned: choice.when,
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
                    )) {
                      unawaited(core?.nudges.ask());
                    }
                  },
                ),
            if (note != null)
              PaperRow(
                title: 'Open the note',
                sub: t.noteTitle ?? 'Where the line came from',
                chevron: true,
                onTap: (BuildContext row) => Grown.handOff(
                  row,
                  (BuildContext from) => showNote(from, note),
                ),
              ),
            PaperRow(
              title: 'Take it off To do',
              sub: 'Not doing it. Nothing is counted against you.',
              onTap: (BuildContext row) => _answer(
                row,
                'dropped',
                (Brain b) => b.dropTask(t.task, DateTime.now()),
                said: 'Off To do',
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
  /// (`mobile-ux`: undo beats confirm). False when the core refused: the
  /// refusal is felt and the sheet stays.
  bool _answer(
    BuildContext context,
    String answer,
    void Function(Brain) op, {
    DateTime? planned,
    String? said,
    void Function(Brain)? undo,
  }) {
    final void Function(String, DateTime?)? given = write;
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (given != null) {
      given(answer, planned);
    } else if (!sheetWrite(core, op)) {
      return false;
    }
    sheetDone(
      context,
      said,
      action: undo == null ? null : 'Undo',
      onAction: undo == null
          ? null
          : () => given != null ? given('undo', null) : sheetWrite(core, undo),
    );
    return true;
  }
}
