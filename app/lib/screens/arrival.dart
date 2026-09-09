/// Day one, and the reason it was written first.
///
/// This is the screen every single reader sees, and in the previous build it was
/// the last one anybody drew. Part 19, item 4.
///
/// **What the core actually answers on an empty log**, checked rather than
/// assumed (`test/fixtures/day-one.json`):
///
/// - `mapNodes` is `[]`. Not forty-nine unlit stars — *nothing*. So there is no
///   sky on this screen. Drawing one would mean inventing stars that stand for
///   no concept the reader has touched, which is decoration wearing the costume
///   of information.
/// - `roadmap` is empty, because nothing is chosen yet. The app cannot say what
///   to study until it is told what for.
/// - `today.headline` still reads "10 cards due", from the bundled deck. Which
///   is why **`exams.isEmpty` is the only reliable signal for day one** — a card
///   count is not one.
///
/// So the screen has exactly one idea on it and one decision. No tour, no
/// carousel, no "get started" button under a choice that is itself the action.
///
/// ## What changed when three roadmaps became twenty-nine
///
/// The list was flat and alphabetical, which was right for three and is a wall
/// at twenty-nine: DevOps sits between Databases and Frontend, and somebody who
/// came to learn Python has to read twenty names to find out that it is there.
/// A long list is not more choice, it is less — nobody reads to the bottom.
///
/// So the same rows now arrive **on shelves**, and a field filters them. Both
/// are the ordinary answer and neither is decoration:
///
/// - **The shelf is authored, never derived.** `group` is a field on the exam in
///   the content bundle, beside `name` and `blurb`, because a curator decides
///   that Statistics belongs with machine learning rather than with GMAT quant
///   and no id prefix knows that.
/// - **The field appears only when the list is long enough to need one**
///   ([_searchAbove], which is twelve). Below that it would be clutter over a
///   decision somebody can already see all of.
/// - **Filtering flattens.** Six headings over three results is scaffolding
///   around nothing, so a search shows matches and no shelves.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../design/feel.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';

/// How many roadmaps must exist before a search field earns its place.
///
/// Twelve is roughly a phone screen of rows at the default type size: below it
/// the reader can see everything by scrolling once, and a field would be a
/// control offering to solve a problem they do not have.
const int _searchAbove = 12;

/// The order the shelves are drawn in.
///
/// Fixed rather than alphabetical, because it is a judgement: exams first
/// because somebody preparing for one arrived for exactly that and should not
/// have to scroll, then the things people most often come to learn. A shelf the
/// content names that is missing from this list is drawn after the ones that are
/// in it, so a new group appears rather than disappearing.
const List<String> _shelfOrder = [
  'Exams',
  'Languages and platforms',
  'Systems',
  // Below Systems on purpose. Somebody who came for software scrolls past ten
  // roadmaps about circuits otherwise, and somebody who came for circuits is
  // looking for a heading rather than scanning for a name they half-remember.
  'Hardware and electronics',
  'Data and AI',
  'Craft',
  'Product and life',
];

/// The exam picker, as the whole first screen.
class Arrival extends StatefulWidget {
  const Arrival({
    super.key,
    required this.exams,
    required this.names,
    required this.groups,
    required this.blurbs,
    required this.onChoose,
  });

  /// Straight from `brain_exams`. Never a hardcoded list of three — the content
  /// bundle decides which exams exist, and it is updated without an app store
  /// review.
  final List<ExamStanding> exams;

  /// What each exam is called, from the content bundle.
  ///
  /// **Passed in rather than read from the host**, because the camera shoots
  /// this screen standing on its own and a `CoreHost` lookup there is a crash
  /// rather than a photograph.
  final String Function(String) names;

  /// Which shelf each exam sits on, from the same file and for the same reason.
  final String Function(String) groups;

  /// What each roadmap **is**, in the curator's own words, from the same file.
  ///
  /// This is the line somebody actually chooses on, and until 6 Sep 2026 no
  /// screen read it — every row said `8 concepts` instead, which is a fact
  /// about the size of a file rather than about whether this is the thing you
  /// came for. See ADR-0041.
  final String Function(String) blurbs;

  /// Records an `ExamChosen` op. The shell appends it; this screen only asks.
  final ValueChanged<String> onChoose;

  @override
  State<Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<Arrival> {
  final TextEditingController _typed = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// Every roadmap whose name **or blurb** contains what was typed.
  ///
  /// Deliberately a plain substring match, folded for case. Not a fuzzy match:
  /// on a list this size a typo is cheaper to fix than a wrong result is to
  /// understand, and a search that returns something surprising teaches people
  /// not to trust it — the same argument the lexicon makes about matching prose
  /// (ADR-0031).
  ///
  /// **The blurb is searched because it is the only place most words live.**
  /// Somebody looking for "algorithms" is looking for *Theory of DSA*, and no
  /// roadmap has that word in its name. Matching a line the curator wrote is
  /// still an exact match on authored text, so nothing about it is a guess.
  List<ExamStanding> get _matching {
    final String q = _query.trim().toLowerCase();
    final List<ExamStanding> found = [
      for (final ExamStanding e in widget.exams)
        if (q.isEmpty ||
            widget.names(e.id).toLowerCase().contains(q) ||
            widget.blurbs(e.id).toLowerCase().contains(q))
          e,
    ];
    found.sort((ExamStanding a, ExamStanding b) => widget
        .names(a.id)
        .toLowerCase()
        .compareTo(widget.names(b.id).toLowerCase()));
    return found;
  }

  /// The matches, on their shelves, in [_shelfOrder].
  List<(String, List<ExamStanding>)> get _shelved {
    final Map<String, List<ExamStanding>> by = <String, List<ExamStanding>>{};
    for (final ExamStanding e in _matching) {
      by.putIfAbsent(widget.groups(e.id), () => <ExamStanding>[]).add(e);
    }
    final List<String> order = [
      ..._shelfOrder.where(by.containsKey),
      // Anything the content named that this file has not heard of. Drawn last
      // rather than dropped: a shelf nobody listed is a content change, and
      // silently hiding a roadmap is the worse failure.
      ...by.keys.where((String g) => !_shelfOrder.contains(g)).toList()..sort(),
    ];
    return [for (final String g in order) (g, by[g]!)];
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool searchable = widget.exams.length > _searchAbove;
    final List<ExamStanding> matches = _matching;
    // Filtering flattens: six headings over three results is scaffolding around
    // nothing.
    final bool shelved = _query.trim().isEmpty;

    return SafeArea(
      // The bottom inset is spent deliberately below, because the shell has
      // already folded the navigation bar into it. Letting SafeArea eat it here
      // and then adding room again would count it twice.
      bottom: false,
      child: Measured(
        child: CustomScrollView(
          // The field is on this screen, so a scroll should put the keyboard
          // away rather than leave it covering the list being scrolled.
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  left: M.margin,
                  right: M.margin,
                  top: 32,
                  bottom: bottomRoom(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      // Chrome, not a claim about the reader — the core has no
                      // opinion about a question it has not been asked yet.
                      // Every sentence describing this reader comes from the
                      // core; this one describes the app.
                      //
                      // No hardcoded line break: a forced newline plus a natural
                      // wrap gives four ragged lines at 200% on a 360pt phone.
                      'What are you preparing for?',
                      style: Typo.hero(context).copyWith(color: p.ink),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Everything else follows from this. You can add another '
                      'later, and most of it will already be done.',
                      style: Typo.body.copyWith(color: p.inkSoft),
                    ),
                    if (searchable) ...[
                      const SizedBox(height: 22),
                      Writing(
                        controller: _typed,
                        // Counted, never written down. A number typed into a
                        // placeholder is a number that goes stale the next time
                        // a roadmap is authored, and nothing would fail.
                        hint: 'Search ${widget.exams.length} roadmaps',
                        action: TextInputAction.search,
                        // Nothing about a roadmap name is a sentence, and a
                        // capital arriving on its own would match nothing.
                        capitalization: TextCapitalization.none,
                        onChanged: (String q) => setState(() => _query = q),
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (matches.isEmpty)
                      // A real line, in the reader's own words, rather than an
                      // empty panel that reads as a failure to load.
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Nothing here called "${_query.trim()}".',
                          style: Typo.body.copyWith(color: p.inkSoft),
                        ),
                      )
                    else if (shelved)
                      for (final (String shelf, List<ExamStanding> on)
                          in _shelved) ...[
                        Heading(shelf),
                        _Shelf(
                          exams: on,
                          names: widget.names,
                          blurbs: widget.blurbs,
                          onChoose: widget.onChoose,
                        ),
                        const SizedBox(height: 26),
                      ]
                    else
                      _Shelf(
                        exams: matches,
                        names: widget.names,
                        blurbs: widget.blurbs,
                        onChoose: widget.onChoose,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One shelf of roadmaps.
class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.exams,
    required this.names,
    required this.blurbs,
    required this.onChoose,
  });

  final List<ExamStanding> exams;
  final String Function(String) names;
  final String Function(String) blurbs;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) => Panel(
    children: [
      for (int i = 0; i < exams.length; i++) ...[
        if (i > 0) RowRule(inset: RowRule.forRow(context, hasTile: false)),
        AppRow(
          title: names(exams[i].id),
          // **What it is, not how big it is.** Twenty-nine rows reading
          // `8 concepts`, `7 concepts`, `48 concepts` is a wall of one fact
          // nobody chooses on — and the curator had already written the line
          // that answers the question the screen is asking.
          subtitle: blurbs(exams[i].id),
          // Two lines, because these sentences are the content rather than a
          // secondary fact about it. At one line a third of them ended in an
          // ellipsis — "a process that can b…" — which is the screen truncating
          // the only thing on it that answers the question it asked.
          subtitleLines: 2,
          // The size still matters — a 48-concept roadmap is a term and a
          // seven-concept one is a weekend — so it keeps a place, at the
          // trailing edge where it can be scanned down the column without
          // taking the line that describes the thing. Monospaced, so the
          // figures line up with each other rather than with the words.
          trailing: _Size(concepts: exams[i].concepts),
          // No chevron. A chevron promises somewhere deeper to go; these rows
          // *are* the answer to the question above them, and the screen has
          // already said so.
          chevron: false,
          onTap: () {
            Feel.star();
            onChoose(exams[i].id);
          },
        ),
      ],
    ],
  );
}

/// How large a roadmap is, at the trailing edge of its row.
///
/// The unit is said once per row rather than never: `48` alone is a number
/// somebody has to decode, and this is the screen where they have the least
/// context to decode it with.
class _Size extends StatelessWidget {
  const _Size({required this.concepts});

  final int concepts;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Text(
      '$concepts',
      maxLines: 1,
      style: Typo.numeral.copyWith(color: p.inkFaint),
    );
  }
}
