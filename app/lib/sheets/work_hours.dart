/// When the reader works (ADR-0192): days, then a start and an end, and a
/// second shift for a split day, as drawn and approved on 6 Dec 2026.
///
/// **One answer, written whole.** *Save* writes a `WorkHoursSet` holding
/// every stretch the sheet shows, and the core replaces the last answer with
/// it; *No fixed hours* writes an empty one, which is an answer too, and is
/// different from never having been asked. Nothing lands while the times are
/// being turned: the sheet holds them until a button is pressed.
///
/// **An end at or before the start is the next morning**, so a night shift
/// is two taps and no special mode. The box says so (*Ends, next day*), and
/// the core does the arithmetic: the sheet sends the clock times the reader
/// chose, never a length it worked out.
///
/// **Every day chosen gets the same hours.** A week with different hours
/// on different days is a rarer shape than this sheet is for; reopened on
/// one, it starts from the first working day's hours, and the row in
/// Settings - the core's line - still says what is really recorded until
/// *Save* replaces it.
library;

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/life.dart';
import '../core/view.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/paper/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'settings.dart' show DayChip;

/// Writes the stretches in place of the core, in a test: the `slots` list
/// exactly as `brain_life_op('work_hours', …)` is handed it.
typedef WorkWrite = void Function(List<Map<String, Object?>> slots);

/// Opens the sheet on [current], the core's record, or on a nine-to-six
/// weekday when nothing is recorded yet.
void showWorkHours(BuildContext context, WorkHours? current) {
  showSheet(context, (BuildContext c) => WorkHoursSheet(current: current));
}

/// The days, the hours, the second shift, and the two answers.
class WorkHoursSheet extends StatefulWidget {
  const WorkHoursSheet({super.key, required this.current, this.write});

  /// What the core holds, or null when the reader was never asked.
  final WorkHours? current;

  /// In a test, instead of the core.
  final WorkWrite? write;

  @override
  State<WorkHoursSheet> createState() => _WorkHoursSheetState();
}

/// The week in reading order: the core's word, and the chip's letter.
const List<(String, String)> _week = <(String, String)>[
  ('mon', 'M'),
  ('tue', 'T'),
  ('wed', 'W'),
  ('thu', 'T'),
  ('fri', 'F'),
  ('sat', 'S'),
  ('sun', 'S'),
];

/// The wheel turns in quarter hours: 8:45 starts are common, 8:47 ones are
/// not a thing anybody says.
const int _step = 15;
const int _day = 24 * 60;

/// The longest stretch the core takes (`LONGEST_SHIFT`), in minutes. Said
/// here only to keep *Save* from offering what the core would refuse.
const int _longest = 16 * 60;

/// Which of the four times is being turned.
enum _Box { start, end, start2, end2 }

class _WorkHoursSheetState extends State<WorkHoursSheet> {
  late Set<String> _days;
  late int _start;
  late int _end;
  late bool _second;
  late int _start2;
  late int _end2;
  _Box? _turning;

  @override
  void initState() {
    super.initState();
    final List<WorkSlot> slots = widget.current?.slots ?? const <WorkSlot>[];
    // Nothing recorded, or "no fixed hours": the commonest week to start
    // from, so a nine-to-six worker taps Save and is done.
    _days = slots.isEmpty
        ? <String>{'mon', 'tue', 'wed', 'thu', 'fri'}
        : <String>{for (final WorkSlot s in slots) s.day};
    final String? first = <String>[
      for (final (String d, _) in _week)
        if (_days.contains(d)) d,
    ].firstOrNull;
    final List<WorkSlot> onFirst = <WorkSlot>[
      for (final WorkSlot s in slots)
        if (s.day == first) s,
    ]..sort((WorkSlot a, WorkSlot b) => a.start.compareTo(b.start));
    _start = onFirst.isEmpty ? 9 * 60 : onFirst[0].start;
    _end = onFirst.isEmpty ? 18 * 60 : onFirst[0].end;
    _second = onFirst.length > 1;
    _start2 = _second ? onFirst[1].start : 22 * 60;
    _end2 = _second ? onFirst[1].end : 2 * 60;
  }

  /// How long a stretch from [start] to [end] runs, past midnight included.
  static int _span(int start, int end) => (end - start) % _day;

  static bool _fits(int start, int end) {
    final int m = _span(start, end);
    return m > 0 && m <= _longest;
  }

  bool get _valid =>
      _days.isNotEmpty &&
      _fits(_start, _end) &&
      (!_second || _fits(_start2, _end2));

  /// Too long, or no time at all: what keeps *Save* off, beyond no days.
  bool get _overlong =>
      !_fits(_start, _end) || (_second && !_fits(_start2, _end2));

  void _answer(List<Map<String, Object?>> slots) {
    final WorkWrite? write = widget.write;
    if (write != null) {
      write(slots);
    } else {
      CoreHost.actOn(context).act(
        (Brain brain) =>
            brain.lifeOp('work_hours', <String, Object?>{'slots': slots}),
      );
    }
    ShellScope.maybeOf(context)?.dismissTop();
  }

  void _save() => _answer(<Map<String, Object?>>[
    for (final (String d, _) in _week)
      if (_days.contains(d)) ...<Map<String, Object?>>[
        <String, Object?>{'day': d, 'start': _start, 'end': _end},
        if (_second)
          <String, Object?>{'day': d, 'start': _start2, 'end': _end2},
      ],
  ]);

  int _get(_Box b) => switch (b) {
    _Box.start => _start,
    _Box.end => _end,
    _Box.start2 => _start2,
    _Box.end2 => _end2,
  };

  void _set(_Box b, int minutes) {
    final int m = minutes % _day;
    setState(() {
      switch (b) {
        case _Box.start:
          _start = m;
        case _Box.end:
          _end = m;
        case _Box.start2:
          _start2 = m;
        case _Box.end2:
          _end2 = m;
      }
    });
  }

  Widget _pair(_Box start, _Box end) {
    final int s = _get(start);
    final int e = _get(end);
    Widget box(_Box b, String label) => Expanded(
      child: _TimeBox(
        label: label,
        minutes: _get(b),
        turning: _turning == b,
        onTap: () => setState(() => _turning = _turning == b ? null : b),
        onStep: (int by) => _set(b, _get(b) + by),
      ),
    );
    final _Box? turning = _turning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            box(start, 'Starts'),
            const SizedBox(width: 10),
            // An end at or before the start is tomorrow's, and the box
            // says so rather than leaving the reader to wonder.
            box(end, e <= s ? 'Ends, next day' : 'Ends'),
          ],
        ),
        if (turning == start || turning == end)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _Wheel(
              key: ValueKey<_Box>(turning!),
              minutes: _get(turning),
              onChanged: (int m) => _set(turning, m),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('Work hours', style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 20),
        _Label('Days'),
        Row(
          children: <Widget>[
            for (int i = 0; i < _week.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: DayChip(
                  letter: _week[i].$2,
                  wire: _week[i].$1,
                  on: _days.contains(_week[i].$1),
                  onTap: () => setState(() {
                    if (!_days.remove(_week[i].$1)) _days.add(_week[i].$1);
                  }),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        _Label('Hours'),
        _pair(_Box.start, _Box.end),
        const SizedBox(height: 20),
        if (_second) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(child: _Label('A second shift')),
              WordButton(
                label: 'Remove',
                onTap: () => setState(() {
                  _second = false;
                  if (_turning == _Box.start2 || _turning == _Box.end2) {
                    _turning = null;
                  }
                }),
              ),
            ],
          ),
          _pair(_Box.start2, _Box.end2),
        ] else
          Align(
            alignment: Alignment.centerLeft,
            child: WordButton(
              label: 'Add a second shift',
              onTap: () => setState(() => _second = true),
            ),
          ),
        if (_overlong)
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 4),
            child: Text(
              'A shift runs up to 16 hours.',
              style: Typo.caption.copyWith(color: p.inkSoft),
            ),
          ),
        const SizedBox(height: 24),
        InkButton(label: 'Save', wide: true, onTap: _valid ? _save : null),
        const SizedBox(height: 10),
        Center(
          child: QuietButton(
            label: 'No fixed hours',
            onTap: () => _answer(const <Map<String, Object?>>[]),
          ),
        ),
      ],
    );
  }
}

/// A field's name, above it.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: 4, bottom: 7 * drawScale(context)),
    child: Text(
      text,
      style: Typo.section.copyWith(color: Skin.of(context).inkSoft),
    ),
  );
}

/// `9:00 am`, `10:30 pm`: the minutes always shown, so the two boxes of a
/// pair line up.
String _time(int minutes) {
  final int m = minutes % _day;
  final int h = m ~/ 60;
  final int twelve = h % 12 == 0 ? 12 : h % 12;
  return '$twelve:${(m % 60).toString().padLeft(2, '0')} '
      '${h < 12 ? 'am' : 'pm'}';
}

/// One time: its name, and the time in the reader's words. A tap opens the
/// wheel under the pair; a screen reader steps it a quarter hour at a time.
class _TimeBox extends StatelessWidget {
  const _TimeBox({
    required this.label,
    required this.minutes,
    required this.turning,
    required this.onTap,
    required this.onStep,
  });

  final String label;
  final int minutes;

  /// Whether the wheel under the pair is this box's.
  final bool turning;
  final VoidCallback onTap;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Semantics(
      button: true,
      selected: turning,
      label: label,
      value: _time(minutes),
      increasedValue: _time(minutes + _step),
      decreasedValue: _time(minutes - _step),
      onIncrease: () => onStep(_step),
      onDecrease: () => onStep(-_step),
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) => Pressed(
          down: down,
          follow: follow,
          child: Container(
            constraints: BoxConstraints(minHeight: M.touch * k),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            // **A ring, never a fill** (ADR-0058), as the day chips above:
            // the box being turned is an ink ring, the other a hairline.
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(R.field),
              border: Border.all(
                color: turning ? p.ink : p.rule,
                width: turning ? 1.5 : M.hair * 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Typo.caption.copyWith(color: p.inkFaint),
                ),
                const SizedBox(height: 2),
                Text(
                  _time(minutes),
                  maxLines: 1,
                  style: weighted(Typo.body, 600).copyWith(color: p.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The quarter hours of a day on a wheel that loops through midnight, the
/// chosen one between two hairlines. Hidden from a screen reader, which
/// steps the box instead.
class _Wheel extends StatefulWidget {
  const _Wheel({super.key, required this.minutes, required this.onChanged});

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  static const int _count = _day ~/ _step;

  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.minutes ~/ _step);

  @override
  void didUpdateWidget(_Wheel old) {
    super.didUpdateWidget(old);
    // Stepped from outside the wheel (a screen reader on the box): follow
    // it, unless the wheel is already there.
    if (_controller.hasClients &&
        (_controller.selectedItem % _count) * _step != widget.minutes) {
      _controller.jumpToItem(widget.minutes ~/ _step);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double row = 40 * drawScale(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: row * 3,
        child: Stack(
          children: <Widget>[
            Center(
              child: Container(
                height: row,
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    horizontal: BorderSide(color: p.rule, width: M.hair * 2),
                  ),
                ),
              ),
            ),
            ListWheelScrollView.useDelegate(
              controller: _controller,
              itemExtent: row,
              physics: const FixedExtentScrollPhysics(),
              diameterRatio: 1.8,
              onSelectedItemChanged: (int i) =>
                  widget.onChanged((i % _count) * _step),
              childDelegate: ListWheelChildLoopingListDelegate(
                children: <Widget>[
                  for (int i = 0; i < _count; i++)
                    Center(
                      child: Text(
                        _time(i * _step),
                        maxLines: 1,
                        style: Typo.body.copyWith(color: p.ink),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
