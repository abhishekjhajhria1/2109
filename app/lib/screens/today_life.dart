/// *What's in the way* (ADR-0145), in *Needs you* since ADR-0184: a class
/// at or under its attendance line, with one tap for today's class, and a
/// task that keeps moving, with the question that asks why.
///
/// This file once drew a block of Today: the stop sign, what cannot be
/// missed, the exercise card, a crunch week, the fixes and the door to
/// Timetable. Today's sections have been the core's since ADR-0195 and none
/// of those were drawn from here any more; only these two, which wait on a
/// tap, still were. Every sentence is the core's but the moved line's.
library;

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/life.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../sheets/in_the_way.dart';
import '../shell/shell.dart';

/// The section's rows, or nothing.
class TodayLife extends StatelessWidget {
  const TodayLife({
    super.key,
    required this.life,
    this.ready = const <String>{},
  });

  final LifeView life;

  /// The tasks and courses already in *Ready for your go-ahead* (ADR-0157),
  /// which this does not draw a second time.
  final Set<String> ready;

  /// How many rows this draws - what *Needs you* counts. The same filter
  /// [build] uses, so the count and the rows cannot disagree.
  static int taps(LifeView life, Set<String> ready) =>
      _risk(life, ready).length + _asks(life, ready).length;

  static List<CourseLine> _risk(LifeView life, Set<String> ready) => life.atRisk
      .where((CourseLine c) => !ready.contains(c.id))
      .take(2)
      .toList();

  static List<AskLine> _asks(LifeView life, Set<String> ready) =>
      life.ask.where((AskLine a) => !ready.contains(a.task)).take(2).toList();

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final CourseLine c in _risk(life, ready))
          PaperEntry(
            lines: <Widget>[
              Text(c.name, style: _strong(p)),
              const SizedBox(height: PaperSpace.s1),
              Text(
                c.attendance,
                style: PaperType.small.copyWith(color: p.inkSoft),
              ),
            ],
            actions: <Widget>[
              QuietButton(
                label: 'Attended today',
                onTap: () => _mark(context, c, attended: true),
              ),
              QuietButton(
                label: 'Missed',
                onTap: () => _mark(context, c, attended: false),
              ),
            ],
          ),
        for (final AskLine a in _asks(life, ready))
          PaperEntry(
            lines: <Widget>[
              Text(
                '“${a.title}” has moved ${a.laters} times.',
                style: _strong(p),
              ),
            ],
            actions: <Widget>[
              QuietButton(
                label: 'Tell Saekhi',
                onTap: () => showWhatsInTheWay(context, a),
              ),
            ],
          ),
      ],
    );
  }

  static TextStyle _strong(Paper p) => PaperType.body.copyWith(
    color: p.ink,
    fontWeight: FontWeight.w600,
    fontVariations: const <FontVariation>[FontVariation('wght', 600)],
  );

  /// Today's class, marked; said back by name.
  static void _mark(
    BuildContext context,
    CourseLine course, {
    required bool attended,
  }) {
    if (!sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.lifeOp('class_marked', <String, Object?>{
        'course': course.id,
        'attended': attended,
      }),
    )) {
      return;
    }
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call(
      attended ? '${course.name}: attended.' : '${course.name}: missed.',
    );
  }
}
