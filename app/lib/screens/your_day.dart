/// Today, in the new look (ADR-0191): the day as drawn and approved on
/// 6 Dec 2026.
///
/// Top to bottom:
///
/// - **the date**, the core's;
/// - **one sentence** in Bricolage - what is on now and what comes next -
///   chosen by the clock from the core's `said_from`, and rewriting itself
///   word by word when it changes ([SayLine]);
/// - **Day | Week**, two words and one ink marker; a two-finger pinch also
///   switches, in and out;
/// - **the rows**: what today already held (four or more fold into one
///   quiet line), then **now** - bigger, with *Start* when there is
///   something to start - then **Needs you**, then **Later today**, with the
///   core's *Free until 4:00* between rows where a stretch is free, and its
///   *At work until 6:00* where work hours begin (ADR-0192). Work hours are
///   a line, not a row: nothing to tick or open, and the meetings and
///   lunchtime plans inside them are rows of their own. A stretch already
///   under way stands just before now's row; one already over is gone.
/// - **Get back to** (ADR-0194): the people the reader means to answer, the
///   one who has waited longest first, each with when they wrote and the
///   core's line - *WhatsApp, while you were busy*. A tick is *Replied*
///   (`TaskDone`); a tap opens their sheet.
/// - **Due soon**, at the foot (feat-deadlines): the core's week ahead of
///   deadlines, late first, each with its day and time, the exam among them
///   with no tick. A tick writes `TaskDone`; a tap opens its sheet - when,
///   where from, when it will ring (ADR-0193), *Done* and *Later*.
///
/// **Calm or Pastel** (Settings, Look): plain rows with a hairline between,
/// or each row on the soft fill the core named for its kind. Colour is never
/// the only signal - each filled row says its kind word to a screen reader,
/// and a done row is struck (I-35).
///
/// **A tick writes the op the core named** (`tick`): `TaskDone`,
/// `ClassMarked` or `ExerciseLogged`, after the pen has drawn it - and only
/// a done task can be unticked, because only it has an inverse. A row that
/// cannot be ticked has no tick.
///
/// **Once a day the day draws itself to now**: one ink rule grows down the
/// margin to the now row and the rows arrive as it reaches them (700 ms).
/// Any touch finishes it. Never under Reduce Motion, in a test or in the
/// camera.
///
/// Every sentence on this screen is the core's except the interface words:
/// *Day*, *Week*, *Now*, *Start*, *Needs you*, *Later today*, *Get back
/// to*, *Due soon*, *Earlier*, *Did you go?* and the empty Needs-you line.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/beat.dart';
import '../core/brain.dart';
import '../core/messages.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/motion.dart' show reduced;
import '../design/paper/kit.dart';
import '../design/paper/pict.dart';
import '../design/paper/say.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../sheets/block.dart';
import '../sheets/concept.dart';
import '../sheets/due.dart';
import '../sheets/edit_today.dart';
import '../sheets/focus.dart' show FocusStartRow;
import '../sheets/goals.dart' show showGoalForm;
import '../sheets/health.dart' show showHealth;
import '../sheets/life.dart' show showLife;
import '../sheets/money.dart' show showMoney;
import '../sheets/note.dart' show showNote;
import '../sheets/week.dart' show showWeek;
import '../sheets/get_back.dart';
import '../sheets/practice.dart';
import '../sheets/skill_form.dart' show showSkillForm;
import '../shell/prefs.dart';
import 'day_tiles.dart';
import 'desk.dart' show openResurfaced;
import 'first_steps.dart';
import 'needs_you.dart';
import 'your_week.dart';

/// Writes a tick in place of the core, in a test: `task_done` with `task`
/// and `done`, or a life op's kind and fields.
typedef DayWrite = void Function(String kind, Map<String, Object?> fields);

/// The destination.
class YourDay extends StatefulWidget {
  const YourDay({
    super.key,
    required this.view,
    this.onReview,
    this.clock,
    this.write,
    this.drawToNow = false,
    this.messaging,
  });

  final CoreView view;

  /// Review, pushed over everything from the app's root.
  final VoidCallback? onReview;

  /// Now; the phone's clock by default, a fixed instant in a test.
  final DateTime Function()? clock;

  /// The ops, in place of the core, in a test.
  final DayWrite? write;

  /// Whether the day may draw itself to now on the first open of a day:
  /// the app says yes; a test and the camera do not.
  final bool drawToNow;

  /// The phone's messaging, for *While you were busy*'s count.
  final Messaging? messaging;

  @override
  State<YourDay> createState() => _YourDayState();
}

class _YourDayState extends State<YourDay> with TickerProviderStateMixin {
  /// 0 is the day, 1 the week.
  late final AnimationController _zoom = AnimationController.unbounded(
    vsync: this,
  );

  /// The once-a-day drawing, 0 to 1 over [PaperMs.draw].
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: PaperMs.of(PaperMs.draw),
    value: 1,
  );

  /// After the drawing: the rows past now fade in.
  late final AnimationController _after = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );

  bool _week = false;
  bool _foldOpen = false;

  /// Rows ticked whose op is waiting for the pen to land, by key.
  final Map<String, bool> _ticking = <String, bool>{};

  /// Of those, the ones whose op has been written: the next answer from the
  /// core holds them, so they are let go then - and only they. A re-read
  /// for anything else (the minute, a message) while the pen is still
  /// landing leaves a tick where it is, rather than unticking it for 300 ms.
  final Set<String> _written = <String>{};

  /// The pinch in progress: each finger's start and where it is now.
  final Map<int, (Offset, Offset)> _fingers = <int, (Offset, Offset)>{};
  bool _pinched = false;

  /// The day's rows, measured once laid out, for the drawing's rule.
  final GlobalKey _rows = GlobalKey();
  final GlobalKey _nowRow = GlobalKey();
  double _ruleTo = 0;

  Beat? _minute;

  DateTime get _now => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    // Now moves on: the sentence and the now row follow it, on each minute,
    // while Today is the screen showing and the app is in front (ADR-0200).
    if (widget.clock == null) {
      _minute = Beat(
        every: const Duration(minutes: 1),
        onBeat: () {
          if (mounted) setState(() {});
        },
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeDraw());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell mutes every destination but the current one.
    _minute?.seen = TickerMode.valuesOf(context).enabled;
  }

  @override
  void didUpdateWidget(YourDay old) {
    super.didUpdateWidget(old);
    // The core has answered: what was ticked and written is in the day now.
    if (!identical(old.view, widget.view)) {
      _ticking.removeWhere((String key, bool _) => _written.contains(key));
      _written.clear();
    }
  }

  @override
  void dispose() {
    _minute?.dispose();
    _zoom.dispose();
    _draw.dispose();
    _after.dispose();
    super.dispose();
  }

  // ---- the once-a-day drawing ----

  static String _dayKey(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  void _maybeDraw() {
    if (!mounted || !widget.drawToNow || reduced(context)) return;
    final Settings? s = SettingsHost.maybeOf(context);
    final String today = _dayKey(_now);
    if (s == null || s.drawnOn == today) return;
    final RenderObject? rows = _rows.currentContext?.findRenderObject();
    final RenderObject? now = _nowRow.currentContext?.findRenderObject();
    // Not laid out (the week is showing): the day is not used up, and the
    // drawing plays the next time Today opens on the day.
    if (rows is! RenderBox || !rows.hasSize) return;
    SettingsHost.set(context, s.copyWith(drawnOn: today));
    _ruleTo = now is RenderBox && now.hasSize
        ? now.localToGlobal(Offset.zero, ancestor: rows).dy + 30
        : rows.size.height;
    setState(() {
      _draw.value = 0;
      _after.value = 0;
    });
    _draw.forward().whenComplete(() {
      if (mounted) _after.forward();
    });
  }

  /// Any touch finishes the drawing.
  void _finishDrawing() {
    if (_draw.value < 1 || _after.value < 1) {
      _draw.value = 1;
      _after.value = 1;
    }
  }

  // ---- Day and Week ----

  void _setWeek(bool week) {
    if (week == _week) return;
    Feel.step();
    setState(() => _week = week);
    if (reduced(context)) {
      _zoom.value = week ? 1 : 0;
    } else {
      springTo(_zoom, week ? 1 : 0, PaperSprings.zoom);
    }
  }

  void _pointerDown(PointerDownEvent e) {
    _finishDrawing();
    _fingers[e.pointer] = (e.position, e.position);
    if (_fingers.length == 2) _pinched = false;
  }

  void _pointerMove(PointerMoveEvent e) {
    final (Offset, Offset)? f = _fingers[e.pointer];
    if (f == null) return;
    _fingers[e.pointer] = (f.$1, e.position);
    if (_fingers.length != 2 || _pinched) return;
    final List<(Offset, Offset)> two = _fingers.values.toList();
    final double was = (two[0].$1 - two[1].$1).distance;
    final double is_ = (two[0].$2 - two[1].$2).distance;
    if (was < 1) return;
    final double ratio = is_ / was;
    // Pinched in: zoom out to the week. Spread: back to the day.
    if (ratio < 0.8) {
      _pinched = true;
      _setWeek(true);
    } else if (ratio > 1.25) {
      _pinched = true;
      _setWeek(false);
    }
  }

  void _pointerUp(PointerEvent e) => _fingers.remove(e.pointer);

  // ---- ticks ----

  static String _key(DayBlock b) =>
      b.task ?? '${b.kind}-${b.starts.millisecondsSinceEpoch}';

  /// Writes the op; false when the core refused it.
  bool _write(String kind, Map<String, Object?> fields) {
    final DayWrite? given = widget.write;
    if (given != null) {
      given(kind, fields);
      return true;
    }
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return false;
    try {
      host.act((Brain b) {
        if (kind == 'task_done') {
          b.markTask(
            fields['task']! as String,
            fields['done'] == true,
            DateTime.now(),
          );
        } else {
          b.lifeOp(kind, fields);
        }
      });
    } on BrainError {
      Feel.refused();
      return false;
    }
    return true;
  }

  /// The op a tick on [b] writes, as the core named it.
  (String, Map<String, Object?>)? _tickOp(DayBlock b, bool done) =>
      switch (b.tick) {
        'task_done' when b.task != null => (
          'task_done',
          <String, Object?>{'task': b.task, 'done': done},
        ),
        'class_marked' when b.course != null && done => (
          'class_marked',
          <String, Object?>{'course': b.course, 'attended': true},
        ),
        'exercise_logged' when done => (
          'exercise_logged',
          <String, Object?>{'minutes': b.minutes},
        ),
        _ => null,
      };

  void _tick(DayBlock b, bool done) {
    final (String, Map<String, Object?>)? op = _tickOp(b, done);
    if (op == null) return;
    final String key = _key(b);
    setState(() => _ticking[key] = done);
    // The day re-sorts once the stroke has landed.
    void write() {
      if (!mounted) return;
      _written.add(key);
      if (_write(op.$1, op.$2)) {
        // Felt as the ink lands and the core has it, so a refused tick is
        // felt once, as a refusal, and never as a success first.
        if (done) Feel.done();
      } else if (mounted) {
        // Refused: the row goes back to what the core says it is.
        setState(() {
          _ticking.remove(key);
          _written.remove(key);
        });
      }
    }

    if (reduced(context) || widget.write != null) {
      write();
    } else {
      Timer(const Duration(milliseconds: 300), write);
    }
  }

  /// A tick on a row of *Due soon*: the same `TaskDone` a day row's tick
  /// writes, after the pen has drawn it. The row leaves the list on the
  /// next read, because a done task is no longer due.
  void _tickDue(String task, bool done) {
    setState(() => _ticking[task] = done);
    void write() {
      if (!mounted) return;
      _written.add(task);
      if (_write('task_done', <String, Object?>{'task': task, 'done': done})) {
        if (done) Feel.done();
      } else if (mounted) {
        setState(() {
          _ticking.remove(task);
          _written.remove(task);
        });
      }
    }

    if (reduced(context) || widget.write != null) {
      write();
    } else {
      Timer(const Duration(milliseconds: 300), write);
    }
  }

  // ---- opening ----

  void _open(BuildContext row, DayBlock b, Color? fill, {String? mark}) =>
      showBlock(
        row,
        b,
        from: fill,
        mark: mark,
        onReview: widget.onReview,
        write: widget.write == null
            ? null
            : (String kind, Map<String, Object?> f) => widget.write!(kind, f),
      );

  void _start(DayBlock b) {
    switch (b.kind) {
      case 'review':
        widget.onReview?.call();
      case 'learn' when b.concept != null:
        showConcept(context, b.concept!);
      case 'practice' when b.skill != null:
        showSkill(context, b.skill!);
    }
  }

  // ---- drawing the page ----

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final double gutter = PaperSpace.gutterFor(mq.size.width);
    final DateTime now = _now;
    // The day's sentence by the clock; when the rest of the day has nothing
    // to say - day one, or after the last thing - the core's lead stands
    // (*"Your day is clear."*), as it did on the old Today. Both are the
    // core's words: this only chooses between them.
    final String daySaid = widget.view.day.saidAt(now) ?? '';
    final bool leadStands = !_week && daySaid.isEmpty;
    final String said = _week
        ? widget.view.ahead.said
        : leadStands
        ? widget.view.today.headline
        : daySaid;

    final Widget head = Padding(
      padding: EdgeInsets.fromLTRB(gutter, mq.padding.top + 22, gutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 20),
            child: Text(
              widget.view.ward.date,
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ),
          const SizedBox(height: 6),
          if (said.isNotEmpty) Semantics(header: true, child: SayLine(said)),
          // After the last thing - after bed, most often - the planner places
          // nothing, and cards still due would have no way in from Today; the
          // old Today always had one. So when the lead stands and cards are
          // due, *Start* stands under it.
          if (leadStands &&
              widget.view.today.dueCards > 0 &&
              widget.onReview != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InkButton(label: 'Start', onTap: widget.onReview),
              ),
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              label: _week ? 'Showing the week' : 'Showing the day',
              child: MarkedWords(
                words: const <String>['Day', 'Week'],
                chosen: _week ? 1 : 0,
                onChoose: (int i) => _setWeek(i == 1),
                style: PaperType.body.copyWith(
                  fontWeight: FontWeight.w500,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 500),
                  ],
                ),
                height: 44,
                markerFromBottom: 6,
                firstFlush: true,
              ),
            ),
          ),
        ],
      ),
    );

    return Listener(
      onPointerDown: _pointerDown,
      onPointerMove: _pointerMove,
      onPointerUp: _pointerUp,
      onPointerCancel: _pointerUp,
      child: ColoredBox(
        color: p.ground,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: <Widget>[
            SliverToBoxAdapter(child: head),
            SliverToBoxAdapter(
              child: AnimatedBuilder(
                animation: _zoom,
                builder: (BuildContext context, Widget? _) {
                  final double z = _zoom.value.clamp(0.0, 1.0);
                  final bool showWeek = z >= 0.5;
                  final double o = showWeek ? (z - 0.5) * 2 : 1 - z * 2;
                  final double scale = showWeek
                      ? 1.04 - 0.04 * (z - 0.5) * 2
                      : 1 - 0.04 * z * 2;
                  return Opacity(
                    opacity: o.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.topCenter,
                      child: showWeek
                          ? Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: YourWeek(
                                ahead: widget.view.ahead,
                                onToday: () => _setWeek(false),
                              ),
                            )
                          : _dayBody(context, now, gutter),
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: mq.padding.bottom + 32)),
          ],
        ),
      ),
    );
  }

  Widget _dayBody(BuildContext context, DateTime now, double gutter) {
    final Paper p = Paper.of(context);
    final DayView day = widget.view.day;
    final bool pastel =
        (SettingsHost.maybeOf(context)?.rows ?? RowColour.calm) ==
        RowColour.pastel;

    DateTime endOf(DayBlock b) =>
        b.ends ?? b.starts.add(Duration(minutes: b.minutes));
    final List<DayBlock> blocks = day.blocks;
    final int fi = blocks.indexWhere((DayBlock b) => endOf(b).isAfter(now));
    final bool live = fi >= 0 && !blocks[fi].starts.isAfter(now);

    // What today already held, then any planned block whose time has gone.
    final List<Earlier> held = <Earlier>[
      ...day.earlier,
      for (int i = 0; i < (fi < 0 ? blocks.length : fi); i++)
        Earlier(block: blocks[i], mark: 'passed'),
    ];
    final List<Earlier> foldable = held
        .where((Earlier e) => e.mark != 'asked')
        .toList();
    final bool fold = !_foldOpen && foldable.length >= 4;

    final List<Widget> rows = <Widget>[];
    int index = 0;
    bool folded = false;
    for (final Earlier e in held) {
      if (fold && e.mark != 'asked') {
        if (!folded) {
          folded = true;
          rows.add(
            _reveal(
              index++,
              _Fold(
                at: foldable.first.block.starts,
                titles: <String>[
                  for (final Earlier f in foldable) f.block.title,
                ],
                gutter: gutter,
                onTap: () => setState(() => _foldOpen = true),
              ),
            ),
          );
        }
        continue;
      }
      final String key = _key(e.block);
      final bool done = _ticking[key] ?? e.mark == 'done';
      rows.add(
        _reveal(
          index++,
          _Row(
            block: e.block,
            pastel: pastel,
            gutter: gutter,
            past: true,
            done: done,
            asks: e.mark == 'asked' && !done,
            onTick: _heldTick(e, done),
            onOpen: (BuildContext c, Color? fill) =>
                _open(c, e.block, fill, mark: e.mark),
          ),
        ),
      );
    }

    if (fi >= 0) {
      final DayBlock b = blocks[fi];
      final String key = _key(b);
      final bool done = _ticking[key] ?? false;
      final bool starts =
          !done &&
          (b.kind == 'review' ||
              (b.kind == 'learn' && b.concept != null) ||
              (b.kind == 'practice' && b.skill != null));
      final List<_Line> before = <_Line>[
        for (final FreeStretch f in day.free)
          // A free stretch before now's row, already begun, still ahead.
          if (!f.until.isAfter(b.starts) &&
              f.until.isAfter(now) &&
              (!f.from.isAfter(now) || f.from.isBefore(b.starts)))
            _Line(at: f.from, said: f.said, gutter: gutter),
        // Work hours under way, or starting by now's row: a meeting at 2
        // sits inside *At work until 6:00*, so the line comes first.
        for (final WorkStretch w in day.workHours)
          if (w.until.isAfter(now) && !w.from.isAfter(b.starts))
            _Line(at: w.from, said: w.said, gutter: gutter),
      ]..sort((_Line a, _Line c) => a.at.compareTo(c.at));
      for (final _Line l in before) {
        rows.add(_reveal(index++, l));
      }
      rows.add(
        _reveal(
          index++,
          KeyedSubtree(
            key: _nowRow,
            child: _Row(
              block: b,
              pastel: pastel,
              gutter: gutter,
              focus: true,
              live: live,
              done: done,
              onTick: b.tick == null ? null : () => _tick(b, !done),
              onOpen: (BuildContext c, Color? fill) => _open(c, b, fill),
              act: starts
                  ? InkButton(label: 'Start', onTap: () => _start(b))
                  : null,
            ),
          ),
        ),
      );
      // *Start Study mode* under the study block on now or next (ADR-0128
      // §3), only where the core says it may be offered: allowed, and a
      // block of study. Nothing starts it but the tap.
      if (b.focus && !done && b.ends != null) {
        rows.add(
          _reveal(
            index++,
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: FocusStartRow(block: b),
            ),
          ),
        );
      }
    }

    if (fi < 0) {
      // Nothing planned is left, and work is still going on or to come.
      for (final WorkStretch w in day.workHours) {
        if (w.until.isAfter(now)) {
          rows.add(
            _reveal(index++, _Line(at: w.from, said: w.said, gutter: gutter)),
          );
        }
      }
    }

    final int upto = index;
    rows.add(_later(upto, _NeedsYou(view: widget.view, gutter: gutter)));

    final List<DayBlock> later = fi < 0
        ? const <DayBlock>[]
        : blocks.sublist(fi + 1);
    // Work hours that begin after the last row: the gym at 7, then work.
    final DateTime last = fi < 0
        ? now
        : (later.isEmpty ? blocks[fi] : later.last).starts;
    final List<WorkStretch> after = fi < 0
        ? const <WorkStretch>[]
        : <WorkStretch>[
            for (final WorkStretch w in day.workHours)
              if (w.from.isAfter(last) && w.until.isAfter(now)) w,
          ];
    if (later.isNotEmpty || after.isNotEmpty) {
      rows.add(
        _later(
          upto,
          Padding(
            padding: EdgeInsets.only(top: rowsOf(context).gap),
            child: PaperLabel('Later today', gutter: gutter),
          ),
        ),
      );
      DateTime from = blocks[fi].starts;
      for (final DayBlock b in later) {
        final List<_Line> between = <_Line>[
          for (final FreeStretch f in day.free)
            if (f.from.isAfter(from) &&
                !f.until.isAfter(b.starts) &&
                f.from.isBefore(b.starts))
              _Line(at: f.from, said: f.said, gutter: gutter),
          for (final WorkStretch w in day.workHours)
            if (w.from.isAfter(from) &&
                !w.from.isAfter(b.starts) &&
                w.until.isAfter(now))
              _Line(at: w.from, said: w.said, gutter: gutter),
        ]..sort((_Line a, _Line c) => a.at.compareTo(c.at));
        for (final _Line l in between) {
          rows.add(_later(upto, l));
        }
        from = b.starts;
        final String key = _key(b);
        final bool done = _ticking[key] ?? false;
        rows.add(
          _later(
            upto,
            _Row(
              block: b,
              pastel: pastel,
              gutter: gutter,
              done: done,
              onTick: b.tick == null ? null : () => _tick(b, !done),
              onOpen: (BuildContext c, Color? fill) => _open(c, b, fill),
            ),
          ),
        );
      }
      for (final WorkStretch w in after) {
        rows.add(_later(upto, _Line(at: w.from, said: w.said, gutter: gutter)));
      }
    }

    // The sections the reader chose (ADR-0195), after the timeline, in
    // their order. **The core has already left out the empty ones and the
    // ones switched off**: every section here is drawn, and nothing on this
    // side decides whether one appears - or how it looks: a section the
    // core sends with a tile is a tile (§6), two in a row side by side.
    // *Get back to* and *Due soon* as rows keep their own rows (ADR-0194,
    // ADR-0193); every other section is the core's lines.
    final List<DaySection> sections = day.sections;
    bool afterTile = false;
    for (int i = 0; i < sections.length; i++) {
      final DaySection section = sections[i];
      if (section.tile != null) {
        final bool pair =
            i + 1 < sections.length && sections[i + 1].tile != null;
        rows.add(
          _later(
            upto,
            Padding(
              padding: EdgeInsets.fromLTRB(
                PaperSpace.fillInset,
                afterTile ? PaperSpace.tileGap : rowsOf(context).gap,
                PaperSpace.fillInset,
                0,
              ),
              child: DayTiles(
                sections: <DaySection>[section, if (pair) sections[i + 1]],
                pastel: pastel,
                onOpen: (BuildContext c, DayTile t) => _openTile(c, day, t),
                onButton: (BuildContext c, DayTile t) => _tileButton(c, day, t),
                onHold: (BuildContext c) => showEditToday(c),
              ),
            ),
          ),
        );
        afterTile = true;
        if (pair) i++;
        continue;
      }
      afterTile = false;
      rows.add(
        _later(
          upto,
          Padding(
            padding: EdgeInsets.only(top: rowsOf(context).gap),
            child: _SectionName(
              name: section.name,
              gutter: gutter,
              onHold: (BuildContext c) => showEditToday(c),
            ),
          ),
        ),
      );
      switch (section.key) {
        case 'get_back_to':
          rows.addAll(
            _getBackRows(context, day.getBackTo, upto, gutter, pastel),
          );
        case 'due_soon':
          rows.addAll(_dueRows(context, day.dueSoon, upto, gutter, pastel));
        default:
          for (final DayLine line in section.lines) {
            rows.add(
              _later(
                upto,
                _SectionLine(
                  line: line,
                  gutter: gutter,
                  onOpen: (BuildContext c) => _openLine(c, line),
                ),
              ),
            );
          }
      }
    }

    // The way into Edit Today, at the foot of the day (ADR-0195).
    rows.add(
      _later(
        upto,
        Padding(
          padding: EdgeInsets.fromLTRB(gutter - 12, 20, gutter, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Builder(
              builder: (BuildContext c) => WordButton(
                label: 'Edit Today',
                onTap: () => showEditToday(c),
              ),
            ),
          ),
        ),
      ),
    );

    final List<FirstStep> steps = widget.view.firstSteps;
    return Stack(
      children: <Widget>[
        Column(
          key: _rows,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (steps.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 8),
                child: FirstSteps(steps: steps),
              ),
            const SizedBox(height: 6),
            ...rows,
          ],
        ),
        // The drawing's rule, down the margin to now.
        AnimatedBuilder(
          animation: _draw,
          builder: (BuildContext context, Widget? _) {
            final double t = _draw.value;
            if (t >= 1 || _ruleTo <= 0) return const SizedBox.shrink();
            final double eased = t * t * (3 - 2 * t);
            return Positioned(
              left: gutter / 2 - 1,
              top: 0,
              width: 2,
              height: _ruleTo * eased,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.ink,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// The people to get back to (ADR-0194), the one who has waited longest
  /// first. Drawn as a Due soon row is: the time they wrote, who, the
  /// core's line, a tick for Replied.
  List<Widget> _getBackRows(
    BuildContext context,
    List<GetBack> replies,
    int upto,
    double gutter,
    bool pastel,
  ) {
    final List<DueSoon> drawn = <DueSoon>[
      for (final GetBack g in replies)
        DueSoon(
          task: g.task,
          title: g.person,
          due: DateTime.fromMillisecondsSinceEpoch(0),
          when: g.when,
          said: g.said,
          fill: g.fill,
          fillWord: g.fillWord,
        ),
    ];
    final double? when = _whenWidth(context, drawn);
    return <Widget>[
      for (int i = 0; i < replies.length; i++)
        _later(
          upto,
          _DueRow(
            item: drawn[i],
            pastel: pastel,
            gutter: gutter,
            when: when,
            done: _ticking[replies[i].task] ?? false,
            onTick: () => _tickDue(
              replies[i].task,
              !(_ticking[replies[i].task] ?? false),
            ),
            onOpen: (BuildContext c, Color? fill) => showGetBack(
              c,
              replies[i],
              from: fill,
              write: widget.write == null
                  ? null
                  : (String kind, Map<String, Object?> f) =>
                        widget.write!(kind, f),
            ),
          ),
        ),
    ];
  }

  /// What is due in the week ahead, late first (ADR-0193). Today's rows say
  /// their own due time, so the core leaves them out of this.
  List<Widget> _dueRows(
    BuildContext context,
    List<DueSoon> due,
    int upto,
    double gutter,
    bool pastel,
  ) {
    final double? when = _whenWidth(context, due);
    return <Widget>[
      for (final DueSoon d in due)
        _later(
          upto,
          _DueRow(
            item: d,
            pastel: pastel,
            gutter: gutter,
            when: when,
            done: d.task != null && (_ticking[d.task!] ?? false),
            onTick: d.task == null
                ? null
                : () => _tickDue(d.task!, !(_ticking[d.task!] ?? false)),
            onOpen: (BuildContext c, Color? fill) => showDue(
              c,
              d,
              from: fill,
              write: widget.write == null
                  ? null
                  : (String kind, Map<String, Object?> f) =>
                        widget.write!(kind, f),
            ),
          ),
        ),
    ];
  }

  /// Opens what a section's line names, by the core's word for it. A word
  /// this build does not know opens nothing: the line still reads.
  void _openLine(BuildContext c, DayLine line) {
    final String? id = line.id;
    switch (line.open) {
      case 'review':
        widget.onReview?.call();
      case 'timetable':
        showLife(c);
      case 'goals':
        showWeek(c);
      case 'add_goal':
        showGoalForm(c);
      case 'money':
        showMoney(c);
      case 'food_water':
        showHealth(c);
      case 'practice':
        showSkillForm(c);
      case 'skill':
        if (id != null) showSkill(c, id);
      case 'come_back':
        final Resurfaced? back = widget.view.resurfaced;
        if (back != null) openResurfaced(c, back);
      case 'note':
        if (id != null) showNote(c, id);
      case 'concept':
        if (id != null) showConcept(c, id);
    }
  }

  /// Opens what a tile names: what its section's first line would open,
  /// or, for *Get back to* and *Due soon*, the one person or deadline the
  /// tile shows, found by the core's id.
  void _openTile(BuildContext c, DayView day, DayTile tile) {
    final Color? from = _fromFill(c, tile);
    switch (tile.open) {
      case 'get_back_to':
        for (final GetBack g in day.getBackTo) {
          if (g.task != tile.id) continue;
          showGetBack(c, g, from: from, write: _sheetWrite);
          return;
        }
      case 'due_soon':
        for (final DueSoon d in day.dueSoon) {
          if (d.task != tile.id) continue;
          showDue(c, d, from: from, write: _sheetWrite);
          return;
        }
      default:
        _openLine(c, DayLine(title: tile.figure, open: tile.open, id: tile.id));
    }
  }

  /// A tile's button: a glass of water is written at once, and the tile's
  /// figure rolls up when the day comes back; anything else opens.
  void _tileButton(BuildContext c, DayView day, DayTile tile) {
    if (tile.button?.does == 'glass') {
      if (_write('water', const <String, Object?>{'glasses': 1})) Feel.done();
      return;
    }
    _openTile(c, day, tile);
  }

  /// The fill a sheet grows from, when the tile wears one.
  Color? _fromFill(BuildContext c, DayTile tile) {
    final bool pastel =
        (SettingsHost.maybeOf(c)?.rows ?? RowColour.calm) == RowColour.pastel;
    return pastel ? Paper.of(c).fill(tile.fill) : null;
  }

  /// The write a sheet is handed in a test; the real core otherwise.
  DayWrite? get _sheetWrite => widget.write == null
      ? null
      : (String kind, Map<String, Object?> f) => widget.write!(kind, f);

  /// The tap on a held row's tick: an unmarked class or a passed row can be
  /// ticked from here; a done task can be taken back; a mark or a logged
  /// session stands, its tick drawn and still.
  VoidCallback? _heldTick(Earlier e, bool done) {
    if (e.block.tick == null) return null;
    if (e.mark == 'asked' || e.mark == 'passed') {
      return done ? null : () => _tick(e.block, true);
    }
    return e.untick ? () => _tick(e.block, !done) : null;
  }

  /// A row up to now, arriving as the drawing's rule reaches it.
  Widget _reveal(int i, Widget child) => AnimatedBuilder(
    animation: _draw,
    builder: (BuildContext context, Widget? child) {
      final double t = _draw.value;
      if (t >= 1) return child!;
      final double eased = t * t * (3 - 2 * t);
      // Spread over the rule's run; each row takes its share to arrive.
      final double at = (i + 0.5) / math.max(1, i + 2);
      final double o = ((eased - at * 0.8) / 0.2).clamp(0.0, 1.0);
      return Opacity(
        opacity: o,
        child: Transform.translate(
          offset: Offset(0, 4 * (1 - o)),
          child: child,
        ),
      );
    },
    child: child,
  );

  /// A row past now, fading in once the drawing is done.
  Widget _later(int _, Widget child) => AnimatedBuilder(
    animation: _after,
    builder: (BuildContext context, Widget? child) => _after.value >= 1
        ? child!
        : Opacity(opacity: _after.value, child: child),
    child: child,
  );
}

/// `8:00`, `11:30`: the time column, as drawn - the day's order says the
/// rest.
String _column(DateTime t) {
  final int h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')}';
}

/// The time column's width at this reader's size.
double _columnWidth(BuildContext context) {
  final bool narrow = MediaQuery.sizeOf(context).width <= PaperSpace.narrow;
  return MediaQuery.textScalerOf(context).scale(PaperSize.small) *
      (narrow ? PaperSpace.timeColumnNarrow : PaperSpace.timeColumn);
}

double _gap(BuildContext context) =>
    MediaQuery.sizeOf(context).width <= PaperSpace.narrow
    ? PaperSpace.columnGapNarrow
    : PaperSpace.columnGap;

/// The width *Due soon*'s time column needs: its widest word, *Yesterday*
/// or *Mon 10:00*, measured at this reader's size (`flutter-craft`: measure
/// the word, never the column), and never narrower than a day row's. Null
/// when that word would take more than a third of the screen - at 200% on
/// a narrow phone - and each row then says its day above its title, whole,
/// rather than breaking *Yester-day* in two and cutting the title short.
double? _whenWidth(BuildContext context, List<DueSoon> due) {
  final TextScaler scaler = MediaQuery.textScalerOf(context);
  double widest = 0;
  for (final DueSoon d in due) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: d.when, style: PaperType.time),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    widest = math.max(widest, tp.width);
    tp.dispose();
  }
  final double width = math.max(_columnWidth(context), widest.ceilToDouble());
  return width > MediaQuery.sizeOf(context).width / 3 ? null : width;
}

/// One row of *Due soon*: when, what, and the core's line under it - *Due
/// 5:00 pm*, *By the end of the day*, *Was due yesterday*. A late one's
/// time is in full ink. The exam has no tick.
class _DueRow extends StatelessWidget {
  const _DueRow({
    required this.item,
    required this.pastel,
    required this.gutter,
    required this.when,
    required this.done,
    required this.onOpen,
    this.onTick,
  });

  final DueSoon item;
  final bool pastel;
  final double gutter;

  /// The time column's width, the same for every row of the list; null
  /// when the day stands above the title instead.
  final double? when;
  final bool done;
  final VoidCallback? onTick;
  final void Function(BuildContext row, Color? fill) onOpen;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final PaperRows m = rowsOf(context);
    final Color? fill = p.fill(item.fill);
    final bool onFill = pastel && fill != null;
    final Color faint = onFill ? p.inkSoft : p.inkFaint;
    final TextStyle title = PaperType.body.copyWith(
      color: p.ink,
      fontWeight: FontWeight.w500,
      fontVariations: const <FontVariation>[FontVariation('wght', 500)],
    );
    final double? column = when;
    final Widget day = ExcludeSemantics(
      child: Text(
        item.when,
        style: item.overdue
            ? PaperType.time.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w600,
                fontVariations: const <FontVariation>[
                  FontVariation('wght', 600),
                ],
              )
            : PaperType.time.copyWith(color: faint),
      ),
    );
    // I-35: the day, the kind word and the line - never the fill alone.
    final String label = <String>[
      item.title,
      item.when,
      ?item.fillWord,
      if (done) 'done',
      if (item.said.isNotEmpty) item.said,
    ].join(', ');

    return Builder(
      builder: (BuildContext row) => Stack(
        children: <Widget>[
          Positioned.fill(
            left: PaperSpace.fillInset,
            right: PaperSpace.fillInset,
            top: PaperSpace.fillGap,
            bottom: PaperSpace.fillGap,
            child: AnimatedOpacity(
              opacity: onFill ? 1 : 0,
              duration: PaperMs.of(PaperMs.rows),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill ?? p.ground,
                  borderRadius: BorderRadius.circular(PaperRadius.fill),
                ),
              ),
            ),
          ),
          Positioned(
            left: gutter,
            right: gutter,
            bottom: 0,
            height: 1,
            child: AnimatedOpacity(
              opacity: pastel ? 0 : 1,
              duration: PaperMs.of(PaperMs.rows),
              child: ColoredBox(color: p.hairline),
            ),
          ),
          PaperPress(
            fill: true,
            onTap: () => onOpen(row, onFill ? fill : null),
            label: label,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: m.min),
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, m.pad, gutter - 11, m.pad),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (column != null) ...<Widget>[
                      SizedBox(width: column, child: day),
                      SizedBox(width: _gap(context)),
                    ],
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (column == null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: day,
                              ),
                            if (item.task != null)
                              StruckTitle(
                                text: item.title,
                                struck: done,
                                style: title,
                              )
                            else
                              Text(item.title, style: title),
                            if (item.said.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(
                                  item.said,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: PaperType.small.copyWith(
                                    color: item.overdue ? p.ink : faint,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (item.task != null)
                      Transform.translate(
                        offset: const Offset(0, -10),
                        child: PenTick(
                          done: done,
                          onTap: onTick,
                          label: done
                              ? '${item.title}, done'
                              : '${item.title}, mark as done',
                        ),
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of the day.
class _Row extends StatelessWidget {
  const _Row({
    required this.block,
    required this.pastel,
    required this.gutter,
    required this.onOpen,
    this.focus = false,
    this.live = false,
    this.past = false,
    this.done = false,
    this.asks = false,
    this.onTick,
    this.act,
  });

  final DayBlock block;
  final bool pastel;
  final double gutter;
  final bool focus;
  final bool live;
  final bool past;
  final bool done;

  /// A class over and unmarked: *Did you go?*
  final bool asks;
  final VoidCallback? onTick;
  final void Function(BuildContext row, Color? fill) onOpen;

  /// *Start*, on the now row.
  final Widget? act;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final PaperRows m = rowsOf(context);
    final Color? fill = p.fill(block.fill);
    final bool onFill = pastel && fill != null;
    final String time = focus && live ? 'Now' : _column(block.starts);
    final String? sub = asks ? 'Did you go?' : (focus ? block.why : null);
    // A row of one line centres its time, title and tick in the row's 56
    // points; the 44-point tick would otherwise stand the row as tall as
    // one with a second line, with an empty band under the title.
    final bool single = (sub == null || sub.isEmpty) && act == null;

    final TextStyle title = focus
        ? PaperType.focus.copyWith(color: p.ink)
        : past
        ? PaperType.body.copyWith(color: done ? p.inkFaint : p.inkSoft)
        : PaperType.body.copyWith(
            color: p.ink,
            fontWeight: FontWeight.w500,
            fontVariations: const <FontVariation>[FontVariation('wght', 500)],
          );
    final Color faint = onFill ? p.inkSoft : p.inkFaint;

    // I-35: the kind word, the time, and whether it is done or now - never
    // the fill alone.
    final String label = <String>[
      block.title,
      if (focus && live) 'now' else _column(block.starts),
      ?block.fillWord,
      if (done) 'done',
      if (sub != null && sub.isNotEmpty) sub,
    ].join(', ');

    return Builder(
      builder: (BuildContext row) => Stack(
        children: <Widget>[
          // Pastel's fill, or Calm's hairline: one cross-fades into the
          // other when the setting changes.
          Positioned.fill(
            left: PaperSpace.fillInset,
            right: PaperSpace.fillInset,
            top: PaperSpace.fillGap,
            bottom: PaperSpace.fillGap,
            child: AnimatedOpacity(
              opacity: onFill ? 1 : 0,
              duration: PaperMs.of(PaperMs.rows),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill ?? p.ground,
                  borderRadius: BorderRadius.circular(PaperRadius.fill),
                ),
              ),
            ),
          ),
          Positioned(
            left: gutter,
            right: gutter,
            bottom: 0,
            height: 1,
            child: AnimatedOpacity(
              opacity: pastel ? 0 : 1,
              duration: PaperMs.of(PaperMs.rows),
              child: ColoredBox(color: p.hairline),
            ),
          ),
          PaperPress(
            fill: true,
            onTap: () => onOpen(row, onFill ? fill : null),
            label: label,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: m.min),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  single ? 6 : (focus ? m.pad + 3 : m.pad),
                  gutter - 11,
                  single ? 6 : (focus ? m.pad + 4 : m.pad),
                ),
                child: Row(
                  crossAxisAlignment: single
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: _columnWidth(context),
                      child: ExcludeSemantics(
                        child: Text(
                          time,
                          maxLines: 1,
                          softWrap: false,
                          style: focus
                              ? PaperType.time.copyWith(
                                  color: p.ink,
                                  fontWeight: FontWeight.w600,
                                  fontVariations: const <FontVariation>[
                                    FontVariation('wght', 600),
                                  ],
                                  height: 1.3,
                                )
                              : PaperType.time.copyWith(color: faint),
                        ),
                      ),
                    ),
                    SizedBox(width: _gap(context)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // The row's label already says the title and
                          // the line under it; only Start stays its own.
                          ExcludeSemantics(
                            child: block.tick != null
                                ? StruckTitle(
                                    text: block.title,
                                    struck: done,
                                    style: title,
                                  )
                                : Text(block.title, style: title),
                          ),
                          if (sub != null && sub.isNotEmpty)
                            ExcludeSemantics(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(
                                  sub,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: PaperType.small.copyWith(
                                    color: asks ? p.ink : faint,
                                  ),
                                ),
                              ),
                            ),
                          if (act != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: act,
                            ),
                        ],
                      ),
                    ),
                    if (block.tick != null)
                      Transform.translate(
                        offset: Offset(0, single ? 0 : (focus ? -9 : -10)),
                        child: PenTick(
                          done: done,
                          onTap: onTick,
                          label: done
                              ? '${block.title}, done'
                              : asks
                              ? '${block.title}, mark as attended'
                              : '${block.title}, mark as done',
                        ),
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Four or more rows already held, folded into one quiet line.
class _Fold extends StatelessWidget {
  const _Fold({
    required this.at,
    required this.titles,
    required this.gutter,
    required this.onTap,
  });

  final DateTime at;
  final List<String> titles;
  final double gutter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final TextStyle faint = PaperType.small.copyWith(color: p.inkFaint);
    return PaperPress(
      fill: true,
      onTap: onTap,
      label: 'Earlier: ${titles.join(', ')}. Show them',
      child: Padding(
        padding: EdgeInsets.fromLTRB(gutter, 12, gutter - 2, 12),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: _columnWidth(context),
              child: Text(
                _column(at),
                style: PaperType.time.copyWith(color: p.inkFaint),
              ),
            ),
            SizedBox(width: _gap(context)),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(
                      text: 'Earlier  ',
                      style: TextStyle(color: p.inkSoft),
                    ),
                    TextSpan(text: titles.join(', ')),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: faint,
              ),
            ),
            Transform.rotate(
              angle: math.pi / 2,
              child: PenView(PenMarks.chevron, color: p.inkFaint),
            ),
          ],
        ),
      ),
    );
  }
}

/// A stretch between rows, in the core's words: *Free until 4:00*, or
/// *At work until 6:00* where work hours begin (ADR-0192). Faint, and not a
/// row - nothing to tick, nothing to open.
class _Line extends StatelessWidget {
  const _Line({required this.at, required this.said, required this.gutter});

  /// When the stretch begins, in the time column.
  final DateTime at;
  final String said;
  final double gutter;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final TextStyle faint = PaperType.small.copyWith(color: p.inkFaint);
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, 10, gutter, 10),
      child: Row(
        // The time sits on the first line, as a row's does, when the words
        // wrap at a large type size.
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          SizedBox(
            width: _columnWidth(context),
            child: Text(
              _column(at),
              style: PaperType.time.copyWith(color: p.inkFaint),
            ),
          ),
          SizedBox(width: _gap(context)),
          Expanded(child: Text(said, style: faint)),
        ],
      ),
    );
  }
}

/// *Needs you*: up to four kinds of thing waiting on a tap, each opening the
/// one sheet that holds them all (ADR-0184).
class _NeedsYou extends StatelessWidget {
  const _NeedsYou({required this.view, required this.gutter});

  final CoreView view;
  final double gutter;

  /// The assistant's own card is named after the assistant - *Saekhi*, or
  /// the reader's own name for it - and a bare name on a row says nothing,
  /// so it reads *From Saekhi*. The other kinds are already phrases.
  String _said(String kind) => kind == view.ward.name ? 'From $kind' : kind;

  static Pict _pictFor(String kind) => switch (kind) {
    NeedsKind.busy => Picts.bubble,
    NeedsKind.way => Picts.flag,
    NeedsKind.wait => Picts.calendar,
    _ => Picts.note,
  };

  @override
  Widget build(BuildContext context) {
    final Messaging? m = CoreHost.maybeActOn(context)?.messaging;
    if (m == null) return _build(context, 0);
    return ListenableBuilder(
      listenable: m,
      builder: (BuildContext c, _) => _build(c, m.digest?.rows.length ?? 0),
    );
  }

  Widget _build(BuildContext context, int busy) {
    final Paper p = Paper.of(context);
    final List<(String, int)> kinds = needsYou(
      context,
      view,
      busy: busy,
    ).take(4).toList();
    return Padding(
      padding: EdgeInsets.only(top: rowsOf(context).gap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: PaperLabel('Needs you', gutter: gutter),
          ),
          if (kinds.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 16),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: _columnWidth(context),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: PictView(Picts.clear, size: 26, color: p.ink),
                    ),
                  ),
                  SizedBox(width: _gap(context)),
                  Expanded(
                    child: Text(
                      'Nothing waits on you. Anything new will be here.',
                      style: PaperType.small.copyWith(color: p.inkFaint),
                    ),
                  ),
                ],
              ),
            ),
          // Each row opens the one sheet, grown out of the row tapped.
          for (final (String kind, int n) in kinds)
            Builder(
              builder: (BuildContext row) => PaperPress(
                fill: true,
                onTap: () => showNeedsYou(row),
                label: '${_said(kind)}, $n',
                child: Padding(
                  padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 13),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: _columnWidth(context),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: PictView(
                            _pictFor(kind),
                            size: PaperSpace.picture,
                            color: p.ink,
                          ),
                        ),
                      ),
                      SizedBox(width: _gap(context)),
                      Expanded(
                        child: Text(
                          _said(kind),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PaperType.body.copyWith(
                            color: p.ink,
                            fontWeight: FontWeight.w500,
                            fontVariations: const <FontVariation>[
                              FontVariation('wght', 500),
                            ],
                          ),
                        ),
                      ),
                      Text(
                        '$n',
                        style: PaperType.time.copyWith(color: p.inkSoft),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A section's name, as Today's other labels are; held down, it opens Edit
/// Today (ADR-0195).
class _SectionName extends StatelessWidget {
  const _SectionName({
    required this.name,
    required this.gutter,
    required this.onHold,
  });

  final String name;
  final double gutter;
  final void Function(BuildContext) onHold;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (BuildContext c) => Semantics(
      onLongPressHint: 'Edit Today',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () {
          Feel.step();
          onHold(c);
        },
        child: PaperLabel(name, gutter: gutter),
      ),
    ),
  );
}

/// One line of a section the core filled (ADR-0195): its words, and what a
/// tap opens. A line with an action - *Start* on the review - carries an
/// ink button at its end, which does what the line does.
class _SectionLine extends StatelessWidget {
  const _SectionLine({
    required this.line,
    required this.gutter,
    required this.onOpen,
  });

  final DayLine line;
  final double gutter;
  final void Function(BuildContext row) onOpen;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final PaperRows m = rowsOf(context);
    final String? sub = line.sub;
    final String? action = line.action;
    final String label = <String>[line.title, ?sub].join(', ');
    return Builder(
      builder: (BuildContext row) => Stack(
        children: <Widget>[
          Positioned(
            left: gutter,
            right: gutter,
            bottom: 0,
            height: 1,
            child: ColoredBox(color: p.hairline),
          ),
          PaperPress(
            fill: true,
            onTap: () => onOpen(row),
            label: label,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: m.min),
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, m.pad, gutter, m.pad),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              line.title,
                              style: PaperType.body.copyWith(
                                color: p.ink,
                                fontWeight: FontWeight.w500,
                                fontVariations: const <FontVariation>[
                                  FontVariation('wght', 500),
                                ],
                              ),
                            ),
                            if (sub != null && sub.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(
                                  sub,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: PaperType.small.copyWith(
                                    color: p.inkFaint,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (action != null) ...<Widget>[
                      const SizedBox(width: 12),
                      InkButton(label: action, onTap: () => onOpen(row)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
