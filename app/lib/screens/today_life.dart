/// The part of Today that keeps the week in view (ADR-0145).
///
/// Drawn under the lead, before the bands, so the things that matter most
/// are the first a reader sees: the stop sign when the day ran long, what
/// cannot be missed this week, today's exercise, a class at risk, a task that
/// keeps moving, a crunch week ahead, and the door to Timetable. Each part is
/// absent when it has nothing to say; every sentence is the core's.
library;

import 'package:flutter/widgets.dart';

import '../core/life.dart';
import '../design/atmosphere.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../sheets/in_the_way.dart';
import '../sheets/life.dart';

/// Which of [TodayLife]'s parts to draw (ADR-0184): Today keeps what is
/// about right now, *Needs you* holds what waits on a tap, and the Week side
/// holds what is about the week. [all] is every part, in the old order.
enum LifePart { now, taps, week, all }

class TodayLife extends StatelessWidget {
  const TodayLife({
    super.key,
    required this.life,
    this.ready = const <String>{},
    this.part = LifePart.all,
  });

  final LifeView life;

  /// Which part to draw.
  final LifePart part;

  /// How many of the parts that wait on a tap would draw - the cards
  /// *Needs you* counts. The same filter [build] uses, so the count and the
  /// cards cannot disagree.
  static int taps(LifeView life, Set<String> ready) =>
      life.atRisk
          .where((CourseLine c) => !ready.contains(c.id))
          .take(2)
          .length +
      life.ask.where((AskLine a) => !ready.contains(a.task)).take(2).length;

  /// The tasks and courses already in *Ready for your go-ahead* (ADR-0157),
  /// which this does not draw a second time.
  final Set<String> ready;

  @override
  Widget build(BuildContext context) {
    final ExerciseWeek? exercise = life.exercise;
    final List<CourseLine> risk = life.atRisk;
    final bool now = part == LifePart.now || part == LifePart.all;
    final bool taps = part == LifePart.taps || part == LifePart.all;
    final bool week = part == LifePart.week || part == LifePart.all;
    final List<Widget> parts = <Widget>[
      if (now && life.stop != null)
        _Card(tone: _Tone.calm, title: 'Time to stop', body: life.stop!),
      if (now && life.cantMiss.isNotEmpty) _CantMiss(items: life.cantMiss),
      if (week && exercise != null) _ExerciseCard(week: exercise),
      if (taps)
        for (final CourseLine c
            in risk.where((CourseLine c) => !ready.contains(c.id)).take(2))
          _ClassCard(course: c),
      if (taps)
        for (final AskLine a
            in life.ask.where((AskLine a) => !ready.contains(a.task)).take(2))
          _Card(
            tone: _Tone.ask,
            title: "What's in the way?",
            body: '“${a.title}” has moved ${a.laters} times.',
            action: ('Tell Saekhi', () => showWhatsInTheWay(context, a)),
          ),
      if (week)
        for (final FixLine f in life.fixes.take(2))
          _Card(tone: _Tone.calm, title: f.title, body: f.said),
      if (week)
        for (final String c in life.crunch.take(1))
          _Card(tone: _Tone.warn, title: 'A heavy week ahead', body: c),
      if (week && life.size.said != null) _Line(text: life.size.said!),
      // An invitation until the week is set up; after that the way back in
      // is on You (ADR-0178) - Today is for the day, and a door drawn on
      // two screens was a door read twice.
      if (now && !life.started) const _Door(started: false),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final Widget part in parts) ...<Widget>[
            part,
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

enum _Tone { calm, warn, ask }

/// A card that says one thing and offers at most one tap.
class _Card extends StatelessWidget {
  const _Card({
    required this.tone,
    required this.title,
    required this.body,
    this.action,
  });

  final _Tone tone;
  final String title;
  final String body;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final (String, VoidCallback)? a = action;
    // **One calm pane, whatever the tone** (ADR-0158). The coloured borders
    // said warn or ask with colour alone (I-35); the title already says it
    // in words, and a warning now leads with the faded temperature's mark.
    return Frost(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (tone == _Tone.warn) ...<Widget>[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: p.cooling,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  title,
                  style: weighted(Typo.row, 600).copyWith(color: p.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(body, style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45)),
          if (a != null) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: IntrinsicWidth(
                child: Act(label: a.$1, main: tone == _Tone.ask, onTap: a.$2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What cannot be missed this week: titled, with when, the overdue first.
class _CantMiss extends StatelessWidget {
  const _CantMiss({required this.items});

  final List<CantMissLine> items;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<CantMissLine> shown = items.take(4).toList(growable: false);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.accent, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            "Can't miss this week",
            style: weighted(
              Typo.label,
              700,
            ).copyWith(color: p.accent, letterSpacing: 0.3),
          ),
          const SizedBox(height: 6),
          for (final CantMissLine c in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      c.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Typo.body.copyWith(color: p.ink),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    c.when,
                    style: weighted(
                      Typo.label,
                      600,
                    ).copyWith(color: c.overdue ? p.cooling : p.inkSoft),
                  ),
                ],
              ),
            ),
          if (items.length > shown.length)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'and ${items.length - shown.length} more',
                style: Typo.sub.copyWith(color: p.inkFaint),
              ),
            ),
        ],
      ),
    );
  }
}

/// Today's exercise: the session, and Done or Skip in one tap.
class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.week});

  final ExerciseWeek week;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final ExerciseToday? today = week.today;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: today != null ? p.accent : p.rule,
          width: today != null ? 1.4 : M.hair,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Exercise',
                  style: weighted(Typo.row, 600).copyWith(color: p.ink),
                ),
              ),
              Text(
                '${week.done} of ${week.target} this week',
                style: weighted(Typo.label, 600).copyWith(color: p.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            week.said,
            style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
          ),
          if (today != null) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Act(
                    label: 'Done',
                    main: true,
                    onTap: () =>
                        lifeTap(context, 'exercise_logged', <String, Object?>{
                          'minutes': today.walkInstead ? 20 : today.minutes,
                        }, said: 'Logged. Nice.'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Act(
                    label: 'Skip today',
                    onTap: () => lifeTap(
                      context,
                      'exercise_skipped',
                      const <String, Object?>{},
                      said: 'Moved to the next day that fits.',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A class at or under its attendance line, with one tap for today's class.
class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.course});

  final CourseLine course;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.cooling, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            course.name,
            style: weighted(Typo.row, 600).copyWith(color: p.ink),
          ),
          const SizedBox(height: 4),
          Text(
            course.attendance,
            style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Act(
                  label: 'Attended today',
                  main: true,
                  onTap: () => lifeTap(
                    context,
                    'class_marked',
                    <String, Object?>{'course': course.id, 'attended': true},
                    said: '${course.name}: attended.',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Act(
                  label: 'Missed',
                  onTap: () => lifeTap(
                    context,
                    'class_marked',
                    <String, Object?>{'course': course.id, 'attended': false},
                    said: '${course.name}: missed.',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Text(
      text,
      style: Typo.sub.copyWith(color: p.inkFaint, height: 1.45),
    );
  }
}

/// The door to Timetable: an invitation until something is set up, a plain
/// row after.
class _Door extends StatelessWidget {
  const _Door({required this.started});

  final bool started;

  /// One quiet row, the same before and after it is set up (ADR-0158): an
  /// accent border and a full-width button made the invitation the loudest
  /// thing on Today, louder than what was on now.
  @override
  Widget build(BuildContext context) => WeekRow(started: started);
}

/// The door to *Timetable* - exercise, classes and marks - as a row: an
/// invitation until something is set up, the way back in after. Today and
/// You both draw it.
class WeekRow extends StatelessWidget {
  const WeekRow({super.key, required this.started});

  /// Whether a gym plan or a course has been set up.
  final bool started;

  @override
  Widget build(BuildContext context) => Frost(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: AppRow(
      flat: true,
      leading: HueTile(hue: Hue.teal, glyph: Glyphs.calendar),
      title: started ? 'Timetable' : 'Set up your timetable',
      subtitle: started
          ? 'Exercise, classes and marks'
          : 'Your gym plan and courses: the sessions placed, attendance kept',
      subtitleLines: 2,
      onTap: () => showLife(context),
    ),
  );
}
