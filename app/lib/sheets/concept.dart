/// One concept's sheet: the dossier behind a star and behind a row.
///
/// Opened from the Map (tap a star), from Path (tap a row) and from another
/// concept sheet (tap a prerequisite). It states only what the core answers —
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

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'ask.dart';

/// Opens the sheet for [conceptId].
///
/// A prerequisite tapped inside a sheet opens **on top** rather than replacing
/// it, so a reader who followed a chain of foundations walks back out of it the
/// way they came in.
void showConcept(BuildContext context, String conceptId) {
  showSheet(context, (BuildContext c) => ConceptSheet(conceptId: conceptId));
}

/// The content of a concept sheet. The [Sheet] chrome around it is added by
/// [showConcept]; this widget owns only what is inside the panel.
class ConceptSheet extends StatefulWidget {
  const ConceptSheet({super.key, required this.conceptId});

  /// Which concept.
  final String conceptId;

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
      final DateTime now = DateTime.now();
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      final String? json = brain?.concept(widget.conceptId, now);
      if (json != null) _view = ConceptView.parse(json);
      final String? deep = brain?.workings(widget.conceptId, now);
      if (deep != null) _workings = WorkingsView.parse(deep);
    } on Object catch (e) {
      _failed = '$e';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView core = CoreHost.of(context);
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
          _Related(title: 'Made of', lit: w.madeOf),
        // What illustrates it.
        if (w != null && w.shownBy.isNotEmpty)
          _Related(title: 'Shown by', lit: w.shownBy),
        // **The only section a root concept has**, and the reason its page is
        // worth opening: what learning this buys you.
        if (w != null && w.leadsTo.isNotEmpty)
          _Related(title: 'Leads to', lit: w.leadsTo),
        // Other things standing on the same principles. The core sorts
        // most-recognisable first and caps the list, so the head is the good
        // part and the total says how much was left.
        if (w != null && w.samePrinciples.isNotEmpty)
          _Related(
            title: w.samePrinciplesTotal > w.samePrinciples.length
                ? 'On the same principles \u00b7 ${w.samePrinciplesTotal}'
                : 'On the same principles',
            lit: w.samePrinciples,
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

  /// Days as a reader would say them. The number is the core's; only the word
  /// around it is composed, the same latitude the minutes on Today take.
  static String _lastSeen(int days) => switch (days) {
    0 => 'today',
    1 => '1 day',
    _ => '$days days',
  };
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
/// Every row here opens that concept's own sheet, which opens its neighbours,
/// and so on as far as the graph goes. **The recursion is the point** — it is
/// how a reader follows an idea rather than looking one up — and it costs
/// nothing to be honest, because each level is a real projection rather than a
/// drawing of one.
class _Related extends StatelessWidget {
  const _Related({required this.title, required this.lit});

  final String title;
  final List<Lit> lit;

  @override
  Widget build(BuildContext context) {
    final CoreView core = CoreHost.of(context);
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
