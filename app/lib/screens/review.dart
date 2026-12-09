/// Review: the one mode, not a destination.
///
/// Full-bleed, no navbar — the shell draws it over everything, because a person
/// answering cards should not be one thumb-slip from leaving. The whole loop is
/// here: a question in the voice, a tap to read the answer, four grades, and the
/// sky at the end.
///
/// Three rules this screen exists to honour:
///
/// - **The grades carry the interval, never a colour** (ADR-0100 §2). There is no
///   red *Again* and no green *Easy*; colour in this app is a temperature and a
///   grade is not one. What tells the four apart is the word and the number of
///   days each would buy — which is the honest thing to weigh anyway.
/// - **`brain_review`, through the host, is the only write.** It copies the
///   card into this reader's log before recording the answer; a hand-built
///   review op would leave every projection dropping a review of a card it has
///   never heard of. Each grade is one `act`, so it is flushed and the rest of
///   the app is already correct the moment the session closes.
/// - **`grade` is 1..4 — the number the buttons name**, never an index. An
///   off-by-one corrupts every future interval without failing anything.
///
/// **Drawn as the owner-approved redo drawing has it** (M6 of the one-look
/// plan): *Close* and how many are left across the top; one card on paper,
/// which turns over to its answer; *Show answer* in ink at the thumb, then
/// the four grades as equal pills; and at the end a small drawn deck the pen
/// ticks, with the screen's one sentence. The sky that used to rise at the
/// end went with the old look.
library;

import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/territory.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/instrument.dart' show Neighbourhood;
import '../design/kit.dart' show bottomRoom, drawScale;
import '../design/motion.dart';
import '../design/paper/glass.dart' show paperPastel;
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../sheets/note.dart' show showNote;
import '../shell/shell.dart';

/// The four grades, in the order a hand meets them and the order the model
/// numbers them. The word is all that separates them — see the header.
const List<(int, String)> _grades = [
  (1, 'Again'),
  (2, 'Hard'),
  (3, 'Good'),
  (4, 'Easy'),
];

/// The review session.
class Review extends StatefulWidget {
  const Review({
    super.key,
    this.previewCards,
    this.previewTitles,
    this.previewNodes,
    this.previewWorld,
    this.run,
  });

  /// How many cards to offer before pausing to ask whether to go on, or null
  /// for the whole queue (ADR-0056). **A size, not a wall.** It is where this
  /// reader's accuracy falls away, or where they usually put a review down,
  /// and the pause's primary action is to keep going.
  final int? run;

  /// The content's graph, injected for the camera so the neighbourhood above a
  /// question can be drawn with no core behind it. Null in the app, where it is
  /// the host's territory.
  final Territory? previewWorld;

  /// An injected queue for the camera, which runs on a host with no live core to
  /// ask. Null in the app, where the cards come from `brain_due_cards` and every
  /// grade is written back through the core.
  final List<DueCard>? previewCards;

  /// Injected concept id → title for the camera, standing in for the core's
  /// lexicon. Null in the app, where names come from the host.
  final Map<String, String>? previewTitles;

  /// The reader's temperatures, injected for the camera, which the
  /// neighbourhood above a question is drawn at. Null in the app, where they
  /// are read from the host **in `build`**, after this session's grades.
  final List<MapNode>? previewNodes;

  @override
  State<Review> createState() => _ReviewState();
}

class _ReviewState extends State<Review> with TickerProviderStateMixin {
  /// The queue, fetched once from the core. A snapshot: grading writes ops, but
  /// the session works through the cards it opened with rather than re-reading a
  /// queue that shrinks under its own feet.
  List<DueCard> _cards = const [];
  String? _failed;
  bool _fetched = false;

  int _index = 0;
  bool _revealed = false;
  bool _done = false;

  /// How long the current question was up before the answer was shown. Sent
  /// with every grade; **kept by the core only if the reader allowed
  /// observing** (ADR-0057), so this side never has to know.
  Duration? _revealedAfter;

  /// The card index the session pauses at, or null for no pause.
  int? _pauseAt;

  /// Whether the session is paused at the end of a run.
  bool _paused = false;

  /// Time on the current card, for the model's own timing signal.
  final Stopwatch _watch = Stopwatch();

  /// The reveal, and the grade row 40ms behind it.
  ///
  /// **Both controllers are created eagerly in [initState], not in a lazy field
  /// initialiser.** `vsync: this` calls `createTicker`, which looks up the
  /// `TickerMode` inherited widget — and a session that opens with nothing due
  /// goes straight to the close screen, never touches either controller, and so
  /// performs that lookup for the first time in [dispose], on a deactivated
  /// element. That trips the framework's ancestor-lookup assertion: fatal in
  /// debug, and in release a lookup on a tree that is no longer stable. Same
  /// trap as the sky's ticker, and it wants the same answer — a controller that
  /// was never driven costs nothing.
  late final AnimationController _reveal;

  /// The card advancing: the graded one away to the left, the next growing
  /// into its place from a little smaller (the drawing's deck: one card, no
  /// stacked edges).
  late final AnimationController _advance;

  DueCard? _outgoing;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(
      vsync: this,
      duration: D.reveal + D.revealLag,
    );
    _advance = AnimationController(vsync: this, duration: D.grade);
  }

  /// The shell this session claimed back from, kept for [dispose] — where an
  /// inherited lookup is no longer allowed. Null when mounted without a shell,
  /// as the camera and `review_test.dart` mount it.
  ShellScope? _shell;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shell == null) {
      _shell = context.getInheritedWidgetOfExactType<ShellScope>();
      _shell?.claimBack(_back);
    }
    if (_fetched) return;
    _fetched = true;
    final List<DueCard>? injected = widget.previewCards;
    if (injected != null) {
      // The camera's queue. Nothing here may touch [CoreHost], which boots a
      // real log through `path_provider` and a content bundle through
      // `rootBundle` — a test host has neither, and both are futures anyway.
      _cards = injected;
    } else {
      try {
        final String? json = CoreHost.actOn(
          context,
        ).brain?.dueCards(DateTime.now());
        if (json != null) _cards = DueCard.parseAll(json);
      } on Object catch (e) {
        _failed = '$e';
      }
    }
    if (_cards.isEmpty) {
      _done = true;
    } else {
      _watch.start();
      _pauseAt = widget.run;
      if (!_injected) {
        // **After the frame**, because recording re-reads the host, and doing
        // that while this sheet is still being built is a setState-during-build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final CoreHostState host = CoreHost.actOn(context);
          if (host.brain?.mayObserve ?? false) {
            host.act((brain) => brain.placeVisited('review', DateTime.now()));
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _shell?.releaseBack(_back);
    _reveal.dispose();
    _advance.dispose();
    super.dispose();
  }

  /// System back, taken as the ✕ on whatever is showing — so leaving part-way
  /// through a run is recorded the same way whichever exit the thumb found.
  bool _back() {
    if (_done || _paused) {
      _close();
    } else {
      _putDown();
    }
    return true;
  }

  void _showAnswer() {
    if (_revealed) return;
    _revealedAfter = _watch.elapsed;
    setState(() => _revealed = true);
    if (reduced(context)) {
      _reveal.value = 1;
    } else {
      _reveal.forward(from: 0);
    }
  }

  void _grade(int grade) {
    if (_advance.isAnimating) return;
    final DueCard card = _cards[_index];
    Feel.graded();
    // The only write. `act` records the review and re-reads every projection,
    // so Today, the census and the map are correct behind this sheet before it
    // is even closed.
    //
    // Skipped for an injected queue, and that is the whole reason the injection
    // exists: the camera drives this loop for real — taps *Show answer*, taps a
    // grade, watches the card leave — and there is no core behind it to record
    // the answer in.
    if (!_injected) {
      CoreHost.actOn(context).act(
        (brain) => brain.review(
          cardId: card.card,
          grade: grade,
          took: _watch.elapsed,
          at: DateTime.now(),
          revealedAfter: _revealedAfter,
          // Graded by touch. There is no spoken answer in a review yet, and
          // saying "voice" for a tap would be a false fact in a log that
          // keeps everything.
          spoken: false,
        ),
      );
    }
    setState(() {
      _outgoing = card;
      _revealed = false;
      _reveal.value = 0;
    });

    void land() {
      if (!mounted) return;
      setState(() {
        _outgoing = null;
        _index += 1;
        _watch
          ..reset()
          ..start();
        _revealedAfter = null;
        if (_index >= _cards.length) {
          _done = true;
          _watch.stop();
          // The one heavier note in the app, and it is earned.
          Feel.finished();
        } else if (_pauseAt case final int at when _index >= at) {
          _paused = true;
          _watch.stop();
        }
      });
    }

    if (reduced(context)) {
      land();
    } else {
      _advance.forward(from: 0).whenComplete(land);
    }
  }

  void _close() => ShellScope.of(context).dismissTop();

  /// Put down part-way through a run.
  ///
  /// Recorded — when the reader allowed it — as where they stopped (ADR-0057),
  /// which is the evidence a run length is sized from. **Not at a run's pause**:
  /// there the app suggested the stop, and recording it would feed the app's
  /// own suggestion back to itself as if it were the reader's habit.
  void _putDown() {
    final int left = _cards.length - _index;
    if (!_injected && _index > 0 && left > 0) {
      CoreHost.actOn(context).act(
        (brain) =>
            brain.reviewLeft(answered: _index, left: left, at: DateTime.now()),
      );
    }
    _close();
  }

  /// Another run, from the pause.
  void _keepGoing() => setState(() {
    _paused = false;
    _pauseAt = _index + (widget.run ?? _cards.length);
    _watch
      ..reset()
      ..start();
  });

  @override
  Widget build(BuildContext context) {
    return PaperGround(
      child: _done
          ? _CloseScreen(
              reviewed: _index,
              empty: _cards.isEmpty,
              onClose: _close,
            )
          : _paused
          ? _RunBreak(
              answered: _index,
              left: _cards.length - _index,
              next: (widget.run ?? 0).clamp(1, _cards.length - _index),
              onMore: _keepGoing,
              onClose: _close,
            )
          : SafeArea(
              child: Column(
                // **Stretched**, so every card starts at the margin. Centred —
                // the default — let a short question shrink the card area to
                // its own width and float it in from the edge, while a long one
                // started at the margin: the eye had to find each new card
                // sideways as well as down.
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopBar(left: _cards.length - _index, onClose: _putDown),
                  Expanded(child: _cardArea(context)),
                  _BottomBar(
                    revealed: _revealed,
                    advancing: _outgoing != null,
                    reveal: _reveal,
                    card: _index < _cards.length ? _cards[_index] : null,
                    onShow: _showAnswer,
                    onGrade: _grade,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _cardArea(BuildContext context) {
    if (_failed != null) {
      final Paper p = Paper.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(PaperSpace.gutter),
          child: Text(
            'The queue could not be opened.',
            style: PaperType.body.copyWith(color: p.inkSoft),
          ),
        ),
      );
    }
    final DueCard current = _cards[_index];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double w = c.maxWidth;
        return AnimatedBuilder(
          animation: _advance,
          builder: (BuildContext context, Widget? _) {
            final double t = _advance.value;
            final DueCard? out = _outgoing;
            if (out == null) {
              return _Card(
                card: current,
                answer: _reveal,
                concept: _conceptName(current),
                standsOn: _standsOn(current),
                // The card itself turns over too, as a real one would.
                onTurn: _revealed ? null : _showAnswer,
              );
            }
            final DueCard? incoming = _index + 1 < _cards.length
                ? _cards[_index + 1]
                : null;
            return Stack(
              children: [
                // The graded card leaves to the left; no fade, only travel.
                Transform.translate(
                  offset: Offset(-t * w, 0),
                  child: _Card(
                    card: out,
                    answer: kAlwaysCompleteAnimation,
                    concept: _conceptName(out),
                    standsOn: _standsOn(out),
                  ),
                ),
                if (incoming != null)
                  // Waiting unseen, a little smaller, and growing into place
                  // as the other leaves.
                  Opacity(
                    opacity: t,
                    child: Transform.scale(
                      scale: 0.965 + 0.035 * t,
                      child: _Card(
                        card: incoming,
                        answer: kAlwaysDismissedAnimation,
                        concept: _conceptName(incoming),
                        standsOn: _standsOn(incoming),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  /// Whether this session's queue was handed to it rather than asked for. True
  /// only under the camera; the app never sets it.
  bool get _injected => widget.previewCards != null;

  /// What the card's concept is called — the core's lexicon (ADR-0026) in the
  /// app, the injected map under the camera.
  ///
  /// Falls back to the id exactly as [CoreView.nameOf] does: an id on screen is
  /// obviously a missing title, and a name assembled from one is not.
  String _conceptName(DueCard card) {
    final Map<String, String>? titles = widget.previewTitles;
    if (titles != null) return titles[card.concept] ?? card.concept;
    if (_injected) return card.concept;
    return CoreHost.of(context).nameOf(card.concept);
  }

  /// What the card's concept stands on, each with the reader's temperature for
  /// it — the neighbourhood drawn above the question (ADR-0054).
  ///
  /// **The map's own edges**, from the territory, so the picture above a card
  /// is the one the Atlas would trace for it. Empty under a camera given no
  /// world, and then nothing is drawn rather than a guess.
  List<(String, Heat)> _standsOn(DueCard card) {
    final Territory? injected = widget.previewWorld;
    if (_injected && injected == null) return const <(String, Heat)>[];
    final Territory world = injected ?? CoreHost.of(context).territory;
    final Map<String, Heat> heat = <String, Heat>{
      for (final MapNode n in _sky(context)) n.id: n.heat,
    };
    return <(String, Heat)>[
      for (final String id in world.standsOn(card.concept))
        (id, heat[id] ?? Heat.unlit),
    ];
  }

  /// Every concept this reader has touched, as the core sees them **after**
  /// this session's grades.
  ///
  /// Read here in `build` rather than cached at fetch time. Caching it would
  /// draw the neighbourhood from before the reviews — a surface holding its
  /// own opinion, and wrong in exactly the quiet way that is hard to notice.
  List<MapNode> _sky(BuildContext context) =>
      widget.previewNodes ?? CoreHost.of(context).sky;
}

/// *Close*, and how many cards are left.
///
/// **Counted, not a bar** (ADR-0054), and since M6 counted in words, as the
/// redo drawing has it: *12 left*, then *11 left*. It is orientation and not a
/// countdown — it describes a queue the reader chose to open, and nothing
/// about it grows more urgent by itself.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.left, required this.onClose});

  /// Cards still to answer, the one on screen included.
  final int left;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double gutter = PaperSpace.gutterFor(
      MediaQuery.sizeOf(context).width,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: EdgeInsets.fromLTRB(gutter - 12, 6, gutter - 12, 0),
        child: Row(
          children: [
            WordButton(label: 'Close', onTap: onClose),
            const Spacer(),
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '$left left',
                  style: PaperType.time.copyWith(color: p.inkFaint),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One card: the question on its face, the answer on its back, and a turn
/// between them.
///
/// **Anchored, not floating** (ADR-0058): every card is the same size and
/// stands in the same place, so the eye never hunts for the next question.
/// The question sits in the middle of its face; a long one, or a large type
/// size, scrolls inside the card rather than being cut.
class _Card extends StatelessWidget {
  const _Card({
    required this.card,
    required this.answer,
    required this.concept,
    required this.standsOn,
    this.onTurn,
  });

  final DueCard card;

  /// Drives the turn, 0 (face up) to 1 (answer up). A constant animation for
  /// the frozen outgoing and incoming cards, the live controller for the
  /// current one.
  final Animation<double> answer;

  final String concept;

  /// What the concept stands on, with the reader's temperature for each.
  final List<(String, Heat)> standsOn;

  /// Turns the card over when its face is tapped; null once it is turned, and
  /// on a card in flight.
  final VoidCallback? onTurn;

  @override
  Widget build(BuildContext context) {
    // The turn leads; it is over before the grades have finished arriving.
    final Animation<double> turn = CurvedAnimation(
      parent: answer,
      curve: const Interval(0, 0.82, curve: ease),
    );
    final double gutter = PaperSpace.gutterFor(
      MediaQuery.sizeOf(context).width,
    );
    final VoidCallback? tapped = onTurn;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints room) {
        // As tall as the drawing's card, or the room there is; taller with the
        // type, so a long question at 200% has its words before its scroll.
        final double h = math.min(
          480 * drawScale(context),
          room.maxHeight - 24,
        );
        final Widget face = _Side(height: h, child: _face(context));
        final Widget back = _Side(height: h, child: _back(context));
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: Center(
            child: AnimatedBuilder(
              animation: turn,
              builder: (BuildContext context, Widget? _) {
                final double v = turn.value;
                final bool backUp = v >= 0.5;
                // Turned about its upright axis, with a little perspective;
                // the back is drawn the right way round once it is up.
                final Matrix4 m = Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(backUp ? (v - 1) * math.pi : v * math.pi);
                return Transform(
                  alignment: Alignment.center,
                  transform: m,
                  child: backUp
                      ? back
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          // The button at the foot says the same to a screen
                          // reader; this is the hand's shortcut to it.
                          excludeFromSemantics: true,
                          onTap: tapped,
                          child: face,
                        ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _face(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // **Where this card sits in what the reader knows** (ADR-0054):
            // its own concept as a ring, and what it stands on at the reader's
            // temperature. A cold foundation under the card is visible before
            // anything says a word.
            if (standsOn.isNotEmpty) ...[
              Neighbourhood(standsOn: standsOn),
              const SizedBox(height: PaperSpace.s3),
            ],
            Text(
              standsOn.isEmpty
                  ? concept
                  : '$concept · stands on ${standsOn.length}',
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: PaperSpace.s5),
          child: Text(card.prompt, style: _question.copyWith(color: p.ink)),
        ),
        const SizedBox.shrink(),
      ],
    );
  }

  Widget _back(BuildContext context) {
    final Paper p = Paper.of(context);
    // A short answer is the drawing's large one; a sentence is read at a
    // size a sentence is read at.
    final bool short = card.answer.length <= 40;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(card.prompt, style: PaperType.small.copyWith(color: p.inkFaint)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: PaperSpace.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                card.answer,
                style: (short ? _shortAnswer : PaperType.sheet).copyWith(
                  color: p.ink,
                ),
              ),
              if (card.fromNote case final FromNote from) ...[
                const SizedBox(height: PaperSpace.s3),
                _FromNote(from: from),
              ],
            ],
          ),
        ),
        const SizedBox.shrink(),
      ],
    );
  }

  /// The question: Plex 500 at 26, as the drawing sets it. The screen's one
  /// Bricolage line is its end sentence, not this.
  static final TextStyle _question = PaperType.body.copyWith(
    fontSize: 26,
    height: 1.3,
    fontWeight: FontWeight.w500,
    fontVariations: const <FontVariation>[FontVariation('wght', 500)],
  );

  /// A short answer, on the back: Plex 600 at 34.
  static final TextStyle _shortAnswer = PaperType.body.copyWith(
    fontSize: 34,
    height: 1.14,
    letterSpacing: -0.014 * 34,
    fontWeight: FontWeight.w600,
    fontVariations: const <FontVariation>[FontVariation('wght', 600)],
  );
}

/// One side of a card: the sheet's paper, a hairline edge, and its words in a
/// scroll as tall as the card.
class _Side extends StatelessWidget {
  const _Side({required this.height, required this.child});

  final double height;
  final Widget child;

  static const double _radius = 24;
  static const EdgeInsets _pad = EdgeInsets.fromLTRB(24, 22, 24, 26);

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    // **The study fill under Pastel** (ADR-0206), as a study row on Today;
    // white with a hairline under Calm. **Never frosted**: the card is the
    // thing being read, and text on glass is the one place legibility must
    // not depend on what is behind it.
    final bool pastel = paperPastel(context);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: pastel ? p.fillStudy : p.sheet,
        borderRadius: BorderRadius.circular(_radius),
        border: pastel ? null : Border.all(color: p.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: _pad,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, height - _pad.vertical - 2),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// *From your note Ratios*, under the answer of a card the reader made from a
/// note (ADR-0117 §6).
///
/// **The second brain feeding learning, made visible from the learning side**:
/// the card was the reader's own words once, and the line says where they
/// are. It opens the note as a sheet over Review, so closing it lands on the
/// same card, still turned over. Only on the answer side, because before the
/// reveal the note's title can be the answer.
class _FromNote extends StatelessWidget {
  const _FromNote({required this.from});

  final FromNote from;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? title = from.title;
    final String said = title == null
        ? 'From a note of yours'
        : 'From your note $title';
    return PaperPress(
      label: '$said. Opens the note.',
      onTap: () => showNote(context, from.note),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: title == null
                      ? 'From a note of yours'
                      : 'From your note ',
                ),
                if (title != null)
                  TextSpan(
                    text: title,
                    style: TextStyle(color: p.ink),
                  ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PaperType.small.copyWith(color: p.inkSoft),
          ),
        ),
      ),
    );
  }
}

/// The action under the card: *Show answer* before the reveal, the four grades
/// after. Empty while a card is in flight, so nothing can be double-graded.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.revealed,
    required this.advancing,
    required this.reveal,
    required this.card,
    required this.onShow,
    required this.onGrade,
  });

  final bool revealed;
  final bool advancing;
  final Animation<double> reveal;
  final DueCard? card;
  final VoidCallback onShow;
  final ValueChanged<int> onGrade;

  @override
  Widget build(BuildContext context) {
    final DueCard? c = card;
    // Held at the grades' height while a card is in flight, so the card
    // above does not jump down and back between two cards.
    if (advancing || c == null) {
      return SizedBox(height: 64 * drawScale(context) + 10);
    }
    final double gutter = PaperSpace.gutterFor(
      MediaQuery.sizeOf(context).width,
    );
    return Padding(
      padding: EdgeInsets.only(
        left: gutter,
        right: gutter,
        top: 10,
        bottom: bottomRoom(context),
      ),
      child: revealed
          ? _GradeRow(card: c, reveal: reveal, onGrade: onGrade)
          // **The one ink object on the screen** (ADR-0054): the most-pressed
          // control in the product, at the bottom edge where the thumb is.
          : InkButton(label: 'Show answer', onTap: onShow, wide: true),
    );
  }
}

/// The grades. Four across when there is room; **2×2 once the type is large**,
/// which is the width where four columns of a word and an interval stop fitting.
/// The grade row arrives 40ms behind the answer, so the eye reads before it is
/// asked to judge.
class _GradeRow extends StatelessWidget {
  const _GradeRow({
    required this.card,
    required this.reveal,
    required this.onGrade,
  });

  final DueCard card;
  final Animation<double> reveal;
  final ValueChanged<int> onGrade;

  @override
  Widget build(BuildContext context) {
    final Animation<double> late = CurvedAnimation(
      parent: reveal,
      curve: const Interval(0.18, 1, curve: ease),
    );
    final bool stacked = drawScale(context) >= 1.3;
    final List<Widget> buttons = [
      for (final (int grade, String word) in _grades)
        _GradeButton(
          word: word,
          days: _daysFor(grade),
          onTap: () => onGrade(grade),
        ),
    ];

    final Widget row = stacked
        ? Column(
            children: [
              _rowOf([buttons[0], buttons[1]]),
              const SizedBox(height: PaperSpace.s2),
              _rowOf([buttons[2], buttons[3]]),
            ],
          )
        : _rowOf(buttons);

    return AnimatedBuilder(
      animation: late,
      builder: (BuildContext context, Widget? child) => Opacity(
        opacity: late.value,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - late.value)),
          child: child,
        ),
      ),
      child: Semantics(
        container: true,
        label: 'How well did you know it?',
        child: row,
      ),
    );
  }

  Widget _rowOf(List<Widget> children) => Row(
    children: [
      for (int i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: PaperSpace.s2),
        Expanded(child: children[i]),
      ],
    ],
  );

  /// The interval this grade would buy, from the core's own schedule for this
  /// card. Never computed here — the model already answered it four ways.
  double? _daysFor(int grade) {
    for (final GradeOutcome o in card.schedule) {
      if (o.grade == grade) return o.intervalDays;
    }
    return null;
  }
}

/// One grade: a pill like every other button, outlined and never filled -
/// **all four weigh the same**, and none is chosen for the reader.
///
/// **The corner is half the button's height at 100%, not a full round.** At
/// 200% on a small phone the word and the interval stack into a button
/// twice as tall as it is at 100%, and a full round turned the four into
/// ovals; this radius draws the same pill at 100% and a rounded block
/// above it.
class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.word,
    required this.days,
    required this.onTap,
  });

  final String word;
  final double? days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return PaperPress(
      squish: true,
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        constraints: BoxConstraints(minHeight: 64 * drawScale(context)),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          color: p.ground,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: p.rule, width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              word,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PaperType.control.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w600,
                fontVariations: const <FontVariation>[
                  FontVariation('wght', 600),
                ],
              ),
            ),
            if (days != null) ...[
              const SizedBox(height: 2),
              Text(
                humanInterval(days!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PaperType.time.copyWith(color: p.inkFaint),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The end of the queue: a small drawn deck the pen ticks, the screen's one
/// sentence, and one way back at the foot. No confetti, no count-up.
class _CloseScreen extends StatefulWidget {
  const _CloseScreen({
    required this.reviewed,
    required this.empty,
    required this.onClose,
  });

  final int reviewed;
  final bool empty;

  final VoidCallback onClose;

  @override
  State<_CloseScreen> createState() => _CloseScreenState();
}

class _CloseScreenState extends State<_CloseScreen>
    with TickerProviderStateMixin {
  /// The deck set down: 0 above and small, 1 at rest.
  late final AnimationController _land = AnimationController.unbounded(
    vsync: this,
  );

  /// The pen's stroke, 0 to 1.
  late final AnimationController _tick = AnimationController.unbounded(
    vsync: this,
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Nothing to tick when nothing was answered.
    if (widget.empty || reduced(context)) {
      _land.value = 1;
      _tick.value = widget.empty ? 0 : 1;
      return;
    }
    // The deck lands at once, and the pen ticks it as the words settle.
    springTo(_land, 1, PaperSprings.land);
    Future<void>.delayed(const Duration(milliseconds: 320), () {
      if (mounted) springTo(_tick, 1, PaperSprings.tick);
    });
  }

  @override
  void dispose() {
    _land.dispose();
    _tick.dispose();
    super.dispose();
  }

  String get _said {
    if (widget.empty) return 'Nothing is due.';
    if (widget.reviewed == 1) return 'One card done. The queue is clear.';
    return 'All ${widget.reviewed} done. The queue is clear.';
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double gutter = PaperSpace.gutterFor(width);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.sizeOf(context).height * 0.6,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!widget.empty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 26),
                        child: ExcludeSemantics(
                          child: AnimatedBuilder(
                            animation: Listenable.merge(<Listenable>[
                              _land,
                              _tick,
                            ]),
                            builder: (BuildContext context, Widget? _) {
                              final double v = _land.value;
                              return Opacity(
                                opacity: (v / 0.3).clamp(0.0, 1.0),
                                child: Transform.translate(
                                  offset: Offset(0, (1 - v) * 18),
                                  child: Transform.scale(
                                    scale: 0.84 + 0.16 * v,
                                    child: CustomPaint(
                                      size: const Size.square(96),
                                      painter: _DoneDeck(
                                        ink: p.ink,
                                        onInk: p.onInk,
                                        tick: _tick.value.clamp(0.0, 1.0),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    Semantics(
                      header: true,
                      child: Text(
                        _said,
                        style: PaperType.say(
                          context,
                          width: width,
                        ).copyWith(color: p.ink),
                      ),
                    ),
                    if (widget.empty) ...[
                      const SizedBox(height: PaperSpace.s3),
                      Text(
                        'The queue is clear. This is a good time to close '
                        'the app.',
                        style: PaperType.body.copyWith(color: p.inkSoft),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: gutter,
              right: gutter,
              top: 10,
              bottom: bottomRoom(context),
            ),
            child: InkButton(label: 'Close', onTap: widget.onClose, wide: true),
          ),
        ],
      ),
    );
  }
}

/// Two cards in ink, the top one tilted over the other, and a pen tick on it
/// drawn as far as [tick] - the drawing's finished deck, on a 96 grid.
class _DoneDeck extends CustomPainter {
  _DoneDeck({required this.ink, required this.onInk, required this.tick});

  final Color ink;
  final Color onInk;

  /// How much of the tick is drawn, 0 to 1.
  final double tick;

  late final Paint _card = Paint()..color = ink;
  late final Paint _gap = Paint()
    ..blendMode = BlendMode.clear
    ..style = PaintingStyle.stroke
    ..strokeWidth = 7;
  late final Paint _pen = Paint()
    ..color = onInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static final RRect _shape = RRect.fromRectAndRadius(
    const Rect.fromLTWH(26, 15, 44, 60),
    const Radius.circular(8),
  );

  static final Path _stroke = Path()
    ..moveTo(36.4, 45.8)
    ..cubicTo(39.6, 48.4, 42, 51.2, 44.2, 54.8)
    ..cubicTo(48.6, 46.6, 53.4, 40.4, 59.8, 34.8);

  void _turned(Canvas canvas, double degrees, void Function() draw) {
    canvas
      ..save()
      ..translate(48, 78)
      ..rotate(degrees * math.pi / 180)
      ..translate(-48, -78);
    draw();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 96, size.height / 96);
    // The card underneath, with a gap cut where the top card's edge lies
    // over it, so the two read as two even in one ink.
    canvas.saveLayer(const Rect.fromLTWH(-10, -10, 116, 116), Paint());
    _turned(
      canvas,
      -13,
      () => canvas.drawRRect(_shape.shift(const Offset(-1, 2)), _card),
    );
    _turned(canvas, 9, () => canvas.drawRRect(_shape, _gap));
    canvas.restore();
    _turned(canvas, 9, () {
      canvas.drawRRect(_shape, _card);
      if (tick > 0) {
        for (final PathMetric m in _stroke.computeMetrics()) {
          canvas.drawPath(m.extractPath(0, m.length * tick), _pen);
        }
      }
    });
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DoneDeck old) =>
      old.tick != tick || old.ink != ink || old.onInk != onInk;
}

/// The end of a run, not of the queue (ADR-0056).
///
/// **A size, not a wall.** Keeping going is the ink button and costs one tap;
/// closing is under it and costs one tap too. Nothing is said about the cards
/// left except how many there are — the run is a fact about the reader, and
/// the queue behind it is not a debt.
class _RunBreak extends StatelessWidget {
  const _RunBreak({
    required this.answered,
    required this.left,
    required this.next,
    required this.onMore,
    required this.onClose,
  });

  final int answered;
  final int left;

  /// How many the next run would be.
  final int next;

  final VoidCallback onMore;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double gutter = PaperSpace.gutterFor(width);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.sizeOf(context).height * 0.6,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'That is a run.',
                        style: PaperType.say(
                          context,
                          width: width,
                        ).copyWith(color: p.ink),
                      ),
                    ),
                    const SizedBox(height: PaperSpace.s3),
                    Text(
                      '$answered answered. $left more '
                      '${left == 1 ? "is" : "are"} due, whenever you want '
                      '${left == 1 ? "it" : "them"}.'
                      // The next run's size, when it is not all of them.
                      '${next < left ? ' Keep going for another $next.' : ''}',
                      style: PaperType.body.copyWith(color: p.inkSoft),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: gutter,
              right: gutter,
              top: 10,
              bottom: bottomRoom(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkButton(label: 'Keep going', onTap: onMore, wide: true),
                const SizedBox(height: PaperSpace.s2),
                Center(
                  child: WordButton(label: 'Close for now', onTap: onClose),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A number of days as a reader would say it. The days are the core's, four ways
/// per card; only the wording is here, and it stays short enough to sit under a
/// grade at 200% without truncating.
String humanInterval(double days) {
  if (days < 1) return '< 1 day';
  final int d = days.round();
  if (d < 14) return d == 1 ? '1 day' : '$d days';
  if (days < 60) return '${(days / 7).round()} wk';
  if (days < 365) return '${(days / 30).round()} mo';
  return '${(days / 365).round()} yr';
}
