/// What you saved, by where it sits in the queue.
///
/// This used to be the lower half of the Atlas screen, scrolling up over the
/// sky. It moved into a sheet when the map became a world you move through: a
/// map you can only see half of is a map you cannot read, and a list that
/// scrolls over a canvas fights every pan the canvas wants.
///
/// **It is still the same destination.** The atlas is a bound set of maps *and*
/// a bound collection, because a capture is saved *about* concepts and a
/// concept is lit *by* captures — one object graph seen twice. Two destinations
/// would make a reader hop between halves of one idea. A sheet keeps them
/// together and gives each the whole window while it is being read.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/when.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'page.dart';

/// Opens the library.
void showLibrary(BuildContext context) {
  showSheet(context, (BuildContext c) => LibrarySheet(view: CoreHost.of(c)));
}

/// The shelves.
class LibrarySheet extends StatelessWidget {
  const LibrarySheet({super.key, required this.view});

  /// Everything the core currently says.
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final LibraryView library = view.library;

    if (library.isEmpty) {
      // **The absence is stated, not dressed up.** There is nothing to triage,
      // and a placeholder row would be a hole advertised. It says where saving
      // happens, because that is the one thing a reader needs to know here.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Heading('Nothing saved yet'),
          Text(
            'Things you save while reading arrive here, and the concepts they '
            'touch light up on the map.',
            style: Typo.body.copyWith(color: p.inkSoft),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Shelf(
          title: 'To deal with',
          count: library.inboxCount,
          items: library.inbox,
        ),
        _Shelf(title: 'Later', count: library.laterCount, items: library.later),
        _Shelf(
          title: 'Archived',
          count: library.archivedCount,
          items: library.archived,
        ),
      ],
    );
  }
}

/// One triage state, or nothing when it holds nothing.
///
/// A heading with no rows under it is a promise the screen did not keep, so an
/// empty shelf is absent rather than shown empty.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.title, required this.count, required this.items});

  final String title;
  final int count;
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // **The count is the core's**, never `items.length` — the list may be
          // capped and the number never is.
          Heading('$title · $count'),
          Ledger(
            children: <Widget>[
              for (final Item item in items) _ItemRow(item: item),
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    // The subline is a temperature only when there is nothing more specific to
    // say about the capture, so the pip appears exactly when the word it
    // qualifies is there to be qualified.
    final String sub = _subtitle();
    final Temperature t = heatToken(item.heat);
    final String title = item.title.isEmpty ? item.url : item.title;
    return AppRow(
      flat: true,
      title: title,
      subtitle: sub,
      temperature: sub == t.word ? t : null,
      // The page itself (ADR-0115): open it, be brought back to it, and see
      // what else is about the same thing.
      onTap: () => showKeptPage(
        context,
        capture: item.id,
        title: item.title,
        url: item.url.isEmpty ? null : item.url,
        remindAt: item.remindAt,
      ),
    );
  }

  /// How long it is, and how much of it has been worked.
  ///
  /// **No reading time is invented for an image.** A screenshot has no word
  /// count and never will, so the core reports none and this says nothing rather
  /// than guessing a couple of minutes.
  String _subtitle() {
    final List<String> parts = <String>[];
    // First, because it is the one thing on the row the reader chose.
    final DateTime? back = item.remindAt;
    if (back != null) parts.add(backWhen(back, DateTime.now()));
    final int? minutes = item.minutes;
    if (minutes != null && minutes > 0) parts.add('$minutes min');
    if (item.highlights > 0) {
      parts.add(
        item.highlights == 1 ? '1 highlight' : '${item.highlights} highlights',
      );
    }
    if (parts.isEmpty) return heatToken(item.heat).word;
    return parts.join(' · ');
  }
}
