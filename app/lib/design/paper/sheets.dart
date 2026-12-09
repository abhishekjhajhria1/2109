/// The three sheet templates (ADR-0198): a list, a form and a picker. Each
/// is a body for `showGrown` built from the Paper kit, so every sheet in
/// the first half draws the approved sheet the same way - a 22 pt title,
/// sentence-case labels, pills that go ink when chosen, sunk value boxes,
/// ink and quiet buttons.
///
/// - **List** ([ListSheet]): an optional lead line from the core, sections
///   of rows under their labels, an empty line, buttons at the end.
/// - **Form** ([showFormSheet], [FormSheet], [FormFoot]): fields and
///   choices scrolling, *Save* in the sheet's foot - under the scroll,
///   above the keyboard. The form is one widget that builds both, so its
///   own state holds what was typed and *Save* reads it.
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

/// A write landed: felt as *done* (ADR-0197), the sheet goes home, and
/// the shell says [said] once it has - with [action] when the write can be
/// taken back - and then runs [then]. Null [said] says nothing: what
/// changed is in plain view. Standing alone - a test, the camera - there is
/// no sheet to close, and both happen at once.
void sheetDone(
  BuildContext context,
  String? said, {
  String? action,
  VoidCallback? onAction,
  VoidCallback? then,
}) {
  final ShellScope? shell = ShellScope.maybeOf(context);
  Feel.done();
  void after() {
    if (said != null) {
      shell?.say?.call(said, action: action, onAction: onAction);
    }
    then?.call();
  }

  if (GrownScope.maybeOf(context) == null) {
    after();
  } else {
    Grown.close(context, then: after);
  }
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

/// A sheet's figure in the sentence face (ADR-0206): *₹250*. Today's
/// language inside a sheet - the number a reader opened it for, large, at
/// the sentence face's smaller size so it never outshouts the screen
/// behind. The words are the core's; the core's sentence goes under it.
class SheetFigure extends StatelessWidget {
  const SheetFigure(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: PaperType.say(
        context,
        width: 360,
      ).copyWith(color: Paper.of(context).ink),
    ),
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

/// The list template: a lead line, what the list is about, sections of
/// rows, an empty line, the buttons at the end and a faint closing line.
class ListSheet extends StatelessWidget {
  const ListSheet({
    super.key,
    required this.sections,
    this.lead,
    this.head,
    this.empty,
    this.end = const <Widget>[],
    this.note,
  });

  final List<SheetSection> sections;

  /// The core's line above the sections.
  final String? lead;

  /// Under the lead, above the sections: what the rows are about - the
  /// week's total, the kept page's own words, the line To do adds from.
  final Widget? head;

  /// Said when no section has anything to show.
  final String? empty;

  /// Buttons after the last section: an ink one and quiet ones.
  final List<Widget> end;

  /// Faint, last: where the list's facts come from, what is never read.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final String? said = lead;
    final String? none = empty;
    final List<SheetSection> shown = <SheetSection>[
      for (final SheetSection s in sections)
        if (s._shown) s,
    ];
    final Widget? top = head;
    final List<Widget> children = <Widget>[
      if (said != null && said.isNotEmpty) SheetLead(said),
      if (top != null) ...<Widget>[
        if (said != null && said.isNotEmpty)
          const SizedBox(height: PaperSpace.s4),
        top,
      ],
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
    final String? last = note;
    if (last != null && last.isNotEmpty) {
      children
        ..add(const SizedBox(height: PaperSpace.s4))
        ..add(
          Text(
            last,
            style: PaperType.small.copyWith(color: Paper.of(context).inkFaint),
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

/// Opens a form (ADR-0198) out of [origin]. [form] builds the whole page
/// under the title - a [FormSheet], usually inside the form's own state -
/// so its fields and its *Save* read the same typed words.
void showFormSheet(
  BuildContext origin, {
  required String title,
  required WidgetBuilder form,
  bool rise = false,
}) {
  showGrown(origin, title: title, rise: rise, page: form);
}

/// The form template's page: a lead line and the fields and choices, with
/// room between them, scrolling; [foot] under them, in reach above the
/// keyboard. Open it with [showFormSheet]: it lays itself out as the whole
/// page under the title, not as a body.
///
/// Standing alone - a test, the camera - the foot follows the fields.
class FormSheet extends StatelessWidget {
  const FormSheet({super.key, required this.children, this.foot, this.lead});

  /// `PaperField`s, `PaperChoice`s under their labels, `PaperBox`es.
  final List<Widget> children;

  /// A [FormFoot], usually.
  final Widget? foot;

  final String? lead;

  @override
  Widget build(BuildContext context) {
    final String? said = lead;
    final Widget? end = foot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SheetScroll(
          footed: end != null,
          child: Column(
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
          ),
        ),
        if (end != null) SheetFoot(child: end),
      ],
    );
  }
}

/// A form's foot: *Save* full width in ink, and a quieter second beside it
/// - *Remove* - when there is one. No [onSave] draws *Save* not yet ready.
///
/// When the two words do not fit side by side at the reader's text size,
/// *Save* takes the line and the second goes under it: measured on the
/// words, not the column, so *Save* is never squeezed to an empty pill at
/// 200% on a small phone.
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

  /// The quieter second, before *Save*.
  final QuietButton? also;

  /// Both pills' sides, and a quiet pill's border.
  static const double _pad = 22 * 2 + 3;

  @override
  Widget build(BuildContext context) {
    final Widget ink = InkButton(label: save, onTap: onSave, wide: true);
    final QuietButton? second = also;
    if (second == null) return ink;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    double width(String word, TextStyle style) {
      final TextPainter measure = TextPainter(
        text: TextSpan(text: word, style: style),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final double w = measure.width + _pad;
      measure.dispose();
      return w;
    }

    const FontWeight bold = FontWeight.w600;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double need =
            width(second.label, PaperType.control.copyWith(fontWeight: bold)) +
            PaperSpace.s3 +
            width(
              save,
              PaperType.label.copyWith(
                fontSize: PaperSize.body,
                fontWeight: bold,
              ),
            );
        if (need > box.maxWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ink,
              const SizedBox(height: PaperSpace.s2),
              second,
            ],
          );
        }
        return Row(
          children: <Widget>[
            second,
            const SizedBox(width: PaperSpace.s3),
            Expanded(child: ink),
          ],
        );
      },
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
    final Pick? did = widget.onPick(value);
    if (did == null) return;
    _picked = true;
    final VoidCallback? undo = did.undo;
    sheetDone(
      context,
      did.said,
      action: undo == null ? null : 'Undo',
      onAction: undo,
    );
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
            // The option is what the reader chooses on, so it wraps rather
            // than ending in an ellipsis: at 200% on a narrow phone *I don't
            // know where to start* was cut to *I don't know wher…*.
            title: o.title,
            titleLines: 3,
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
