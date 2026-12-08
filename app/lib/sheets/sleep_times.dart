/// When the reader sleeps (ADR-0156): the answer day one asked for, written
/// again from Settings, Your days.
///
/// Day one asks whether bed and waking are at about the same time and, if
/// so, roughly when; the ready card then says *"Your hours are kept. Change
/// them in Settings."* - and until 8 Dec 2026 there was nowhere in Settings
/// to change them. This is that place: the same choices, the same op
/// (`SleepSet`, the whole answer superseding the last), in a form sheet.
///
/// **"They change" is an answer too**: the core then works the hours out
/// from the nights the phone reports, as it does when nothing was said.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart' show StartView;
import '../core/brain.dart';
import '../core/view.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';

/// What [SleepTimesSheet] writes: whether the hours are fixed, and bed and
/// waking in local minutes past midnight.
typedef SleepWrite = void Function(bool fixed, int bed, int wake);

/// Opens the sleep times out of [origin], starting from the core's answer.
void showSleepTimes(BuildContext origin, StartView start) {
  showFormSheet(
    origin,
    title: 'Sleep times',
    form: (BuildContext c) => SleepTimesSheet(start: start),
  );
}

/// `23:00`, `0:30`: a local minute as the rest of Settings writes one.
String sleepClock(int minutes) {
  final int m = minutes % (24 * 60);
  return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
}

/// The bedtimes day one offers, past midnight written past 1440 so they
/// sort in the order a night runs.
const List<int> bedtimes = <int>[
  22 * 60,
  22 * 60 + 30,
  23 * 60,
  23 * 60 + 30,
  24 * 60,
  25 * 60,
  26 * 60,
];

/// The waking times day one offers.
const List<int> wakings = <int>[
  5 * 60,
  6 * 60,
  6 * 60 + 30,
  7 * 60,
  7 * 60 + 30,
  8 * 60,
  9 * 60,
];

/// The form: bed, waking, *Save*, and *They change* beside it.
class SleepTimesSheet extends StatefulWidget {
  const SleepTimesSheet({super.key, required this.start, this.write});

  /// The core's answer: `sleep`, `bed`, `wake`.
  final StartView start;

  /// Where the answer goes; the core when null. A test's own.
  final SleepWrite? write;

  @override
  State<SleepTimesSheet> createState() => _SleepTimesSheetState();
}

class _SleepTimesSheetState extends State<SleepTimesSheet> {
  late int _bed = widget.start.bed;
  late int _wake = widget.start.wake;

  /// The offered times, with the reader's own added where it is not one of
  /// them - a control with nothing chosen in it reads as broken
  /// (`known-traps.md`).
  static List<(int, String)> _options(List<int> offered, int own) {
    final List<int> times = <int>[...offered, if (!offered.contains(own)) own]
      ..sort();
    return <(int, String)>[for (final int t in times) (t, sleepClock(t))];
  }

  void _answer(bool fixed) {
    final SleepWrite? write = widget.write;
    if (write != null) {
      write(fixed, _bed % (24 * 60), _wake);
    } else if (!sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.lifeOp('sleep', <String, Object?>{
        'fixed': fixed,
        'bed': _bed % (24 * 60),
        'wake': _wake,
      }),
    )) {
      return;
    }
    // The row in Settings says the new hours at once.
    sheetDone(context, null);
  }

  @override
  Widget build(BuildContext context) {
    return FormSheet(
      lead:
          'Saekhi plans your day between these times, and reminders keep '
          'out of your sleep.',
      foot: FormFoot(
        save: 'Save',
        onSave: () => _answer(true),
        also: QuietButton(label: 'They change', onTap: () => _answer(false)),
      ),
      children: <Widget>[
        PaperChoice<int>(
          label: 'To bed around',
          options: _options(bedtimes, _bed),
          chosen: _bed,
          onChoose: (int m) => setState(() => _bed = m),
        ),
        PaperChoice<int>(
          label: 'Up around',
          options: _options(wakings, _wake),
          chosen: _wake,
          onChoose: (int m) => setState(() => _wake = m),
        ),
      ],
    );
  }
}

/// What the sleep times row says under its title: the hours the core plans
/// with, and where they came from when the reader did not say them.
String sleepTimesSaid(StartView start) {
  final String hours = '${sleepClock(start.bed)} to ${sleepClock(start.wake)}';
  return switch (start.hoursFrom) {
    'said' => hours,
    'nights' => '$hours, from your nights',
    _ when start.sleep == 'not_fixed' => 'They change · $hours for now',
    _ => '$hours until you say',
  };
}

/// The row on Settings, Your days: *Sleep times*, the hours, and a tap to
/// the sheet.
class SleepTimesRow extends StatelessWidget {
  const SleepTimesRow({super.key, required this.start});

  final StartView start;

  @override
  Widget build(BuildContext context) => PaperRow(
    title: 'Sleep times',
    sub: sleepTimesSaid(start),
    chevron: true,
    onTap: (BuildContext row) => showSleepTimes(row, start),
  );
}
