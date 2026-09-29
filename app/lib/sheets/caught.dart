/// What the reader copied somewhere else, offered rather than taken (ADR-0080).
///
/// ## The offer is the whole feature
///
/// Nothing about this text has been written anywhere when this sheet opens. It
/// was read from the clipboard a moment ago, held in memory, and handed here.
/// If the reader closes this sheet it is dropped and **no trace of it exists
/// anywhere** — no op, no file, not even a note that it was offered.
///
/// That is what keeps this compatible with rule 4 of `AGENTS.md`: the explicit
/// user action is the tap on *Keep it*, and everything before that tap is an
/// offer, which is the same thing the companion has always been allowed to
/// make. See ADR-0080 section 1.
///
/// ## Why it is shown at all rather than saved quietly
///
/// A clipboard holds passwords, addresses and half-finished messages far more
/// often than it holds something worth studying. An app that swept it into a
/// permanent, exported, synced log would be doing the single most invasive
/// thing in this product, and it would be doing it silently. So the reader sees
/// exactly what would be kept, in full, before anything happens.
///
/// ## Why it becomes a note and not a capture
///
/// A capture is something to read later and is sorted by what it is about; a
/// paste is text the reader already has, already chose, and will want to find
/// by its words. A note is the shape that fits, and it opens straight away so
/// the thing can be titled while the reason for keeping it is still in mind.
library;

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'note.dart';

/// Offers what was on the clipboard, or words shared from another app
/// ([heading] then says so).
void showCaught(
  BuildContext context,
  String text, {
  String heading = 'Keep what you copied?',
}) {
  showSheet(
    context,
    (BuildContext _) => CaughtSheet(text: text, heading: heading),
  );
}

/// The offer.
class CaughtSheet extends StatelessWidget {
  const CaughtSheet({
    super.key,
    required this.text,
    this.heading = 'Keep what you copied?',
  });

  /// The question at the top: the clipboard's, or a share's (ADR-0102).
  final String heading;

  /// The copied text, exactly as the phone handed it over. **Never trimmed,
  /// cleaned or reformatted here** — what is kept has to be what was shown,
  /// and a surface quietly improving somebody's text is a surface they cannot
  /// predict.
  final String text;

  /// How much of it the preview shows before it is cut.
  ///
  /// Generous rather than tidy: the question this sheet asks is *is this worth
  /// keeping*, and a two-line preview of a long paste is not enough to answer
  /// it. Long enough to recognise, short enough that the two rows underneath
  /// are still on screen without scrolling on a small phone.
  static const int _preview = 600;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool cut = text.length > _preview;
    final String shown = cut ? '${text.substring(0, _preview)}…' : text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(heading),
        Text(
          shown,
          style: Typo.body.copyWith(color: p.ink),
          // A cap on the tall case as well as the long one: a paste of six
          // hundred characters with no spaces in it is still one paragraph,
          // and a sheet taller than the phone has no rows on it.
          maxLines: 12,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 10),
        Text(
          _size(text, cut: cut),
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Keep it',
              subtitle: 'Becomes a note you can title and search',
              onTap: () => _keep(context),
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Not this one',
              // Says what happens to it, because the thing people want to know
              // about a feature that reads their clipboard is what it does
              // with the times they say no.
              subtitle: 'Forgotten. Nothing is written down',
              onTap: () => ShellScope.of(context).dismissTop(),
            ),
          ],
        ),
      ],
    );
  }

  /// The one fact worth stating: how much there is.
  ///
  /// Counted in words rather than characters, because words is the unit a
  /// person estimates reading time in and characters is the unit a computer
  /// finds convenient.
  String _size(String text, {required bool cut}) {
    final int words = text.split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).length;
    final String counted = words == 1 ? '1 word' : '$words words';
    return cut ? '$counted · shown in part' : counted;
  }

  /// Makes the note, fills it, and opens it.
  ///
  /// **Two ops and then a save**, which is the same path *Write something*
  /// takes — a note exists before it is named, and the text goes in through
  /// `saveNote` so the core runs the same markdown parse and the same block
  /// reconciliation as every other note. Nothing here decides what a block is.
  void _keep(BuildContext context) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;

    String? made;
    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.saveNote(noteId: note, text: text, at: now);
      made = note;
    });

    final ShellScope shell = ShellScope.of(context);
    // Replaced rather than stacked: closing the note should put the reader back
    // where they were, not looking at the offer they already answered.
    shell.dismissTop();

    final String? id = made;
    if (id != null) showNote(context, id);
  }
}
