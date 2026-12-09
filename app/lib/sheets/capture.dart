/// The front door for something the reader brought (ADR-0074).
///
/// Three ways in, and they were three rows at the bottom of a settings screen
/// until this existed: *Say it instead* and *Record the room* sat fourth and
/// fifth in a ledger on You, under a sky portrait, a census and a share row.
/// That is four taps and a scroll to say a sentence out loud — on the one
/// device where speaking is faster than typing, in an app whose whole claim is
/// that it is a second brain.
///
/// ## Why one sheet and not three keys
///
/// The reader does not arrive knowing which of the three they want; they arrive
/// with a thought. Three separate controls at the foot would be a decision
/// asked before the thought is safe. One door, then the choice, costs a tap and
/// removes the decision from the moment that matters.
///
/// ## The order is the argument, again
///
/// Speaking leads, because it is the fastest and because it is the thing a
/// phone can do that a browser cannot. Recording a room is second: it is the
/// same act at a different length. Writing is last, not because it matters
/// least but because it is the one every app has and the one nobody needs
/// shown to them.
///
/// ## Nothing here promises what it cannot do
///
/// The recorder's row says whether the model is on the phone *before* it is
/// tapped, because "one tap to start" followed by a 60 MB download is the kind
/// of surprise that costs a reader's trust once and permanently.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/ears.dart';
import '../core/shot.dart' as edge;
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'document.dart';
import 'listen.dart';
import 'notes.dart';
import 'shot.dart';
import 'speak.dart';
import 'tasks.dart';

/// Opens the ways in, grown out of [origin] - or, with [rise], from the
/// foot of the screen, when nothing was tapped (the home-screen shortcut).
void showCapture(BuildContext origin, {bool rise = false}) {
  showGrown(
    origin,
    title: 'Put something in',
    rise: rise,
    body: (BuildContext c) => const CaptureSheet(),
  );
}

class CaptureSheet extends StatefulWidget {
  const CaptureSheet({super.key, this.ears});

  /// The recorder, for a test that wants to say whether a model is present.
  /// Null in the app, where the sheet opens its own.
  final Ears? ears;

  @override
  State<CaptureSheet> createState() => _CaptureSheetState();
}

class _CaptureSheetState extends State<CaptureSheet> {
  late final Ears _ears = widget.ears ?? Ears();

  /// Whether the voice model is on the phone. Null until asked — and the row
  /// says nothing about it in the meantime rather than guessing wrong.
  bool? _held;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  @override
  void dispose() {
    // Only the one this sheet opened. A recorder handed in belongs to whoever
    // handed it over.
    if (widget.ears == null) _ears.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    final ({bool present, int bytes}) model = await _ears.model();
    if (!mounted) return;
    setState(() => _held = model.present);
  }

  /// Swaps this sheet for the one that does the work ([Grown.handOff]).
  ///
  /// **Replaced rather than stacked.** A reader who finishes speaking and
  /// closes that sheet should be back where they were, not looking at the menu
  /// they passed through on the way — and back has to take one press, not two.
  void _go(void Function(BuildContext) open) => Grown.handOff(context, open);

  @override
  Widget build(BuildContext context) {
    void Function(BuildContext) go(void Function(BuildContext) open) =>
        (BuildContext _) => _go(open);
    return ListSheet(
      lead:
          'It stays on this phone, in your own log, and nothing is kept until '
          'you say so.',
      sections: <SheetSection>[
        SheetSection(
          rows: <Widget>[
            PaperRow(
              title: 'Say it',
              sub: 'Hold and talk · read it back before it is kept',
              onTap: go(showSpeak),
            ),
            PaperRow(
              title: 'Record the room',
              sub: _room,
              subLines: 2,
              onTap: go(showListen),
            ),
            PaperRow(
              title: 'Write it',
              sub: 'A blank page',
              onTap: go((BuildContext c) => writeNote(c)),
            ),
            // **Pictures the reader chooses** (ADR-0126): Android's own
            // picker, so no permission, and each goes through the review a
            // shared image does.
            PaperRow(
              title: 'From your photos',
              sub: 'Choose up to ten · only their words are kept',
              onTap: (BuildContext _) => _photos(),
            ),
            // **Scan a page** (ADR-0126 §7): Google's scanner, then the
            // PDF review - one scan, one note.
            PaperRow(
              title: 'Scan a page',
              sub: 'A book, a handout, a whiteboard · its words, read here',
              onTap: (BuildContext _) => _scan(),
            ),
            // **A PDF** (ADR-0127): Android's file picker, then its words
            // reviewed before any is kept.
            PaperRow(
              title: 'A PDF',
              sub: 'Notes, a past paper, a guide · its words, read here',
              onTap: (BuildContext _) => _pdf(),
            ),
            // **A thing to do is something a reader arrives with too**
            // (ADR-0103): the assignment due Friday is a thought to keep
            // before it is lost, as much as a sentence is.
            PaperRow(
              title: 'To do',
              sub: 'With a date or without · planned into your day',
              onTap: go(showTasks),
            ),
          ],
        ),
      ],
    );
  }

  /// The picker first, over this sheet, so there is still somewhere to come
  /// back to when the reader chooses nothing.
  Future<void> _photos() async {
    final edge.SharedShots? chosen = await edge.pickPhotos();
    if (!mounted || chosen == null) return;
    _go((BuildContext from) => showShots(from, chosen.uris));
  }

  Future<void> _scan() async {
    final edge.Scanned scanned = await edge.scanPages();
    if (!mounted) return;
    final String? pdf = scanned.pdf;
    if (pdf == null) {
      if (scanned.noScanner) {
        ShellScope.maybeOf(context)?.say?.call(
          'This phone has no scanner. Choose From your photos instead.',
        );
      }
      return;
    }
    _go((BuildContext from) => showDocument(from, pdf));
  }

  Future<void> _pdf() async {
    final String? uri = await edge.pickPdf();
    if (!mounted || uri == null) return;
    _go((BuildContext from) => showDocument(from, uri));
  }

  /// What the recorder will actually do when it is tapped.
  String get _room => switch (_held) {
    true => 'A lecture or a conversation · read on this phone',
    false => 'A lecture or a conversation · needs a one-off download first',
    null => 'A lecture or a conversation',
  };
}
