/// One concept's sheet: the dossier behind a star and behind a row.
///
/// Opened from the Map (tap a star), from Path (tap a row) and from inside
/// itself (tap a neighbour), which is where the trail comes in — see
/// [ConceptTrail]. Each page states only what the core answers —
/// recall, last seen, what it opens up, what it is built on, which exams test
/// it — and composes no judgement of its own. The one sentence about the reader
/// it is allowed to say, the verdict, is the core's own word turned into the
/// core's own sentence, and only when that word is one of the two that are
/// actually actionable.
///
/// **`recall` and `days_since_seen` are read as nullable and null is not zero.**
/// A concept never met has nothing to have forgotten, and a `0%` beside "last
/// seen today" on something never opened is a lie the null exists to prevent.
library;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/instrument.dart';
import '../design/diagram.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'ask.dart';
import 'card.dart';
import 'note.dart';
import 'page.dart';

/// Opens [conceptId] — in the trail it was tapped from, if there is one.
///
/// **One sheet, however deep** (ADR-0088). Tapped inside a concept sheet, a
/// neighbour replaces the page in the same panel and the one it came from
/// joins the trail across the top. Tapped anywhere else — a star, a Path row, a
/// note — it opens a sheet of its own, and a trail starts there.
///
/// Until 24 Sep 2026 every tap inside a sheet opened another whole sheet on top
/// of it, so the reader walked back out the way they came in, which is right,
/// and paid for it in everything else: a scrim per level until the room was
/// four-fifths black, the edge of each panel showing above the next, no word
/// anywhere for where they were, and one tap per level to leave.
void showConcept(BuildContext context, String conceptId) {
  final _ConceptTrailState? trail = context
      .findAncestorStateOfType<_ConceptTrailState>();
  if (trail != null) {
    trail.go(conceptId);
    return;
  }
  ShellScope.of(
    context,
  ).pushSheet((BuildContext c) => ConceptTrail(start: conceptId));
}

/// One concept's two answers, as the core wrote them: `brain_concept` and
/// `brain_workings`. Null where the core refused, or where there is no core.
typedef ConceptRead =
    ({String? concept, String? workings}) Function(String conceptId);

/// The two answers from the core in scope — the reading every sheet in the app
/// does. A test hands [ConceptTrail] a literal instead.
({String? concept, String? workings}) _fromCore(
  BuildContext context,
  String conceptId,
) {
  final DateTime now = DateTime.now();
  final Brain? brain = CoreHost.maybeActOn(context)?.brain;
  return (
    concept: brain?.concept(conceptId, now),
    workings: brain?.workings(conceptId, now),
  );
}

/// A concept sheet and every concept reached from inside it: **one panel, and
/// the road back across its top.**
///
/// The trail is the whole state, and three rules keep it honest:
///
/// - **Each concept is on it once.** Reaching one already on the trail goes
///   *back* to it rather than adding it again, so the trail is always the way
///   home and never a loop the reader has to unwind.
/// - **Back steps out one concept at a time** — system back, the chevron, or a
///   name on the trail to go straight there. Only back from the first concept
///   closes the sheet.
/// - **Leaving is one act from any depth.** A tap behind the panel or a drag
///   on its handle closes the whole trail, not the top page of it.
///
/// Nothing here is recorded. Where a reader wandered is not a fact about what
/// they know, and the log keeps only those (rule 2).
class ConceptTrail extends StatefulWidget {
  const ConceptTrail({super.key, required this.start, this.view, this.read});

  /// The concept the sheet was opened on.
  final String start;

  /// The answers names are drawn from. Null reads [CoreHost.of], which is what
  /// the app does; a test passes a literal, as `NotesSheet` takes one.
  final CoreView? view;

  /// How each page is read. Null asks the core in scope over FFI.
  final ConceptRead? read;

  @override
  State<ConceptTrail> createState() => _ConceptTrailState();
}

class _ConceptTrailState extends State<ConceptTrail>
    with SingleTickerProviderStateMixin {
  /// Where the reader started, then every step since, each concept once.
  late final List<String> _trail = <String>[widget.start];

  /// The page on screen. It trails [_trail] by one transition: the trail says
  /// where the reader is going the moment they tap, this says what is drawn.
  late String _shown = widget.start;

  /// Where each page on the trail was left, so going back lands on the same
  /// line rather than at the top of a page already read.
  final Map<String, double> _left = <String, double>{};

  final ScrollController _scroll = ScrollController();

  /// 1 is the page fully here, 0 is gone. **Never a spring**: a tap has no
  /// velocity to inherit (`motion`), so both halves run on the curve.
  late final AnimationController _presence = AnimationController(
    vsync: this,
    value: 1,
  );

  /// Which way the page travels as it fades: −1 left, 1 right, 0 not at all.
  double _side = 0;

  /// Full height from the first step for the rest of the sheet's life, so the
  /// panel moves once and not on every page.
  bool _tall = false;

  /// Bumped per step, so a step overtaken by the next abandons its tail.
  int _step = 0;

  /// Kept for [dispose], where an inherited lookup is no longer allowed. Null
  /// when mounted without a shell, as a test may mount it.
  ShellScope? _shell;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shell == null) {
      _shell = context.getInheritedWidgetOfExactType<ShellScope>();
      _shell?.claimBack(back);
    }
  }

  @override
  void dispose() {
    _shell?.releaseBack(back);
    _presence.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// One step back along the trail. False from the first concept, which is the
  /// shell's cue to close the sheet.
  bool back() {
    if (_trail.length < 2) return false;
    go(_trail[_trail.length - 2]);
    return true;
  }

  /// Goes to [conceptId]: deeper if it is new, back to it if it is on the trail.
  void go(String conceptId) {
    final int at = _trail.indexOf(conceptId);
    if (at == _trail.length - 1) return;
    final bool deeper = at < 0;
    setState(() {
      if (deeper) {
        _trail.add(conceptId);
        _tall = true;
      } else {
        // A page stepped back past is finished with: reached again later, it
        // is a new visit and opens at its top.
        for (final String gone in _trail.sublist(at + 1)) {
          _left.remove(gone);
        }
        _trail.removeRange(at + 1, _trail.length);
      }
    });
    _travel(deeper ? 1 : -1);
  }

  /// The fade-through: the page on screen leaves, the scroll is put back while
  /// nothing is drawn, and the next page arrives (D.trail).
  Future<void> _travel(double direction) async {
    final int step = ++_step;
    final bool still = reduced(context);
    if (_scroll.hasClients) _left[_shown] = _scroll.offset;

    // **Leave from wherever the page is now.** A second tap mid-arrival turns
    // it round from its current place rather than starting it over, and a page
    // already under way keeps the side it is travelling to — changing it
    // mid-fade would be a jump.
    if (_presence.value == 1) _side = still ? 0 : -direction;
    try {
      await _presence
          .animateTo(0, duration: D.trailOut * _presence.value, curve: ease)
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (step != _step || !mounted) return;

    setState(() {
      _shown = _trail.last;
      _side = still ? 0 : direction;
    });
    final double to = _left[_shown] ?? 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(to.clamp(0, _scroll.position.maxScrollExtent));
    });
    _announce(_shown);

    try {
      await _presence
          .animateTo(1, duration: D.trail - D.trailOut, curve: ease)
          .orCancel;
    } on TickerCanceled {
      return;
    }
  }

  /// A page that changes in place says so. A sheet arriving is a new route and
  /// is announced by its scope; a page swapped inside one is not, and a reader
  /// on TalkBack would hear nothing happen after tapping a name.
  void _announce(String conceptId) {
    SemanticsService.sendAnnouncement(
      View.of(context),
      _names.nameOf(conceptId),
      Directionality.of(context),
    );
  }

  CoreView get _names => widget.view ?? CoreHost.of(context);

  @override
  Widget build(BuildContext context) {
    final CoreView names = _names;
    return Sheet(
      tall: _tall,
      controller: _scroll,
      // Absent at the first concept: a trail of one is not a trail, and a
      // sheet opened on a single star looks exactly as it always has.
      header: _trail.length < 2
          ? null
          : _TrailBar(
              names: <String>[for (final String id in _trail) names.nameOf(id)],
              onBack: back,
              onName: (int i) => go(_trail[i]),
            ),
      child: FadeTransition(
        opacity: _presence,
        child: AnimatedBuilder(
          animation: _presence,
          builder: (BuildContext context, Widget? page) => Transform.translate(
            offset: Offset(_side * 16 * (1 - _presence.value), 0),
            child: page,
          ),
          child: ConceptSheet(
            key: ValueKey<String>(_shown),
            conceptId: _shown,
            view: widget.view,
            read: widget.read,
          ),
        ),
      ),
    );
  }
}

/// The road back: a chevron, then every concept before this one, oldest
/// first. The page's own name is not repeated here; it is the title just below.
///
/// It scrolls sideways when the trail outgrows the width, and it opens scrolled
/// to its end, so the step back is always the name in view. **Nothing is cut
/// to fit**: an ellipsis in the middle of a trail would hide exactly the step a
/// reader is trying to find.
class _TrailBar extends StatelessWidget {
  const _TrailBar({
    required this.names,
    required this.onBack,
    required this.onName,
  });

  /// Every concept on the trail, by name, the page itself last.
  final List<String> names;

  /// One step back.
  final bool Function() onBack;

  /// Straight to the concept at this place on the trail.
  final ValueChanged<int> onName;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final int behind = names.length - 1;
    return Padding(
      // The chevron's 44pt target overhangs the margin, so the mark itself
      // lines up with the page's text below it rather than its tap area.
      padding: const EdgeInsets.only(left: M.margin - 16, right: M.margin),
      child: Row(
        children: [
          _TrailTap(
            label: 'Back to ${names[behind - 1]}',
            onTap: () => onBack(),
            child: SizedBox(
              width: M.touch - 12,
              child: Center(
                // The row's chevron, turned to face home. Drawn, not typed.
                child: Transform.flip(
                  flipX: true,
                  child: Glyph(
                    Glyphs.chevron,
                    size: 13 * k,
                    grid: 13,
                    color: p.ink,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            // Reversed so a long trail opens on its end, and held at least as
            // wide as the room so a short one still starts beside the chevron:
            // a reversed scroll on its own pushes a trail that fits against
            // the far edge, away from the mark it belongs to.
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints room) =>
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    physics: const BouncingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: room.maxWidth),
                      child: Row(
                        children: [
                          for (int i = 0; i < behind; i++) ...[
                            if (i > 0)
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 2 * k,
                                ),
                                child: Glyph(
                                  Glyphs.chevron,
                                  size: 9 * k,
                                  grid: 13,
                                  color: p.inkFaint,
                                ),
                              ),
                            _TrailTap(
                              label: 'Back to ${names[i]}',
                              onTap: () => onName(i),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6 * k,
                                ),
                                child: Text(
                                  names[i],
                                  maxLines: 1,
                                  style: Typo.sub.copyWith(
                                    // The step back reads as ink, the older road as
                                    // the softer grey it is.
                                    color: i == behind - 1 ? p.ink : p.inkSoft,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A place on the trail: 44pt tall whatever the text size, filled on
/// touch-down and released over 120ms, like every row (`apple-feel` §1).
class _TrailTap extends StatefulWidget {
  const _TrailTap({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_TrailTap> createState() => _TrailTapState();
}

class _TrailTapState extends State<_TrailTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: _down ? D.pressIn : D.pressOut,
          curve: ease,
          constraints: const BoxConstraints(minHeight: M.touch),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _down ? p.surfaceHover : const Color(0x00000000),
            borderRadius: BorderRadius.circular(R.field),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// One page of the trail: a concept's dossier. The [Sheet] around it and the
/// trail above it belong to [ConceptTrail]; this widget owns only the page.
class ConceptSheet extends StatefulWidget {
  const ConceptSheet({
    super.key,
    required this.conceptId,
    this.view,
    this.read,
  });

  /// Which concept.
  final String conceptId;

  /// See [ConceptTrail.view].
  final CoreView? view;

  /// See [ConceptTrail.read].
  final ConceptRead? read;

  @override
  State<ConceptSheet> createState() => _ConceptSheetState();
}

class _ConceptSheetState extends State<ConceptSheet> {
  ConceptView? _view;

  /// The concept explained by its neighbours.
  ///
  /// **This is what makes the sheet a door rather than a card.** Every name in
  /// it is a concept with a page of its own, so a reader can keep pushing in as
  /// far as the graph goes — and none of it is composed here, so the depth is
  /// the syllabus rather than an effect.
  WorkingsView? _workings;

  /// What the reader kept and wrote that speaks of this concept (ADR-0090).
  /// [SourcesView.none] where there is no core, and on a concept nothing names.
  SourcesView _sources = SourcesView.none;

  String? _failed;
  bool _fetched = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `brain_concept` is a synchronous FFI read, so there is no loading state to
    // draw — but it is fetched exactly once rather than on every rebuild this
    // sheet is subject to (a rotate, a brightness change), and cached.
    if (_fetched) return;
    _fetched = true;
    try {
      final ConceptRead? read = widget.read;
      final ({String? concept, String? workings}) answers = read != null
          ? read(widget.conceptId)
          : _fromCore(context, widget.conceptId);
      final String? json = answers.concept;
      if (json != null) _view = ConceptView.parse(json);
      final String? deep = answers.workings;
      if (deep != null) _workings = WorkingsView.parse(deep);
      if (widget.read == null) {
        final String? mine = CoreHost.maybeActOn(
          context,
        )?.brain?.sourcesOf(widget.conceptId);
        if (mine != null) _sources = SourcesView.parse(mine);
      }
    } on Object catch (e) {
      _failed = '$e';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView core = widget.view ?? CoreHost.of(context);
    final ConceptView? v = _view;

    if (v == null) {
      // Only reachable if the core refused the read — a real line, never a
      // spinner that never resolves.
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          _failed == null
              ? 'Nothing to show here yet.'
              : 'This concept could not be opened.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
      );
    }

    final Temperature token = heatToken(v.heat);
    final List<Widget> figures = _figures(v);
    final WorkingsView? w = _workings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Pip(token),
            const SizedBox(width: 8),
            Text(token.word, style: Typo.caption.copyWith(color: p.inkSoft)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          core.nameOf(v.concept),
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        // **What it is, before how the reader is doing at it.** A definition
        // read after a recall percentage is a percentage about a word you did
        // not know. Absent for most concepts, and the sheet closes up rather
        // than leaving a gap — ADR-0034.
        if (v.explanation != null) ...[
          const SizedBox(height: 12),
          Text(
            v.explanation!,
            style: Typo.body.copyWith(color: p.inkSoft, height: 1.55),
          ),
        ],
        // **The lesson, in the order a good teacher gives it** (ADR-0097):
        // what it is (above), then the same idea met in ordinary life, then
        // the picture, then one line to carry away. Each is absent where the
        // bundle has none, and the page closes up rather than leaving a gap.
        if (v.example != null) ...[
          const SizedBox(height: 20),
          _Aside(label: 'In daily life', text: v.example!),
        ],
        if (v.diagram != null) ...[
          const SizedBox(height: 24),
          DrawingView(drawing: v.diagram!),
        ],
        if (v.hook != null) ...[
          const SizedBox(height: 22),
          _Hook(text: v.hook!),
        ],
        // **Try it before you leave the page**: recalling it now is what makes
        // it stay, and a question answered here counts as a review like any
        // other. The syllabus's own questions, and the reader's own first.
        if (v.questions.isNotEmpty) ...[
          const SizedBox(height: 26),
          const _Label('Test yourself'),
          _TryIt(questions: v.questions, live: widget.read == null),
        ],
        if (figures.isNotEmpty) ...[
          const SizedBox(height: 20),
          Wrap(spacing: 26, runSpacing: 16, children: figures),
        ],
        if (v.verdict != null) ...[
          const SizedBox(height: 18),
          _Verdict(verdict: v.verdict!),
        ],
        // The reader's own AI on the concept in front of them — offered, never
        // taken: it spends their key only when they tap (ADR-0070). It sits
        // below the syllabus's own words on purpose, and says whose words it is.
        const SizedBox(height: 20),
        AiSaid(
          about: Asking.concept,
          subject: v.concept,
          offer: 'Explain this to me',
        ),
        // **Turning it into something to practise** (ADR-0090). The reader's
        // own question about the thing in front of them, which joins their
        // reviews ahead of anything new from the syllabus.
        Ledger(
          children: [
            AppRow(
              flat: true,
              chevron: false,
              title: 'Make a card about this',
              subtitle: v.cards > 0
                  ? 'Your own question, beside the ${v.cards} here'
                  : 'Your own question, asked in your reviews',
              onTap: () => showCardMaker(context, concept: v.concept),
            ),
          ],
        ),
        // **What of the reader's own speaks of this** - pages saved about it
        // and notes that name it. The syllabus says what the idea is; this
        // says where the reader has already met it. Absent, never empty.
        if (!_sources.isEmpty) ...[
          const SizedBox(height: 26),
          const _Label('What you kept and wrote'),
          Ledger(
            children: [
              for (final SavedSource saved in _sources.saved)
                AppRow(
                  flat: true,
                  title: saved.name,
                  subtitle: _savedLine(saved),
                  // The page itself, as every other door to a kept page
                  // opens it (ADR-0115) - not the reminder picker, which
                  // was a dead end for somebody who wanted to read it.
                  onTap: () => showKeptPage(
                    context,
                    capture: saved.capture,
                    title: saved.title,
                    url: saved.url.isEmpty ? null : saved.url,
                  ),
                ),
              for (final WrittenSource note in _sources.notes)
                AppRow(
                  flat: true,
                  title: note.name,
                  subtitle: 'Your note',
                  onTap: () => showNote(context, note.note),
                ),
            ],
          ),
        ],
        if (v.builtOn.isNotEmpty) ...[
          const SizedBox(height: 26),
          const _Label('Built on'),
          Ledger(
            children: [
              for (final BuiltOn under in v.builtOn)
                _PrereqRow(
                  prereq: under,
                  name: core.nameOf(under.concept),
                  missing: v.missing.contains(under.concept),
                ),
            ],
          ),
        ],
        // The cutaway: what this thing is made from. A root concept has none
        // and the section is absent rather than empty.
        if (w != null && w.madeOf.isNotEmpty)
          _Related(title: 'Made of', lit: w.madeOf, core: core),
        // What illustrates it.
        if (w != null && w.shownBy.isNotEmpty)
          _Related(title: 'Shown by', lit: w.shownBy, core: core),
        // **The only section a root concept has**, and the reason its page is
        // worth opening: what learning this buys you.
        if (w != null && w.leadsTo.isNotEmpty)
          _Related(title: 'Leads to', lit: w.leadsTo, core: core),
        // Other things standing on the same principles. The core sorts
        // most-recognisable first and caps the list, so the head is the good
        // part and the total says how much was left.
        if (w != null && w.samePrinciples.isNotEmpty)
          _Related(
            title: w.samePrinciplesTotal > w.samePrinciples.length
                ? 'On the same principles \u00b7 ${w.samePrinciplesTotal}'
                : 'On the same principles',
            lit: w.samePrinciples,
            core: core,
          ),
        if (v.examinedBy.isNotEmpty) ...[
          const SizedBox(height: 26),
          const _Label('Examined by'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ExaminedBy e in v.examinedBy)
                _Chip('${core.examName(e.exam)} · ${e.weight}'),
            ],
          ),
        ],
      ],
    );
  }

  /// The figures worth stating, in the order they matter. Recall and last-seen
  /// appear only once a card here has been answered — see the library header.
  List<Widget> _figures(ConceptView v) => [
    if (v.tested)
      Figure(value: '${(v.recall! * 100).round()}%', label: 'recall'),
    if (v.tested)
      Figure(value: _lastSeen(v.daysSinceSeen!), label: 'last seen'),
    if (v.unlocks > 0) Figure(value: '${v.unlocks}', label: 'unlocks'),
    if (v.cards > 0)
      Figure(value: '${v.cards}', label: v.due > 0 ? '${v.due} due' : 'cards'),
  ];

  /// A saved page's second line: what kind of thing, and where from.
  static String _savedLine(SavedSource saved) {
    final String host = Uri.tryParse(saved.url)?.host ?? '';
    final String kind = switch (saved.kind) {
      'video' => 'Saved video',
      'pdf' => 'Saved PDF',
      'screenshot' => 'Saved screenshot',
      _ => 'Saved page',
    };
    return host.isEmpty ? kind : '$kind · $host';
  }

  /// Days as a reader would say them. The number is the core's; only the word
  /// around it is composed, the same latitude the minutes on Today take.
  static String _lastSeen(int days) => switch (days) {
    0 => 'today',
    1 => '1 day',
    _ => '$days days',
  };
}

/// A daily-life example, set apart as an aside: a rule down its side, a small
/// label, and the words in ink.
class _Aside extends StatelessWidget {
  const _Aside({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Container(
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: p.rule, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Typo.caption.copyWith(color: p.inkFaint, letterSpacing: 0.6),
          ),
          const SizedBox(height: 6),
          Text(text, style: Typo.body.copyWith(color: p.ink, height: 1.5)),
        ],
      ),
    );
  }
}

/// The line to remember it by, set in the display voice so it reads as the
/// thing to carry away.
class _Hook extends StatelessWidget {
  const _Hook({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Remember it',
          style: Typo.caption.copyWith(color: p.inkFaint, letterSpacing: 0.6),
        ),
        const SizedBox(height: 6),
        Text(
          text,
          style: Typo.question(
            context,
          ).copyWith(color: p.ink, fontSize: 19, height: 1.35),
        ),
      ],
    );
  }
}

/// Questions to try on the page, each hidden until the reader has answered it
/// in their head.
///
/// **An answer here is a review** - `I knew it` is Good and `Not yet` is Again
/// - because recalling it is exactly what a review is, and a practice that did
/// not count would teach the reader to skip it. [live] is false where there is
/// no core behind the sheet (a test, the camera), and then nothing is written.
class _TryIt extends StatefulWidget {
  const _TryIt({required this.questions, required this.live});

  final List<Question> questions;
  final bool live;

  @override
  State<_TryIt> createState() => _TryItState();
}

class _TryItState extends State<_TryIt> {
  final Set<String> _shown = <String>{};
  final Map<String, bool> _graded = <String, bool>{};
  final Map<String, Stopwatch> _clocks = <String, Stopwatch>{};

  void _show(Question q) => setState(() {
    _shown.add(q.card);
    _clocks[q.card]?.stop();
  });

  void _grade(Question q, bool knew) {
    if (widget.live) {
      final Duration took =
          (_clocks[q.card]?.elapsed ?? Duration.zero) +
          const Duration(seconds: 1);
      CoreHost.actOn(context).act(
        (brain) => brain.review(
          cardId: q.card,
          grade: knew ? 3 : 1,
          took: took,
          at: DateTime.now(),
          spoken: false,
        ),
      );
    }
    setState(() => _graded[q.card] = knew);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Question q in widget.questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _question(p, q),
          ),
      ],
    );
  }

  Widget _question(Palette p, Question q) {
    _clocks.putIfAbsent(q.card, () => Stopwatch()..start());
    final bool shown = _shown.contains(q.card);
    final bool? graded = _graded[q.card];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surfaceSunk,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (q.mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'YOURS',
                  style: Typo.section.copyWith(color: p.inkFaint),
                  semanticsLabel: 'Your own question',
                ),
              ),
            Text(q.prompt, style: Typo.body.copyWith(color: p.ink)),
            const SizedBox(height: 10),
            if (!shown)
              _Tap(label: 'Show the answer', onTap: () => _show(q))
            else ...<Widget>[
              Text(
                q.answer,
                style: Typo.body.copyWith(color: p.inkSoft, height: 1.45),
              ),
              const SizedBox(height: 10),
              if (graded == null)
                Row(
                  children: <Widget>[
                    _Tap(label: 'I knew it', onTap: () => _grade(q, true)),
                    const SizedBox(width: 18),
                    _Tap(label: 'Not yet', onTap: () => _grade(q, false)),
                  ],
                )
              else
                Text(
                  graded
                      ? 'Counted. It will come back when it is about to fade.'
                      : 'Counted. It comes back soon, while it is still new.',
                  style: Typo.caption.copyWith(color: p.inkFaint),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A word that is a button: the row's own voice, with room for a thumb.
class _Tap extends StatelessWidget {
  const _Tap({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              label,
              style: weighted(Typo.body, 600).copyWith(color: p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// The core's diagnosis, worded as the core words it — and shown at all only for
/// the two verdicts a reader can act on. "Not struggling" says nothing, so the
/// sheet says nothing.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.verdict});

  final Verdict verdict;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String text = switch (verdict) {
      // The prerequisites underneath are already listed and the missing ones
      // already flagged; this says why that list is the thing to read.
      Verdict.missingFoundation =>
        'A prerequisite underneath this is missing. Going there first will do '
            'more than repeating this will.',
      Verdict.needsRepetition =>
        'The foundation is solid — this just has not stuck yet. Keep going.',
    };
    return Text(text, style: Typo.body.copyWith(color: p.inkSoft));
  }
}

/// A prerequisite row. Tappable, because the whole point of a prerequisite is
/// that it is somewhere you can go.
class _PrereqRow extends StatelessWidget {
  const _PrereqRow({
    required this.prereq,
    required this.name,
    required this.missing,
  });

  final BuiltOn prereq;
  final String name;
  final bool missing;

  @override
  Widget build(BuildContext context) {
    final Temperature token = heatToken(prereq.heat);
    return AppRow(
      flat: true,
      title: name,
      // A missing prerequisite is not cold by accident; naming it as not-ready
      // is what makes the "built on" list also the "go here first" list.
      subtitle: missing ? 'Not ready yet' : token.word,
      // No pip on a prerequisite that is not ready: the subline there is a
      // readiness, not a temperature, and a dot beside it would be colour
      // qualifying a word it does not belong to.
      temperature: missing ? null : token,
      onTap: () => showConcept(context, prereq.concept),
    );
  }
}

/// One list of neighbouring concepts, each of them a door.
///
/// Every row here opens that concept's page, which opens its neighbours, and so
/// on as far as the graph goes. **The recursion is the point** — it is how a
/// reader follows an idea rather than looking one up — and it costs nothing to
/// be honest, because each level is a real projection rather than a drawing of
/// one. It stays in one sheet however far it goes (ADR-0088).
class _Related extends StatelessWidget {
  const _Related({required this.title, required this.lit, required this.core});

  final String title;
  final List<Lit> lit;
  final CoreView core;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 26),
        _Label(title),
        Ledger(
          children: [
            for (final Lit one in lit)
              AppRow(
                flat: true,
                title: core.nameOf(one.concept),
                subtitle: heatToken(one.heat).word,
                temperature: heatToken(one.heat),
                onTap: () => showConcept(context, one.concept),
              ),
          ],
        ),
      ],
    );
  }
}

/// A light section label inside a sheet — a caption, not another headline. The
/// concept's name is the one title on this panel; a second 22pt serif under it
/// would make the sheet look like two stacked screens.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 10),
      child: Text(
        text,
        style: Typo.caption.copyWith(color: p.inkFaint, letterSpacing: 0.6),
      ),
    );
  }
}

/// A capsule. Never coloured — an exam is not a temperature.
class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: p.surfaceSunk,
        borderRadius: BorderRadius.circular(R.chip),
      ),
      child: Text(text, style: Typo.caption.copyWith(color: p.inkSoft)),
    );
  }
}
