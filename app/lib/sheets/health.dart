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
import '../design/kit.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/shell.dart';
import 'practice.dart' show Record;

/// Opens food and water, grown out of [origin].
void showHealth(BuildContext origin) {
  showFormSheet(
    origin,
    title: 'Food and water',
    form: (BuildContext c) => const HealthSheet(),
  );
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

/// Today's food and water, and the week. A form with no *Save*: each tap
/// writes at once and the sheet stays, reading the core again.
class HealthSheet extends StatelessWidget {
  const HealthSheet({super.key, this.health, this.record});

  /// What the core said; read from the host when not given.
  final Health? health;

  /// Writes an op; the core by default. A test records the call instead.
  final Record? record;

  bool _write(BuildContext context, String kind, Map<String, Object?> f) {
    final Record? given = record;
    if (given != null) {
      given(kind, f, DateTime.now());
      return true;
    }
    return sheetWrite(
      CoreHost.maybeActOn(context),
      (Brain brain) => brain.lifeOp(kind, f),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Health h = health ?? CoreHost.maybeOf(context)?.health ?? Health.none;
    final ShellScope? shell = ShellScope.maybeOf(context);
    return FormSheet(
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PaperBox(
              label: h.glasses == 1
                  ? 'Glass of water today'
                  : 'Glasses of water today',
              value: h.goal > 0 ? '${h.glasses} of ${h.goal}' : '${h.glasses}',
            ),
            const SizedBox(height: PaperSpace.s3),
            Row(
              children: <Widget>[
                Expanded(
                  child: InkButton(
                    label: '+ A glass',
                    wide: true,
                    onTap: () {
                      if (!_write(context, 'water', <String, Object?>{
                        'glasses': 1,
                      })) {
                        return;
                      }
                      Feel.done();
                      shell?.say?.call('A glass of water logged');
                    },
                  ),
                ),
                if (h.glasses > 0) ...<Widget>[
                  const SizedBox(width: PaperSpace.s3),
                  QuietButton(
                    label: 'Take one back',
                    onTap: () {
                      if (_write(context, 'water', <String, Object?>{
                        'glasses': -1,
                      })) {
                        shell?.say?.call('Taken back');
                      }
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
        for (final (String word, String shown) in _meals)
          PaperChoice<bool>(
            label: shown,
            options: const <(bool, String)>[(true, 'Ate'), (false, 'Skipped')],
            chosen: h.meals[word],
            // Each choice writes, so it is felt once the core has said yes
            // (ADR-0197): a refusal is then felt as one, not a step first.
            feels: false,
            onChoose: (bool ate) {
              if (_write(context, 'meal', <String, Object?>{
                'meal': word,
                'ate': ate,
              })) {
                Feel.step();
              }
            },
          ),
        PaperChoice<int>(
          label: 'Glasses a day, if you want a goal',
          options: <(int, String)>[
            for (final int n in const <int>[0, 6, 8, 10])
              (n, n == 0 ? 'No goal' : '$n'),
          ],
          chosen: h.goal,
          feels: false,
          onChoose: (int n) {
            if (_write(context, 'water_goal', <String, Object?>{
              'glasses': n,
            })) {
              Feel.step();
              shell?.say?.call(n == 0 ? 'No goal' : '$n glasses a day');
            }
          },
        ),
        if (h.weekLines.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const PaperLabel('This week', gutter: 0),
              for (final String line in h.weekLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    line,
                    style: PaperType.body.copyWith(color: p.ink),
                  ),
                ),
            ],
          ),
        Text(
          'Only what you log is kept, on this phone. Saekhi sets no goal of '
          'its own. You can also say it in Ask: "had 2 glasses of water", '
          '"skipped breakfast".',
          style: PaperType.small.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}
