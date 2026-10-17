/// A note on a shelf, and a grid of them (ADR-0110).
///
/// **Not a card.** In this app a card is asked in review (`docs/glossary.md`);
/// these are notes, each drawn with its glimpse - the few lines the core chose.
///
/// One widget for Today's band and for the notes sheet, because they answer
/// the same question - *what did I write?* - and a note that looked different
/// in two places would make a reader wonder whether they were two notes.
///
/// ## Everything drawn is the core's
///
/// The order, which lines a glimpse shows, how far each is cut, whether a line is
/// a box and whether it is ticked: all of it arrives in [ShelfNote]. This file
/// draws boxes as boxes and does not read a single `[ ]` of markdown.
///
/// ## No colour
///
/// A note is drawn in ink on the panel surface. In this app a colour says how well
/// somebody knows something (I-35), and a note's colour would say something
/// false; Keep's colours became labels, which are words (ADR-0110).
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import 'note.dart';

/// Notes in columns, in the core's order read across and then down.
///
/// **Two columns while two still fit the reader's words, one when they do
/// not.** The threshold is measured at the reader's own text size, not the
/// column's width alone - at 200% on a 360pt phone a note half the width holds
/// three letters to a line, and a grid of those is worse than a list.
class NoteGrid extends StatelessWidget {
  const NoteGrid({super.key, required this.notes, this.onOpen});

  final List<ShelfNote> notes;

  /// What a tap does. Opens the note when null.
  final void Function(BuildContext context, ShelfNote note)? onOpen;

  /// How wide a column must be, at the reader's text size, to hold a note.
  static const double _fewest = 150;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) {
    final double scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints room) {
        final int columns = (room.maxWidth - _gap) / 2 / scale >= _fewest
            ? 2
            : 1;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int column = 0; column < columns; column++) ...<Widget>[
              if (column > 0) const SizedBox(width: _gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (
                      int i = column;
                      i < notes.length;
                      i += columns
                    ) ...<Widget>[
                      if (i >= columns) const SizedBox(height: _gap),
                      ShelfNoteView(note: notes[i], onOpen: onOpen),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// One note on a shelf: its name, its glimpse, how much of its list is done,
/// and its labels.
class ShelfNoteView extends StatelessWidget {
  const ShelfNoteView({super.key, required this.note, this.onOpen});

  final ShelfNote note;
  final void Function(BuildContext context, ShelfNote note)? onOpen;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final String? title = note.title;

    return Semantics(
      button: true,
      label: _spoken(),
      excludeSemantics: true,
      child: Pressable(
        onTap: () => onOpen == null
            ? showNote(context, note.id)
            : onOpen!(context, note),
        builder: (BuildContext context, bool down, Duration follow) =>
            AnimatedContainer(
              duration: follow,
              decoration: ShapeDecoration(
                color: down ? p.surfaceHover : p.surface,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(R.panel),
                  side: BorderSide(color: p.rule, width: M.hair),
                ),
              ),
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (note.pinned)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'PINNED',
                        style: Typo.section.copyWith(color: p.inkFaint),
                      ),
                    ),
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Typo.row.copyWith(color: p.ink),
                      ),
                    ),
                  for (final Glimpse line in note.glimpse)
                    _Line(line: line, k: k),
                  if (note.boxes > 0 || note.labels.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          if (note.boxes > 0)
                            Text(
                              '${note.boxesDone} of ${note.boxes} done',
                              style: Typo.caption.copyWith(color: p.inkFaint),
                            ),
                          for (final String label in note.labels)
                            LabelChip(label: label),
                        ],
                      ),
                    ),
                ],
              ),
            ),
      ),
    );
  }

  /// What a screen reader hears: the name, then the lines in order, with a
  /// box said as ticked or not - never "checkbox, checkbox".
  String _spoken() {
    final List<String> parts = <String>[
      if (note.pinned) 'Pinned',
      note.title ?? 'Untitled note',
      for (final Glimpse line in note.glimpse)
        switch (line.look) {
          GlimpseLook.box =>
            '${line.done ? 'ticked' : 'not ticked'}, ${line.text}',
          _ => line.text,
        },
      if (note.boxes > 0) '${note.boxesDone} of ${note.boxes} done',
    ];
    return parts.join('. ');
  }
}

/// One line of a glimpse: a heading, a box, or words.
class _Line extends StatelessWidget {
  const _Line({required this.line, required this.k});

  final Glimpse line;
  final double k;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    switch (line.look) {
      case GlimpseLook.heading:
        return Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text(
            line.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Typo.sub.copyWith(color: p.ink, fontWeight: FontWeight.w600),
          ),
        );
      case GlimpseLook.box:
        return Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.only(top: 1.5 * k, right: 6),
                child: Glyph(
                  line.done ? Glyphs.ticked : Glyphs.box,
                  size: 15 * k,
                  color: line.done ? p.inkFaint : p.inkSoft,
                ),
              ),
              Expanded(
                child: Text(
                  line.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Typo.sub.copyWith(
                    color: line.done ? p.inkFaint : p.inkSoft,
                    decoration: line.done ? TextDecoration.lineThrough : null,
                    decorationColor: p.inkFaint,
                  ),
                ),
              ),
            ],
          ),
        );
      case GlimpseLook.line:
        return Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text(
            line.text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Typo.sub.copyWith(color: p.inkSoft),
          ),
        );
    }
  }
}

/// A label - a `#tag` - as ink on a sunk chip. **No colour**, as every tag in
/// this app is drawn (ADR-0110).
class LabelChip extends StatelessWidget {
  const LabelChip({
    super.key,
    required this.label,
    this.count,
    this.chosen = false,
    this.words,
  });

  final String label;

  /// Drawn instead of `#label` - for the one chip that is not a label, *All*.
  final String? words;

  /// How many notes carry it, when the chip filters a shelf.
  final int? count;

  /// Whether it is the filter in force. Said by a hairline and the ink's
  /// weight, never by a colour.
  final bool chosen;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final int? n = count;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: ShapeDecoration(
        color: chosen ? p.surface : p.surfaceSunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(R.chip),
          side: chosen
              ? BorderSide(color: p.ink, width: M.hair * 2)
              : BorderSide.none,
        ),
      ),
      child: Text(
        words ?? (n == null ? '#$label' : '#$label · $n'),
        style: Typo.caption.copyWith(
          color: chosen ? p.ink : p.inkSoft,
          fontWeight: chosen ? FontWeight.w600 : null,
        ),
      ),
    );
  }
}
