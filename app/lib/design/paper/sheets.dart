/// The three sheet templates (ADR-0198): a list, a form and a picker. Each
/// is a body for `showGrown` built from the Paper kit, so every sheet in
/// the first half draws the approved sheet the same way - a 22 pt title,
/// sentence-case labels, pills that go ink when chosen, sunk value boxes,
/// ink and quiet buttons.
///
/// - **List** ([ListSheet]): an optional lead line from the core, sections
///   of rows under their labels, an empty line, buttons at the end.
/// - **Form** ([showFormSheet], [FormSheet], [FormFoot]): fields and
///   choices in the body, *Save* in the sheet's foot - under the scroll,
///   above the keyboard. Its working state is made when the sheet opens,
///   shared by the fields and the foot, and disposed when the sheet goes.
/// - **Picker** ([PickerSheet]): the options as rows; a tap is the choice.
///   It writes, closes, and says what happened, with *Undo* where the core
///   can undo.
///
/// The haptics follow ADR-0197: a choice inside a form is a step
/// (`PaperChoice`), a pick or a *Save* that lands is *done*, a refused
/// write is *refused* ([sheetWrite]), and opening is silent.
library;

import 'package:flutter/widgets.dart';

import '../../core/brain.dart';
import '../../core/view.dart';
import '../../shell/grow.dart';
import '../../shell/shell.dart';
import '../feel.dart';
import 'kit.dart';
import 'tokens.dart';
import 'type.dart';

/// Writes [op] through the core: false when there is no core or it
/// refused, and the refusal is felt (ADR-0197). A sheet that gets false
/// stays open as it was rather than closing as if the write had landed.
///
/// Takes the host rather than a context, so an *Undo* said after the sheet
/// has gone can still write: take it with `CoreHost.maybeActOn` while the
/// sheet is open.
bool sheetWrite(CoreHostState? host, void Function(Brain) op) {
  if (host == null) return false;
  try {
    host.act(op);
  } on BrainError {
    Feel.refused();
    return false;
  }
  return true;
}

/// The lead line at the top of a sheet: the core's one sentence about what
/// is below, soft.
class SheetLead extends StatelessWidget {
  const SheetLead(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: PaperType.small.copyWith(color: Paper.of(context).inkSoft),
  );
}

/// One section of a [ListSheet]: its label and its rows.
class SheetSection {
  const SheetSection({
    required this.rows,
    this.label,
    this.trailing,
    this.empty,
  });

  /// `PaperRow`s, usually.
  final List<Widget> rows;

  /// Sentence case; none for a list of one section.
  final String? label;

  /// At the label's far end: a count, or *Add*.
  final Widget? trailing;

  /// Said under the label when there are no rows. Without it an empty
  /// section is left out.
  final String? empty;

  bool get _shown => rows.isNotEmpty || empty != null;
}

/// The list template: a lead line, sections of rows, an empty line, and
/// the buttons at the end.
class ListSheet extends StatelessWidget {
  const ListSheet({
    super.key,
    required this.sections,
    this.lead,
    this.empty,
    this.end = const <Widget>[],
  });

  final List<SheetSection> sections;

  /// The core's line above the sections.
  final String? lead;

  /// Said when no section has anything to show.
  final String? empty;

  /// Buttons after the last section: an ink one and quiet ones.
  final List<Widget> end;

  @override
  Widget build(BuildContext context) {
    final String? said = lead;
    final String? none = empty;
    final List<SheetSection> shown = <SheetSection>[
      for (final SheetSection s in sections)
        if (s._shown) s,
    ];
    final List<Widget> children = <Widget>[
      if (said != null && said.isNotEmpty) SheetLead(said),
    ];
    for (final SheetSection s in shown) {
      if (children.isNotEmpty) {
        children.add(const SizedBox(height: PaperSpace.s5));
      }
      final String? label = s.label;
      if (label != null) {
        children.add(PaperLabel(label, gutter: 0, trailing: s.trailing));
      }
      final String? nothing = s.empty;
      if (s.rows.isEmpty && nothing != null) {
        children.add(PaperEmpty(nothing));
      }
      children.addAll(s.rows);
    }
    if (shown.isEmpty && none != null) children.add(PaperEmpty(none));
    if (end.isNotEmpty) {
      children
        ..add(const SizedBox(height: PaperSpace.s5))
        ..add(
          Wrap(
            spacing: PaperSpace.s2,
            runSpacing: PaperSpace.s2,
            children: end,
          ),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}

/// Opens a form (ADR-0198) out of [origin]: [make] its working state when
/// the sheet opens; [fields] in the body and [foot] in the sheet's foot,
/// both built again whenever the state notifies; the state disposed when
/// the sheet goes, however it goes.
///
/// [make] is called without a context: read what the form starts from
/// before opening it.
void showFormSheet<F extends ChangeNotifier>(
  BuildContext origin, {
  required String title,
  required F Function() make,
  required Widget Function(BuildContext context, F form) fields,
  required Widget Function(BuildContext context, F form) foot,
  bool rise = false,
}) {
  showGrown(
    origin,
    title: title,
    rise: rise,
    around: (Widget sheet) => _FormHost<F>(make: make, child: sheet),
    body: (BuildContext c) => fields(c, _FormScope.of<F>(c)),
    foot: (BuildContext c) => foot(c, _FormScope.of<F>(c)),
  );
}

/// Holds a form's working state for as long as its sheet is up.
class _FormHost<F extends ChangeNotifier> extends StatefulWidget {
  const _FormHost({required this.make, required this.child});

  final F Function() make;
  final Widget child;

  @override
  State<_FormHost<F>> createState() => _FormHostState<F>();
}

class _FormHostState<F extends ChangeNotifier> extends State<_FormHost<F>> {
  late final F _form = widget.make();

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _FormScope<F>(notifier: _form, child: widget.child);
}

class _FormScope<F extends ChangeNotifier> extends InheritedNotifier<F> {
  const _FormScope({required F super.notifier, required super.child});

  static F of<F extends ChangeNotifier>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FormScope<F>>()!.notifier!;
}

/// The form template's body: a lead line, then the fields and choices with
/// room between them.
class FormSheet extends StatelessWidget {
  const FormSheet({super.key, required this.children, this.lead});

  /// `PaperField`s, `PaperChoice`s under their labels, `PaperBox`es.
  final List<Widget> children;

  final String? lead;

  @override
  Widget build(BuildContext context) {
    final String? said = lead;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (said != null && said.isNotEmpty) ...<Widget>[
          SheetLead(said),
          const SizedBox(height: PaperSpace.s4),
        ],
        for (int i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: PaperSpace.s5),
          children[i],
        ],
      ],
    );
  }
}

/// A form's foot: *Save* full width in ink, and a quieter second beside it
/// - *Remove* - when there is one. No [onSave] draws *Save* not yet ready.
class FormFoot extends StatelessWidget {
  const FormFoot({
    super.key,
    required this.save,
    required this.onSave,
    this.also,
  });

  /// The ink button's word: *Save*, *Add*, *Keep*.
  final String save;
  final VoidCallback? onSave;

  /// A `QuietButton` before it.
  final Widget? also;

  @override
  Widget build(BuildContext context) {
    final Widget ink = InkButton(label: save, onTap: onSave, wide: true);
    final Widget? second = also;
    if (second == null) return ink;
    return Row(
      children: <Widget>[
        second,
        const SizedBox(width: PaperSpace.s3),
        Expanded(child: ink),
      ],
    );
  }
}

/// One option in a [PickerSheet].
@immutable
class PickerOption<T> {
  const PickerOption(this.value, this.title, {this.sub});

  final T value;
  final String title;

  /// What it comes to, under the title: the day and time it means.
  final String? sub;
}

/// What a pick did, said once the sheet has gone home: the words, and an
/// undo where the core can take it back.
@immutable
class Pick {
  const Pick(this.said, {this.undo});

  final String said;
  final VoidCallback? undo;
}

/// The picker template: the options as rows, and a tap is the choice. The
/// tap writes once - a second tap while the sheet goes home does nothing -
/// closes the sheet, and says what happened.
class PickerSheet<T> extends StatefulWidget {
  const PickerSheet({
    super.key,
    required this.options,
    required this.onPick,
    this.lead,
    this.chosen,
    this.note,
  });

  final List<PickerOption<T>> options;

  /// Writes the choice and says what it did; null when the core refused
  /// (through [sheetWrite], which felt it), and the sheet stays open.
  final Pick? Function(T value) onPick;

  /// Above the options: what is being picked for.
  final Widget? lead;

  /// The option already in force, ticked.
  final T? chosen;

  /// A faint line after the options: what the pick will do.
  final String? note;

  @override
  State<PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<PickerSheet<T>> {
  bool _picked = false;

  void _pick(T value) {
    if (_picked) return;
    final ShellScope? shell = ShellScope.maybeOf(context);
    final Pick? did = widget.onPick(value);
    if (did == null) return;
    _picked = true;
    Feel.done();
    final VoidCallback? undo = did.undo;
    void say() => shell?.say?.call(
      did.said,
      action: undo == null ? null : 'Undo',
      onAction: undo,
    );
    // Standing alone - a test, the camera - there is no sheet to close.
    if (GrownScope.maybeOf(context) == null) {
      say();
    } else {
      Grown.close(context, then: say);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Widget? lead = widget.lead;
    final String? note = widget.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (lead != null) ...<Widget>[
          lead,
          const SizedBox(height: PaperSpace.s3),
        ],
        for (final PickerOption<T> o in widget.options)
          PaperRow(
            title: o.title,
            sub: o.sub,
            trailing: o.value == widget.chosen
                ? PenTick(done: true, onTap: null, label: o.title)
                : null,
            onTap: (_) => _pick(o.value),
          ),
        if (note != null && note.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(note, style: PaperType.small.copyWith(color: p.inkFaint)),
        ],
      ],
    );
  }
}
