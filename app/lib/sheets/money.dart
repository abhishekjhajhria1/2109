/// A spending log by tap or by saying it (ADR-0168).
///
/// On You, one row says the week in the core's sentence; it opens the
/// money sheet: the week, a bar against the budget when there is one, the
/// kinds it went on, this week's spends with *Take back* on each, and the
/// way to log one or set a budget. Saying *"spent 120 on lunch"* in Ask
/// offers the same spend for one tap (ADR-0165).
///
/// Every amount and sentence is the core's (`money.rs`). The form only
/// turns what was typed into the smallest unit - `120.50` into 12050 - and
/// the core refuses anything malformed. Nothing is read from a
/// notification, an SMS or a statement (`dec-spending-log`).
library;

import 'package:flutter/services.dart'
    show TextCapitalization, TextInputAction, TextInputType;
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
import '../design/metrics.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'life.dart' show Act;
import 'practice.dart' show Record;

/// Opens the money sheet.
void showMoney(BuildContext context) {
  showSheet(context, (BuildContext c) => const MoneySheet());
}

/// Opens the form that logs a spend, grown out of [origin].
void showSpendForm(BuildContext origin) {
  showFormSheet(
    origin,
    title: 'Log spending',
    form: (BuildContext c) => const SpendForm(),
  );
}

/// Opens the form that sets the weekly budget, grown out of [origin].
void showBudgetForm(BuildContext origin) {
  showFormSheet(
    origin,
    title: 'A weekly budget',
    form: (BuildContext c) => const BudgetForm(),
  );
}

/// What was typed as an amount, in the smallest unit: `120` is 12000,
/// `120.5` is 12050. Null for anything that is not an amount above zero.
int? minorOf(String typed) {
  final String clean = typed.replaceAll(',', '').replaceAll('₹', '').trim();
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(clean)) return null;
  final List<String> parts = clean.split('.');
  final int whole = int.parse(parts[0]);
  final int part = parts.length > 1 ? int.parse(parts[1].padRight(2, '0')) : 0;
  final int minor = whole * 100 + part;
  return minor > 0 ? minor : null;
}

/// The kinds a spend can be, as the form offers them; the wire's words.
const List<(String, String)> spendKinds = <(String, String)>[
  ('food', 'Food'),
  ('travel', 'Travel'),
  ('study', 'Study'),
  ('fun', 'Fun'),
  ('shopping', 'Shopping'),
  ('bills', 'Bills'),
  ('health', 'Health'),
  ('other', 'Other'),
];

String _kindLabel(String kind) => spendKinds
    .firstWhere(
      ((String, String) k) => k.$1 == kind,
      orElse: () => (kind, kind),
    )
    .$2;

/// Writes a spend or a budget: false when the core refused, and the form
/// stays open as it was.
bool _write(
  BuildContext context,
  Record? record,
  String kind,
  Map<String, Object?> fields,
) {
  if (record != null) {
    record(kind, fields, DateTime.now());
    return true;
  }
  return sheetWrite(
    CoreHost.maybeActOn(context),
    (Brain brain) => brain.lifeOp(kind, fields),
  );
}

/// The row on You.
class MoneyRow extends StatelessWidget {
  const MoneyRow({super.key, required this.spending});

  final Spending spending;

  @override
  Widget build(BuildContext context) => Frost(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: AppRow(
      flat: true,
      leading: HueTile(hue: Hue.green, glyph: Glyphs.tag),
      title: 'Money this week',
      // Until something is logged or a budget set, what the row is for.
      subtitle: spending.total == 0 && spending.budget == null
          ? 'Log what you spend, by tap or by saying it'
          : spending.said,
      subtitleLines: 2,
      onTap: () => showMoney(context),
    ),
  );
}

/// The week's money.
class MoneySheet extends StatelessWidget {
  const MoneySheet({super.key, this.spending, this.record});

  /// What the core said; read from the host when not given.
  final Spending? spending;

  /// Writes an op; the core by default. A test records the call instead.
  final Record? record;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Spending week =
        spending ?? CoreHost.maybeOf(context)?.spending ?? Spending.none;
    final int? budget = week.budget;
    final double share = budget == null || budget <= 0
        ? 0
        : (week.total / budget).clamp(0.0, 1.0);
    final bool over = (week.left ?? 0) < 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Money'),
        if (week.totalSaid.isNotEmpty && week.total > 0)
          Text(
            week.totalSaid,
            style: Typo.hero(context).copyWith(color: p.ink),
          ),
        const SizedBox(height: 4),
        Text(
          week.said.isEmpty ? 'Nothing logged yet.' : week.said,
          style: Typo.body.copyWith(color: p.ink),
        ),
        if (budget != null) ...<Widget>[
          const SizedBox(height: 12),
          Semantics(
            label: over
                ? 'Over the budget'
                : '${(share * 100).round()} percent of the budget',
            excludeSemantics: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ColoredBox(color: p.inkFaint.withValues(alpha: 0.25)),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: over ? 1 : share,
                      child: ColoredBox(
                        color: over ? Hue.coral.deep : p.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        for (final String line in week.lines) ...<Widget>[
          const SizedBox(height: 6),
          Text(line, style: Typo.sub.copyWith(color: p.inkSoft)),
        ],
        const SizedBox(height: 18),
        Act(
          label: 'Log spending',
          main: true,
          onTap: () => showSpendForm(context),
        ),
        const SizedBox(height: 8),
        Act(
          label: budget == null ? 'Set a weekly budget' : 'Change the budget',
          onTap: () => showBudgetForm(context),
        ),
        if (week.byKind.isNotEmpty) ...<Widget>[
          const SizedBox(height: 22),
          const SectionLabel('Where it went'),
          Frost(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
            child: Ledger(
              children: <Widget>[
                for (final SpendKindRow k in week.byKind)
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: _kindLabel(k.kind),
                    trailing: Text(
                      k.said,
                      style: Typo.body.copyWith(color: p.ink),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (week.recent.isNotEmpty) ...<Widget>[
          const SizedBox(height: 22),
          const SectionLabel('This week'),
          Frost(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
            child: Ledger(
              children: <Widget>[
                for (final SpendRow s in week.recent)
                  _SpendLine(spend: s, record: record),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Only what you log is counted. Nothing is read from messages, '
          'notifications or your bank. You can also say it in Ask: '
          '"spent 120 on lunch".',
          style: Typo.sub.copyWith(color: p.inkSoft),
        ),
      ],
    );
  }
}

class _SpendLine extends StatelessWidget {
  const _SpendLine({required this.spend, this.record});

  final SpendRow spend;
  final Record? record;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String on = spend.on.isEmpty ? _kindLabel(spend.kind) : spend.on;
    return AppRow(
      flat: true,
      chevron: false,
      title: '${spend.amount}  ·  $on',
      subtitle: _kindLabel(spend.kind),
      trailing: Semantics(
        button: true,
        label: 'Take back ${spend.amount} on $on',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _write(context, record, 'spend_dropped', <String, Object?>{
              'spent': spend.id,
            });
            Feel.done();
            ShellScope.maybeOf(context)?.say?.call('Taken back');
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: M.touch, minWidth: 64),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Take back',
                style: weighted(Typo.sub, 600).copyWith(color: p.accent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Logs one spend: how much, on what, and the kind - read from the words
/// unless one is picked.
class SpendForm extends StatefulWidget {
  const SpendForm({super.key, this.record});

  /// Writes the op; the core by default.
  final Record? record;

  @override
  State<SpendForm> createState() => _SpendFormState();
}

class _SpendFormState extends State<SpendForm> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _on = TextEditingController();

  /// The kind picked, or null for the core to read it from the words.
  String? _kind;

  @override
  void initState() {
    super.initState();
    _amount.addListener(_typed);
  }

  void _typed() => setState(() {});

  @override
  void dispose() {
    _amount.dispose();
    _on.dispose();
    super.dispose();
  }

  void _save() {
    final int? minor = minorOf(_amount.text);
    if (minor == null) {
      Feel.refused();
      ShellScope.maybeOf(
        context,
      )?.say?.call('Type an amount, like 120 or 45.50');
      return;
    }
    final String currency =
        CoreHost.maybeOf(context)?.spending.currency ?? 'INR';
    final bool wrote = _write(
      context,
      widget.record,
      'spent',
      <String, Object?>{
        'minor': minor,
        'currency': currency,
        'on': _on.text.trim(),
        'kind': ?_kind,
      },
    );
    if (wrote) sheetDone(context, 'Logged');
  }

  @override
  Widget build(BuildContext context) => FormSheet(
    foot: FormFoot(
      save: 'Log it',
      onSave: _amount.text.trim().isEmpty ? null : _save,
    ),
    children: <Widget>[
      PaperField(
        controller: _amount,
        label: 'How much',
        hint: 'e.g. 120',
        autofocus: true,
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        action: TextInputAction.next,
      ),
      PaperField(
        controller: _on,
        label: 'On what',
        hint: 'e.g. lunch',
        capitalization: TextCapitalization.sentences,
      ),
      PaperChoice<String?>(
        label: 'Kind',
        options: <(String?, String)>[
          (null, 'Read from the words'),
          ...spendKinds,
        ],
        chosen: _kind,
        onChoose: (String? kind) => setState(() => _kind = kind),
      ),
    ],
  );
}

/// Sets, changes or clears the weekly budget.
class BudgetForm extends StatefulWidget {
  const BudgetForm({super.key, this.record});

  /// Writes the op; the core by default.
  final Record? record;

  @override
  State<BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<BudgetForm> {
  final TextEditingController _amount = TextEditingController();

  @override
  void initState() {
    super.initState();
    _amount.addListener(_typed);
  }

  void _typed() => setState(() {});

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save({bool clear = false}) {
    final int? minor = clear ? 0 : minorOf(_amount.text);
    if (minor == null) {
      Feel.refused();
      ShellScope.maybeOf(context)?.say?.call('Type a weekly amount, like 2000');
      return;
    }
    final String currency =
        CoreHost.maybeOf(context)?.spending.currency ?? 'INR';
    final bool wrote = _write(
      context,
      widget.record,
      'spend_budget',
      <String, Object?>{'minor': minor, 'currency': currency},
    );
    if (wrote) {
      sheetDone(context, clear ? 'Budget cleared' : 'Budget set for each week');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool has = CoreHost.maybeOf(context)?.spending.budget != null;
    return FormSheet(
      lead:
          'Weeks run Monday to Sunday. Saekhi says what is left and what a '
          'day can hold to stay inside it - nothing more.',
      foot: FormFoot(
        save: 'Set the budget',
        onSave: _amount.text.trim().isEmpty ? null : _save,
        also: has
            ? QuietButton(label: 'No budget', onTap: () => _save(clear: true))
            : null,
      ),
      children: <Widget>[
        PaperField(
          controller: _amount,
          label: 'How much a week',
          hint: 'e.g. 2000',
          autofocus: true,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          action: TextInputAction.done,
        ),
      ],
    );
  }
}
