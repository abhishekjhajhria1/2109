/// Writing a note, and the one lookup every surface that shows one needs.
///
/// **The notes sheet that lived here is gone** (ADR-0117): what the reader
/// wrote is on You, in the Desk (`screens/desk.dart`), and every door that
/// opened this sheet opens You at *Notes*. What stays is the one way a note is
/// started, which the capture sheet, the Desk and a wanted link all share.
library;

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/view.dart';
import 'note.dart';

/// Starts a note, names it if a name was reached for, and opens it.
///
/// **Two ops, and the title is separate on purpose.** A note exists before it
/// is named, which is what lets somebody start typing and decide what it is
/// afterwards — and what lets a wanted link become a note that is already
/// called the right thing, so the backlink is live before a word is written.
void writeNote(BuildContext context, {String? titled}) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  if (host == null) return;
  final String named = titled?.trim() ?? '';
  String? made;
  host.act((Brain brain) {
    final DateTime now = DateTime.now();
    final String note = brain.createNote(now);
    if (named.isNotEmpty) {
      brain.titleNote(noteId: note, title: named, at: now);
    }
    made = note;
  });
  final String? id = made;
  if (id != null) showNote(context, id);
}

/// The concept the lexicon calls [title], if there is one.
///
/// Case-folded, because somebody typing a link is typing a name rather than an
/// identifier. Nothing else is normalised: matching on a fuzzier rule would
/// start claiming links the reader did not mean.
String? conceptNamed(CoreView view, String title) {
  final String wanted = title.toLowerCase();
  for (final MapEntry<String, String> named in view.titles.entries) {
    if (named.value.toLowerCase() == wanted) return named.key;
  }
  return null;
}
