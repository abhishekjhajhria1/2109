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
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/territory.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/paper/kit.dart' show PaperGround;
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';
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

  /// The sky the close screen rises, injected for the camera. Null in the app,
  /// where it is read from the host **in `build`** so the stars that rise are
  /// the ones this session's grades just moved.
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

  /// The card advancing: the graded one to −100%, the next in from +40%.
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
              nodes: _sky(context),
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
                  _TopBar(
                    index: _index,
                    total: _cards.length,
                    onClose: _putDown,
                  ),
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
      final Palette p = Skin.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(M.margin),
          child: Text(
            'The queue could not be opened.',
            style: Typo.body.copyWith(color: p.inkSoft),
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
                  Transform.translate(
                    // In from +40%, arriving as the other leaves.
                    offset: Offset(0.4 * (1 - t) * w, 0),
                    child: _Card(
                      card: incoming,
                      answer: kAlwaysDismissedAnimation,
                      concept: _conceptName(incoming),
                      standsOn: _standsOn(incoming),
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

  /// The stars the close screen rises: every concept this reader has touched, as
  /// the core sees them **after** this session's grades.
  ///
  /// Read here in `build` rather than cached at fetch time. Caching it would
  /// make the sky that rises the one from before the reviews — a surface
  /// holding its own opinion, and wrong in exactly the quiet way that is hard
  /// to notice.
  List<MapNode> _sky(BuildContext context) =>
      widget.previewNodes ?? CoreHost.of(context).sky;
}

/// A close button, one tick per card, and where you are in them.
///
/// **Counted, not a bar** (ADR-0054). A grey line said how far along a queue
/// was as a proportion; ticks say it as cards, which is what the reader is
/// actually getting through, and the current one stands taller. It is still
/// orientation and not a countdown — it describes a queue the reader chose to
/// open, and nothing about it grows more urgent by itself.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.index,
    required this.total,
    required this.onClose,
  });

  /// The card being asked, from zero.
  final int index;

  /// How many the session opened with.
  final int total;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final int shown = total == 0 ? 0 : (index + 1).clamp(1, total);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, M.margin, 2),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Glyph(Glyphs.close, size: 18, color: p.inkSoft),
            ),
          ),
          Expanded(
            child: Semantics(
              label: 'Card $shown of $total',
              excludeSemantics: true,
              child: SizedBox(
                height: 12,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _QueueTicks(index: index, total: total, palette: p),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ExcludeSemantics(
            child: Text(
              '${padded(shown)}/${padded(total)}',
              style: Typo.instrument.copyWith(color: p.inkFaint),
            ),
          ),
        ],
      ),
    );
  }
}

/// The ticks: answered in soft ink, the current one taller in ink, the rest in
/// the rule colour. Ink throughout, because progress through a queue is not a
/// claim about what is known.
class _QueueTicks extends CustomPainter {
  _QueueTicks({
    required this.index,
    required this.total,
    required this.palette,
  });

  final int index;
  final int total;
  final Palette palette;

  late final Paint _done = Paint()
    ..color = palette.inkSoft
    ..strokeWidth = 2;
  late final Paint _now = Paint()
    ..color = palette.ink
    ..strokeWidth = 2;
  late final Paint _ahead = Paint()
    ..color = palette.rule
    ..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0 || size.width <= 0) return;
    final double step = size.width / total;
    final double mid = size.height / 2;

    // Past the pitch at which two ticks blur into one, a long queue is a line
    // lit as far as it has been answered, with the current card still marked.
    if (step < Ticks.pitch) {
      canvas.drawLine(Offset(0, mid), Offset(size.width, mid), _ahead);
      canvas.drawLine(Offset(0, mid), Offset(step * index, mid), _done);
      final double x = step * (index + 0.5);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _now);
      return;
    }

    for (int i = 0; i < total; i++) {
      final double x = step * (i + 0.5);
      if (i == index) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), _now);
      } else {
        canvas.drawLine(
          Offset(x, mid - 3),
          Offset(x, mid + 3),
          i < index ? _done : _ahead,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QueueTicks old) =>
      old.index != index || old.total != total || old.palette != palette;
}

/// One card's face: the topic, the question in the voice, and the answer once
/// it is revealed. Scrolls, because a long question at 200% is the content and
/// must not be clipped.
class _Card extends StatelessWidget {
  const _Card({
    required this.card,
    required this.answer,
    required this.concept,
    required this.standsOn,
  });

  final DueCard card;

  /// Drives the answer's arrival, 0..1. A constant animation for the frozen
  /// outgoing card, the live controller for the current one.
  final Animation<double> answer;

  final String concept;

  /// What the concept stands on, with the reader's temperature for each.
  final List<(String, Heat)> standsOn;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // The answer leads the reveal; it is fully in before the grades begin.
    final Animation<double> body = CurvedAnimation(
      parent: answer,
      curve: const Interval(0, 0.82, curve: ease),
    );
    // **Anchored to one line, not centred** (ADR-0058, after ADR-0042).
    //
    // Pinned to the very top, better than half the screen was empty between a
    // short card and the grades. Centred fixed that and cost something subtler:
    // every card started at a different height, so the eye hunted for each new
    // question. Now every card begins at the same line, a sixth of the way
    // down, and the answer grows into the space below it — the rhythm of a
    // deck of cards rather than of a slideshow. A long card still scrolls from
    // the top because the column simply outgrows the minimum.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints room) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(M.margin, 18, M.margin, 18),
        child: ConstrainedBox(
          // Less the padding above, or the box is taller than the viewport by
          // exactly that much and every card scrolls by 36pt for no reason.
          constraints: BoxConstraints(minHeight: room.maxHeight - 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: room.maxHeight / 6),
              // **Where this card sits in what the reader knows** (ADR-0054):
              // its own concept as a ring — until it is answered its
              // temperature is the question — and what it stands on at theirs.
              // A cold foundation under the card is visible before anything
              // says a word, which is the diagnosis drawn rather than written.
              if (standsOn.isNotEmpty) ...[
                Neighbourhood(standsOn: standsOn),
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(concept, style: Typo.caption.copyWith(color: p.inkSoft)),
                  if (standsOn.isNotEmpty)
                    Text(
                      '· stands on ${standsOn.length}',
                      style: Typo.instrument.copyWith(color: p.inkFaint),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                card.prompt,
                style: Typo.question(context).copyWith(color: p.ink),
              ),
              // The answer **grows** rather than appearing, which is what lets
              // the block stay centred without the question jumping upward the
              // instant it is revealed. `heightFactor` makes the column's
              // height follow the reveal, so the settle is the same 180ms
              // curve as the fade and reads as the card opening.
              AnimatedBuilder(
                animation: body,
                builder: (BuildContext context, Widget? child) {
                  if (body.value == 0) return const SizedBox.shrink();
                  return ClipRect(
                    child: Align(
                      alignment: Alignment.topLeft,
                      heightFactor: body.value,
                      child: Opacity(opacity: body.value, child: child),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    Container(height: M.hair, color: p.rule),
                    const SizedBox(height: 20),
                    Text(card.answer, style: Typo.body.copyWith(color: p.ink)),
                    if (card.fromNote case final FromNote from) ...[
                      const SizedBox(height: 14),
                      _FromNote(from: from),
                    ],
                  ],
                ),
              ),
            ],
          ),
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
    final Palette p = Skin.of(context);
    final String? title = from.title;
    final String said = title == null
        ? 'From a note of yours'
        : 'From your note $title';
    return Semantics(
      button: true,
      label: '$said. Opens the note.',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => showNote(context, from.note),
        builder: (BuildContext context, bool down, Duration follow) => Pressed(
          down: down,
          follow: follow,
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
                style: Typo.caption.copyWith(color: p.inkSoft),
              ),
            ),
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
    if (advancing || c == null) {
      return const SizedBox(height: 0);
    }
    return Padding(
      padding: EdgeInsets.only(
        left: M.margin,
        right: M.margin,
        top: 6,
        bottom: bottomRoom(context),
      ),
      child: revealed
          ? _GradeRow(card: c, reveal: reveal, onGrade: onGrade)
          : _ShowAnswer(onTap: onShow),
    );
  }
}

class _ShowAnswer extends StatelessWidget {
  const _ShowAnswer({required this.onTap});

  final VoidCallback onTap;

  /// **The one filled object on the screen** (ADR-0054): the most-pressed
  /// control in the product, in ink, at the bottom edge where the thumb is.
  @override
  Widget build(BuildContext context) =>
      Capsule(label: 'Show answer', onTap: onTap);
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
    // Geist sets a little wider than Plex did (ADR-0159), so the row stacks
    // a step sooner and Again keeps its margin in its tile.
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
              const SizedBox(height: 10),
              _rowOf([buttons[2], buttons[3]]),
            ],
          )
        : _rowOf(buttons);

    return AnimatedBuilder(
      animation: late,
      builder: (BuildContext context, Widget? child) =>
          Opacity(opacity: late.value, child: child),
      child: row,
    );
  }

  Widget _rowOf(List<Widget> children) => Row(
    children: [
      for (int i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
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
    final Palette p = Skin.of(context);
    return _Pressable(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        constraints: BoxConstraints(minHeight: M.touch * drawScale(context)),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        // Outlined, not filled. The capsule that revealed the answer was the
        // one filled object on this screen, and four filled grades would be
        // four objects competing to be pressed where the choice is the point.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(R.button),
          border: Border.all(color: p.rule),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              word,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Typo.row.copyWith(color: p.ink),
            ),
            if (days != null) ...[
              const SizedBox(height: 3),
              Text(
                humanInterval(days!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Typo.caption.copyWith(color: p.inkFaint),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A press that fills instantly and releases over 120ms — the app's one press
/// feel, borrowed from [AppRow] for the surfaces a card session is built from.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedOpacity(
        duration: _down ? D.pressIn : D.pressOut,
        curve: ease,
        opacity: _down ? 0.6 : 1,
        child: widget.child,
      ),
    );
  }
}

/// The end of the queue: the sky, and a plain terminal line. No confetti, no
/// count-up — the reward for finishing is seeing your own sky, calm.
class _CloseScreen extends StatefulWidget {
  const _CloseScreen({
    required this.reviewed,
    required this.empty,
    required this.nodes,
    required this.onClose,
  });

  final int reviewed;
  final bool empty;

  /// The sky, resolved by the session rather than read here. Every core read in
  /// this screen is in one place, which is what lets the camera stand in for
  /// the core at all.
  final List<MapNode> nodes;

  final VoidCallback onClose;

  @override
  State<_CloseScreen> createState() => _CloseScreenState();
}

class _CloseScreenState extends State<_CloseScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: D.sessionClose,
  );

  @override
  void initState() {
    super.initState();
    _in.forward();
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool still = reduced(context);

    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!widget.empty)
                  Positioned.fill(
                    // The sky rises into view over ~700ms — the moved stars, lit.
                    child: FadeTransition(
                      opacity: still ? kAlwaysCompleteAnimation : _in,
                      child: SkyView(
                        nodes: widget.nodes,
                        tuning: SkyTuning.sessionClose,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(M.margin),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.empty ? 'Nothing is due.' : 'Done.',
                        style: Typo.hero(context).copyWith(color: p.ink),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.empty
                            ? 'The queue is clear. This is a good time to close the app.'
                            : 'The queue is clear.',
                        textAlign: TextAlign.center,
                        style: Typo.body.copyWith(color: p.inkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: M.margin,
              right: M.margin,
              bottom: bottomRoom(context),
            ),
            child: Capsule(label: 'Close', onTap: widget.onClose),
          ),
        ],
      ),
    );
  }
}

/// The end of a run, not of the queue (ADR-0056).
///
/// **A size, not a wall.** Keeping going is the capsule and costs one tap;
/// closing is beside it and costs one tap too. Nothing is said about the cards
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
    final Palette p = Skin.of(context);
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(M.margin),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'That is a run.',
                      textAlign: TextAlign.center,
                      style: Typo.hero(context).copyWith(color: p.ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$answered answered. $left more '
                      '${left == 1 ? "is" : "are"} due, whenever you want '
                      '${left == 1 ? "it" : "them"}.',
                      textAlign: TextAlign.center,
                      style: Typo.body.copyWith(color: p.inkSoft),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: M.margin,
              right: M.margin,
              bottom: bottomRoom(context),
            ),
            child: Column(
              children: [
                Capsule(
                  label: 'Keep going',
                  detail: 'Another $next',
                  onTap: onMore,
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: M.touch),
                    alignment: Alignment.center,
                    child: Text(
                      'Close for now',
                      style: Typo.row.copyWith(color: p.inkSoft),
                    ),
                  ),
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
