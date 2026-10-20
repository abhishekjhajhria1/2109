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
/// ## What changed when three roadmaps became twenty-nine
///
/// The list was flat and alphabetical, which was right for three and is a wall
/// at twenty-nine. So the same rows arrive **on shelves**, and a field filters
/// them:
///
/// - **The shelf is authored, never derived.** `group` is a field on the exam in
///   the content bundle, beside `name` and `blurb`.
/// - **The field appears only when the list is long enough to need one**
///   ([_searchAbove], which is twelve).
/// - **Filtering flattens.** Six headings over three results is scaffolding
///   around nothing, so a search shows matches and no shelves.
///
/// ## One path or several (ADR-0055), and the one question (ADR-0057)
///
/// **Every row toggles, and each tap is its op** — so nothing chosen is held on
/// the screen to be lost, and a second tap undoes the first. Once anything is
/// followed, the one filled object on the screen is the capsule that starts,
/// and it says how much the reader has taken on.
///
/// Starting asks **the one question asked at first start**: whether the app may
/// notice how the reader studies. It lists exactly what is noticed, says it stays
/// on the phone, and both answers are recorded — a "not now" is a decision too.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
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
  // The three degrees and the civil services, straight after the exams: each
  // is a syllabus somebody arrives to finish, not a skill they came to browse.
  'UPSC',
  'Medicine (MBBS)',
  'Engineering',
  // Before the skill shelves because a role is the reason to open them: the
  // SDE-1 path already weights concepts from Systems, Craft and the rest.
  'Careers and roles',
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

/// The roadmap picker, as the whole first screen.
class Arrival extends StatefulWidget {
  const Arrival({
    super.key,
    required this.exams,
    required this.names,
    required this.groups,
    required this.blurbs,
    required this.onChoose,
    this.concepts,
    this.inScope = 0,
    this.onStart,
    this.waiting = const <String>{},
  });

  /// Followed paths whose content has not reached the phone yet (ADR-0055).
  /// Their rows say so rather than drawing a sigil from nothing.
  final Set<String> waiting;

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

  /// What each roadmap **is**, in the curator's own words (ADR-0041).
  final String Function(String) blurbs;

  /// Each roadmap's own concepts, which its sigil is drawn from (ADR-0054).
  ///
  /// Null or empty draws no sigil rather than a made-up one — a face that is
  /// not drawn from what the roadmap teaches would be decoration.
  final List<String> Function(String)? concepts;

  /// A row was tapped: follow it, or drop it if it is followed already. The
  /// shell writes the op; this screen only asks.
  final ValueChanged<String> onChoose;

  /// How many concepts the followed paths hold between them, as the core's
  /// roadmap counts them — what starting would mean.
  final int inScope;

  /// Start, with the answer to the first-start question: may the app notice
  /// how the reader studies (ADR-0057). Null where nothing can start — the
  /// camera, and tests that only pick.
  final ValueChanged<bool>? onStart;

  @override
  State<Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<Arrival> {
  final TextEditingController _typed = TextEditingController();
  String _query = '';

  /// Whether the first-start question is up.
  bool _asking = false;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// Every roadmap whose name **or blurb** contains what was typed.
  ///
  /// Deliberately a plain substring match, folded for case. Not a fuzzy match:
  /// on a list this size a typo is cheaper to fix than a wrong result is to
  /// understand (ADR-0031). **The blurb is searched because it is the only place
  /// most words live** — somebody looking for "algorithms" wants *Theory of
  /// DSA*, and no roadmap has that word in its name.
  List<ExamStanding> get _matching {
    final String q = _query.trim().toLowerCase();
    final List<ExamStanding> found = [
      for (final ExamStanding e in widget.exams)
        if (q.isEmpty ||
            widget.names(e.id).toLowerCase().contains(q) ||
            widget.blurbs(e.id).toLowerCase().contains(q))
          e,
    ];
    found.sort(
      (ExamStanding a, ExamStanding b) => widget
          .names(a.id)
          .toLowerCase()
          .compareTo(widget.names(b.id).toLowerCase()),
    );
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
    final int following = widget.exams
        .where((ExamStanding e) => e.chosen)
        .length;
    final bool ready = following > 0 && widget.onStart != null;
    // Filtering flattens: six headings over three results is scaffolding
    // around nothing.
    final bool shelved = _query.trim().isEmpty;
    final double foot = ready ? 52 * drawScale(context) + 40 : 0;

    return Stack(
      children: [
        SafeArea(
          // The bottom inset is spent deliberately below, because the shell has
          // already folded the navigation bar into it.
          bottom: false,
          child: Measured(
            child: CustomScrollView(
              // The field is on this screen, so a scroll should put the
              // keyboard away rather than leave it covering the list.
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: M.margin,
                      right: M.margin,
                      top: 32,
                      bottom: bottomRoom(context) + foot,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          // Chrome, not a claim about the reader. No hardcoded
                          // line break: a forced newline plus a natural wrap
                          // gives four ragged lines at 200% on a 360pt phone.
                          'What are you following?',
                          style: Typo.hero(context).copyWith(color: p.ink),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'One path or several. Anything they share, you '
                          'learn once.',
                          style: Typo.body.copyWith(color: p.inkSoft),
                        ),
                        if (searchable) ...[
                          const SizedBox(height: 22),
                          Writing(
                            controller: _typed,
                            // Counted, never written down — a number typed into
                            // a placeholder goes stale the next time a roadmap
                            // is authored.
                            hint: 'Search ${widget.exams.length} roadmaps',
                            action: TextInputAction.search,
                            capitalization: TextCapitalization.none,
                            onChanged: (String q) => setState(() => _query = q),
                          ),
                        ],
                        if (following > 0) ...[
                          const SizedBox(height: 14),
                          Text(
                            'FOLLOWING $following · ${widget.inScope} CONCEPTS',
                            style: Typo.section.copyWith(color: p.inkSoft),
                          ),
                        ],
                        const SizedBox(height: 24),
                        if (matches.isEmpty)
                          // A real line, in the reader's own words, rather than
                          // an empty list that reads as a failure to load.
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
                              concepts: widget.concepts,
                              waiting: widget.waiting,
                              onChoose: widget.onChoose,
                            ),
                            const SizedBox(height: 26),
                          ]
                        else
                          _Shelf(
                            exams: matches,
                            names: widget.names,
                            blurbs: widget.blurbs,
                            concepts: widget.concepts,
                            waiting: widget.waiting,
                            onChoose: widget.onChoose,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (ready && !_asking)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: CapsuleFoot(
              child: Capsule(
                label: following == 1
                    ? 'Start with 1 path'
                    : 'Start with $following paths',
                detail: '${widget.inScope} CONCEPTS',
                onTap: () => setState(() => _asking = true),
              ),
            ),
          ),
        if (_asking)
          Positioned.fill(
            child: _Ask(
              onAnswer: (bool yes) {
                setState(() => _asking = false);
                widget.onStart?.call(yes);
              },
            ),
          ),
      ],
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
    this.concepts,
    this.waiting = const <String>{},
  });

  final List<ExamStanding> exams;
  final String Function(String) names;
  final String Function(String) blurbs;
  final List<String> Function(String)? concepts;
  final Set<String> waiting;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Ledger(
      children: [
        for (final ExamStanding exam in exams)
          AppRow(
            flat: true,
            // **Every roadmap has a face, drawn from what it teaches** — its own
            // concepts, placed by the hash the map uses, ringed when followed.
            // Two roadmaps that overlap look like they overlap.
            leading: switch (concepts?.call(exam.id)) {
              final List<String> ids when ids.isNotEmpty => Sigil(
                concepts: ids,
                heat: const <String, Heat>{},
                following: exam.chosen,
              ),
              _ => null,
            },
            title: names(exam.id),
            // **What it is, not how big it is** (ADR-0041), on two lines,
            // because these sentences are the content rather than a note
            // about it.
            subtitle: blurbs(exam.id),
            subtitleLines: 2,
            // Following is the state, said in ink. Otherwise **the overlap,
            // where there is one** — the one fact on the row about this reader
            // rather than about the roadmap, and what makes a second path an
            // overlay rather than a restart. Otherwise the size, because a
            // 48-concept roadmap is a term and a seven-concept one a weekend.
            trailing: waiting.contains(exam.id)
                // Followed, and its content is not here yet. Said, not drawn
                // as an error: everything already held keeps working.
                ? Text(
                    'WHEN ONLINE',
                    maxLines: 1,
                    style: Typo.instrument.copyWith(color: p.inkSoft),
                  )
                : exam.chosen
                ? Text(
                    'FOLLOWING',
                    maxLines: 1,
                    style: Typo.instrument.copyWith(color: p.ink),
                  )
                : exam.shares > 0
                ? Text(
                    '${exam.shares} SHARED',
                    maxLines: 1,
                    style: Typo.instrument.copyWith(color: p.inkFaint),
                  )
                : _Size(concepts: exam.concepts),
            // No chevron. These rows *are* the answer to the question above
            // them, and a second tap takes the answer back.
            chevron: false,
            onTap: () {
              Feel.star();
              onChoose(exam.id);
            },
          ),
      ],
    );
  }
}

/// How large a roadmap is, at the trailing edge of its row.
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

/// The one question asked at first start (ADR-0057).
///
/// **It lists exactly what is noticed**, each with what it is for, and says it
/// stays on the phone. Nothing is recorded until it is answered, and both
/// answers are ops. Every line in it must be true of the code: nothing here
/// promises a use the app does not make.
class _Ask extends StatelessWidget {
  const _Ask({required this.onAnswer});

  final ValueChanged<bool> onAnswer;

  static const List<(String, String)> _what = <(String, String)>[
    ('When you hesitate', 'the pause before you check an answer'),
    ('Where you stop', 'so reviews come in runs you finish'),
    ('What you open', 'which parts of the app you actually use'),
    ('Aloud or tapped', 'how you answer a card'),
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Widget rule = Container(height: M.hair, color: p.rule);
    return Stack(
      children: [
        // The list behind is dimmed and takes no touch: this is a question,
        // and the only ways out are its two answers.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: ColoredBox(color: p.ground.withValues(alpha: 0.6)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Measured(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(R.sheet),
                ),
                border: Border(
                  top: BorderSide(color: p.rule, width: M.hair),
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.9,
                ),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    22,
                    26,
                    22,
                    MediaQuery.paddingOf(context).bottom + 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Let it learn from how you study?',
                        style: Typo.title(context).copyWith(color: p.ink),
                      ),
                      const SizedBox(height: 16),
                      rule,
                      for (final (String label, String what) in _what) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label.toUpperCase(),
                                style: Typo.instrument.copyWith(
                                  color: p.inkFaint,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                what,
                                style: Typo.sub.copyWith(color: p.ink),
                              ),
                            ],
                          ),
                        ),
                        rule,
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'It stays on this phone. Nothing is sent. Turn it off '
                        'in Settings at any time.',
                        style: Typo.caption.copyWith(color: p.inkSoft),
                      ),
                      const SizedBox(height: 18),
                      Capsule(label: 'Allow', onTap: () => onAnswer(true)),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onAnswer(false),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: M.touch),
                          alignment: Alignment.center,
                          child: Text(
                            'Not now',
                            style: Typo.row.copyWith(color: p.inkSoft),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
