/// Food and water (ADR-0171, plan step M45, `dec-health-four`).
///
/// On You, one row says today in the core's sentence; it opens this sheet:
/// glasses today with one tap to add a glass and one to take a glass back,
/// each meal marked eaten or skipped, the reader's own goal if they want
/// one, and the week in plain facts. Saying *"had 2 glasses of water"* or
/// *"skipped breakfast"* in Ask offers the same for one tap.
///
/// Every sentence is the core's (`health.rs`). Nothing is read from a
/// device, and nothing is said about a condition: Saekhi sets no number of
/// glasses of its own.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'life.dart' show Act, Choice;
import 'practice.dart' show Record;

/// Opens food and water.
void showHealth(BuildContext context) {
  showSheet(context, (BuildContext c) => const HealthSheet());
}

/// The row on You.
class HealthRow extends StatelessWidget {
  const HealthRow({super.key, required this.health});

  final Health health;

  @override
  Widget build(BuildContext context) => Frost(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: AppRow(
      flat: true,
      leading: HueTile(hue: Hue.cyan, glyph: Glyphs.drop),
      title: 'Food and water',
      subtitle:
          health.said.isEmpty || health.said == 'Nothing logged yet today.'
          ? 'A glass of water, a meal - one tap each'
          : health.said,
      subtitleLines: 2,
      onTap: () => showHealth(context),
    ),
  );
}

const List<(String, String)> _meals = <(String, String)>[
  ('breakfast', 'Breakfast'),
  ('lunch', 'Lunch'),
  ('dinner', 'Dinner'),
];

/// Today's food and water, and the week.
class HealthSheet extends StatelessWidget {
  const HealthSheet({super.key, this.health, this.record});

  /// What the core said; read from the host when not given.
  final Health? health;

  /// Writes an op; the core by default. A test records the call instead.
  final Record? record;

  void _write(BuildContext context, String kind, Map<String, Object?> f) {
    final Record? given = record;
    if (given != null) {
      given(kind, f, DateTime.now());
    } else {
      CoreHost.actOn(context).act((Brain brain) => brain.lifeOp(kind, f));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Health h = health ?? CoreHost.maybeOf(context)?.health ?? Health.none;
    final ShellScope? shell = ShellScope.maybeOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Food and water'),
        Text(
          h.goal > 0 ? '${h.glasses} of ${h.goal}' : '${h.glasses}',
          style: Typo.hero(context).copyWith(color: p.ink),
        ),
        Text(
          h.glasses == 1 ? 'glass of water today' : 'glasses of water today',
          style: Typo.sub.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: Act(
                label: '+ A glass',
                main: true,
                onTap: () {
                  _write(context, 'water', <String, Object?>{'glasses': 1});
                  Feel.captured();
                  shell?.say?.call('A glass of water logged');
                },
              ),
            ),
            if (h.glasses > 0) ...<Widget>[
              const SizedBox(width: 8),
              Expanded(
                child: Act(
                  label: 'Take one back',
                  onTap: () {
                    _write(context, 'water', <String, Object?>{'glasses': -1});
                    shell?.say?.call('Taken back');
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 22),
        const SectionLabel('Meals today'),
        Frost(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Ledger(
            top: false,
            children: <Widget>[
              for (final (String word, String shown) in _meals)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          shown,
                          style: Typo.row.copyWith(color: p.ink),
                        ),
                      ),
                      Choice(
                        label: 'Ate',
                        on: h.meals[word] == true,
                        onTap: () {
                          _write(context, 'meal', <String, Object?>{
                            'meal': word,
                            'ate': true,
                          });
                          Feel.captured();
                        },
                      ),
                      const SizedBox(width: 8),
                      Choice(
                        label: 'Skipped',
                        on: h.meals[word] == false,
                        onTap: () {
                          _write(context, 'meal', <String, Object?>{
                            'meal': word,
                            'ate': false,
                          });
                          Feel.captured();
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const SectionLabel('Glasses a day, if you want a goal'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int n in const <int>[0, 6, 8, 10])
              Choice(
                label: n == 0 ? 'No goal' : '$n',
                on: h.goal == n,
                onTap: () {
                  _write(context, 'water_goal', <String, Object?>{
                    'glasses': n,
                  });
                  shell?.say?.call(n == 0 ? 'No goal' : '$n glasses a day');
                },
              ),
          ],
        ),
        if (h.weekLines.isNotEmpty) ...<Widget>[
          const SizedBox(height: 22),
          const SectionLabel('This week'),
          for (final String line in h.weekLines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(line, style: Typo.body.copyWith(color: p.ink)),
            ),
        ],
        const SizedBox(height: 14),
        Text(
          'Only what you log is kept, on this phone. Saekhi sets no goal of '
          'its own. You can also say it in Ask: "had 2 glasses of water", '
          '"skipped breakfast".',
          style: Typo.sub.copyWith(color: p.inkSoft),
        ),
      ],
    );
  }
}
