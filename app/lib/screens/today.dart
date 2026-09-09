/// Today: what to do right now.
///
/// Built against a literal core answer (`test/fixtures/week-in.json`), so every
/// field on this screen is one the core actually sends.
///
/// **The order is the argument.** What is about to be lost comes first — never a
/// countdown, never a streak, never a forecast about the person. Then what is
/// due, then what is waiting, then what is next. A reader who opens this on a
/// day with nothing due should get a screen that says so plainly and lets them
/// close it: an app that will tell you to go away is an app you believe.
///
/// **No screen computes anything.** The headline, the minutes and the ordering
/// all arrive already worded and already sorted from the core. A screen that
/// divides words by 200 has made a second source of truth, and the extension
/// will disagree with it within a week.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../sheets/note.dart';
import '../sheets/notes.dart';
import '../sheets/speak.dart';
import '../shell/shell.dart';
import '../shell/target.dart';
import 'curious.dart' show CuriousDest, showCurious;

/// The first destination.
class Today extends StatelessWidget {
  const Today({
    super.key,
    required this.view,
    required this.onOpenMap,
    required this.onReview,
  });

  /// Everything the core currently says.
  final CoreView view;

  /// The band was tapped.
  final VoidCallback? onOpenMap;

  /// The review row was tapped.
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TodayView today = view.today;

    return CustomScrollView(
      slivers: [
        // The band is full-bleed and sits *above* the safe area, because a sky
        // that stops at the status bar is a picture in a box. Radius zero: it is
        // never a card.
        SliverToBoxAdapter(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenMap,
            child: SizedBox(
              // 84pt is a tenth of an 844pt frame, and the size decides the
              // interaction: at this height it cannot be the map, so it gets
              // **one gesture, a tap**. That deletes the focus state, the
              // hairline, the gesture capture, the scroll lock and every
              // tap-to-explore hint in one decision.
              height:
                  SkyTuning.todayBand.height +
                  MediaQuery.paddingOf(context).top,
              child: SkyView(
                nodes: view.nodes,
                tuning: SkyTuning.todayBand,
                fadeBottom: true,
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Measured(
            child: Padding(
              padding: EdgeInsets.only(
                left: M.margin,
                right: M.margin,
                top: 10,
                bottom: bottomRoom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    // Already worded by the core. Never composed here.
                    today.headline,
                    style: Typo.hero(context).copyWith(color: p.ink),
                  ),
                  const SizedBox(height: M.blockGap),
                  Census(census: today.census),
                  // **What the core noticed**, above the actions, because a
                  // suggestion means something different once you know why it
                  // is being made. Draws nothing when there is nothing true to
                  // say, which is most days.
                  _Noticed(view: view),
                  // **Why a card keeps being failed**, above the actions and
                  // for the same reason the notice is: *Review* means something
                  // different once you know that more repetitions are not the
                  // problem. This is the one thing this product can say that
                  // nothing else on the market can, and until 6 Sep 2026 the
                  // phone could not even ask for it.
                  _Diagnoses(view: view, onOpenMap: onOpenMap),
                  const SizedBox(height: M.blockGap),
                  _Actions(today: today, onReview: onReview),
                  // What is about to be lost, when an exam date exists to lose
                  // it by. Below the work, because it is a reason to do the
                  // work rather than a replacement for it.
                  _AtRisk(view: view),
                  if (_next(view).isNotEmpty) ...[
                    const SizedBox(height: M.blockGap + 6),
                    const Heading('Next'),
                    Panel(
                      children: [
                        for (int i = 0; i < _next(view).length; i++) ...[
                          if (i > 0)
                            RowRule(
                              inset: RowRule.forRow(context, hasTile: true),
                            ),
                          _NextRow(
                            concept: _next(view)[i],
                            name: view.nameOf(_next(view)[i]),
                            heat: _heatOf(view, _next(view)[i]),
                          ),
                        ],
                      ],
                    ),
                  ],
                  // **Underneath the work, not instead of it.** Curiosity sits
                  // below whatever is due, so a reader who came to study reaches
                  // it by scrolling past their own queue — and a reader who has
                  // cleared the queue finds it is what is left on the screen.
                  //
                  // It grows as the day empties without anything being animated
                  // or announced, because the rest of the screen shrinking is
                  // the whole mechanism.
                  // **Where writing lives.** The second-brain half of this
                  // product was unreachable until 6 Sep 2026 - the projection
                  // was folded on every op and nothing could ask for it. It
                  // sits under the queue rather than above it for the same
                  // reason curiosity does: somebody who came to study should
                  // reach their own writing by scrolling past their work, not
                  // instead of it.
                  const SizedBox(height: M.blockGap + 10),
                  _Desk(view: view),
                  const SizedBox(height: M.blockGap + 10),
                  _Curiosity(view: view),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A concept's temperature, if the reader has touched it.
  ///
  /// What to learn next, **minus anything the block above already named**.
  ///
  /// The diagnosis names a concept and the foundation under it. Both were then
  /// listed again in *Next*, two hundred points lower, in adjacent blocks — so
  /// one screen said "Factors and multiples" twice and "Integers" twice. It
  /// reads as a bug, and it spends the most valuable space on the screen
  /// repeating something the reader has just been told.
  ///
  /// The diagnosis wins because it is the more specific claim: it says *why*.
  /// `Next` is a plain list and can afford to move down its own queue.
  ///
  /// **Filtered here rather than in the core**, because the core does not know
  /// what else this particular screen is showing — a surface asking two
  /// questions has to reconcile the two answers itself, and no other surface
  /// draws these two lists together.
  static List<String> _next(CoreView view) {
    final Set<String> alreadySaid = <String>{
      for (final Diagnosis d in view.diagnoses)
        if (d.isMissingFoundation && d.missing.isNotEmpty) ...<String>[
          d.concept,
          ...d.missing,
        ],
    };
    if (alreadySaid.isEmpty) return view.today.nextToLearn;
    return <String>[
      for (final String concept in view.today.nextToLearn)
        if (!alreadySaid.contains(concept)) concept,
    ];
  }

  /// Absent from `nodes` means untouched, which is [Heat.unlit] — the same
  /// answer the census gives, from the same source, rather than a second guess.
  static Heat _heatOf(CoreView view, String concept) {
    for (final MapNode node in view.nodes) {
      if (node.id == concept) return node.heat;
    }
    return Heat.unlit;
  }
}

/// The way out of the day's work, and into anything at all.
///
/// Three things a reader has not met, drawn from the part of the graph no
/// syllabus claims. **Not a recommendation and not a nudge**: they are simply
/// what is there, and the row above them says so. Nothing here is scheduled,
/// counted, or held against anybody.
/// Your own writing, and the way into it.
///
/// Draws even with nothing written, as one row that is a verb. **That is not a
/// nag** — it is a place, stated once, in a section somebody has to scroll to.
/// Nothing counts up, nothing is due, and it says the same thing on the day
/// after a long silence as it does on the day after an evening of writing.
class _Desk extends StatelessWidget {
  const _Desk({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<NoteRow> recent = view.notes.take(2).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Notes'),
        if (recent.isEmpty) ...[
          Text(
            'Anything you write stays on the phone, in your own log.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
          const SizedBox(height: 10),
        ],
        Panel(
          children: [
            for (final NoteRow note in recent) ...[
              AppRow(
                title: note.name,
                subtitle: note.isBlank
                    ? 'Empty'
                    : '${note.words} ${note.words == 1 ? "word" : "words"}',
                leading: Tile(spec: Glyphs.note, color: p.of(Temperature.seen)),
                onTap: () => showNote(context, note.id),
              ),
              RowRule(inset: RowRule.forRow(context, hasTile: true)),
            ],
            AppRow(
              title: view.notes.isEmpty ? 'Write something' : 'All notes',
              subtitle: _about(view),
              leading: recent.isEmpty
                  ? Tile(spec: Glyphs.note, color: p.of(Temperature.encoded))
                  : null,
              onTap: () => showNotes(context),
            ),
            RowRule(inset: RowRule.forRow(context, hasTile: true)),
            // **The one thing a phone can do that a browser cannot.** Typing on
            // a phone is bad enough to lose a thought on the way to the
            // keyboard, and a thought spoken lands in the syllabus before the
            // sentence is finished. See `sheets/speak.dart`.
            AppRow(
              title: 'Say it instead',
              subtitle: 'Held on the phone · nothing kept until you say so',
              leading: Tile(spec: Glyphs.voice, color: p.of(Temperature.seen)),
              onTap: () => showSpeak(context),
            ),
          ],
        ),
      ],
    );
  }

  /// Counts, never a percentage — and the unwritten names are named as an
  /// opportunity rather than as a debt: they are notes the reader already
  /// decided should exist, by linking to them.
  static String _about(CoreView view) {
    if (view.notes.isEmpty) return 'A blank page';
    final int written = view.notes.length;
    final String kept = '$written ${written == 1 ? "note" : "notes"}';
    if (view.wanted.isEmpty) return kept;
    return '$kept · ${view.wanted.length} linked to, not written';
  }
}

class _Curiosity extends StatelessWidget {
  const _Curiosity({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Set<String> met = {for (final MapNode n in view.nodes) n.id};

    // Stable rather than random: a list that reshuffles on every rebuild makes
    // the screen feel like it is fidgeting, and a reader who half-remembers
    // seeing something should be able to find it again.
    final List<MapEntry<String, String>> unmet =
        view.titles.entries
            .where(
              (MapEntry<String, String> e) =>
                  e.key.startsWith('world/') && !met.contains(e.key),
            )
            .toList()
          ..sort(
            (MapEntry<String, String> a, MapEntry<String, String> b) =>
                a.key.compareTo(b.key),
          );
    if (unmet.isEmpty) return const SizedBox.shrink();

    final List<MapEntry<String, String>> few = unmet.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('While you are here'),
        Text(
          'Nothing below is on your path.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        const SizedBox(height: 10),
        Panel(
          children: [
            for (int i = 0; i < few.length; i++) ...[
              if (i > 0) RowRule(inset: RowRule.forRow(context, hasTile: true)),
              AppRow(
                title: few[i].value,
                leading: Tile(spec: Glyphs.map, color: p.of(Temperature.unlit)),
                onTap: () => showCurious(context, few[i].key, few[i].value),
              ),
            ],
            RowRule(inset: RowRule.forRow(context, hasTile: false)),
            AppRow(
              title: 'How things work',
              subtitle: unmet.length == 1 ? '1 more' : '${unmet.length} more',
              onTap: () =>
                  ShellScope.of(context).pushSheet(CuriousDest.builder),
            ),
          ],
        ),
      ],
    );
  }
}

/// The whole sky, counted.
///
/// A single bar segmented by temperature, with the words underneath. **The words
/// are not optional** (I-35): teal and amber four points across on a phone in
/// daylight may be the same dot twice, and eight percent of men would then be
/// reading a bar with no key.
///
/// The bar re-flexes when the counts change; it never counts up. A number that
/// is a claim about a person may cross-fade, but a rolling odometer turns a fact
/// into a slot machine.
class Census extends StatelessWidget {
  const Census({super.key, required this.census});

  /// Temperature to how many concepts sit at it.
  final Map<Heat, int> census;

  /// The order the sequence runs in, which is not the enum's order: unlit is the
  /// ground everything starts from, and cooling is the one that has fallen back.
  static const List<Heat> order = [
    Heat.mastered,
    Heat.encoded,
    Heat.seen,
    Heat.cooling,
    Heat.unlit,
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<Heat> present = order
        .where((Heat h) => (census[h] ?? 0) > 0)
        .toList(growable: false);
    if (present.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(M.censusBar / 2),
          child: SizedBox(
            height: M.censusBar,
            child: Row(
              children: [
                for (final Heat h in present)
                  Expanded(
                    flex: census[h] ?? 0,
                    child: ColoredBox(color: p.of(_token(h))),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final Heat h in present)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Optically centred on the label's cap height rather than on
                  // its line box, which is what stops the pip from floating
                  // above the word at 200%.
                  Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: Pip(_token(h)),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${census[h]} ${_token(h).word.toLowerCase()}',
                    style: Typo.caption.copyWith(color: p.inkSoft),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  static Temperature _token(Heat h) => switch (h) {
    Heat.unlit => Temperature.unlit,
    Heat.seen => Temperature.seen,
    Heat.encoded => Temperature.encoded,
    Heat.mastered => Temperature.mastered,
    Heat.cooling => Temperature.cooling,
  };
}

class _Actions extends StatelessWidget {
  const _Actions({required this.today, required this.onReview});

  final TodayView today;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    final List<Widget> rows = [];

    if (today.dueCards > 0) {
      rows.add(
        AppRow(
          // "Review", not the count again. The headline above already says how
          // many are due, in the core's own words, and a row repeating it makes
          // the screen look like it is padding.  A row is a verb; the headline
          // is the finding.
          title: 'Review',
          subtitle:
              'about ${today.dueMinutes} ${today.dueMinutes == 1 ? "minute" : "minutes"}',
          leading: Tile(spec: Glyphs.review, color: p.of(Temperature.encoded)),
          onTap: onReview,
        ),
      );
    }

    // **The library is a row on Today when the inbox has contents, and lives in
    // You when it does not.** An inbox tab with a zero on it is a chore you were
    // given rather than a place you wanted to go.
    if (today.inboxCount > 0) {
      if (rows.isNotEmpty) {
        rows.add(RowRule(inset: RowRule.forRow(context, hasTile: true)));
      }
      rows.add(
        AppRow(
          title: '${today.inboxCount} to read',
          subtitle: 'about ${today.inboxMinutes} minutes',
          leading: Tile(spec: Glyphs.inbox, color: p.of(Temperature.seen)),
          onTap: () {},
        ),
      );
    }

    // A finished sentence, not a hedge, and deliberately terminal: there is no
    // action under it and none is invented. Filling an empty queue with busywork
    // is what spends the credibility every honest sentence depends on.
    if (rows.isEmpty) {
      return Text(
        'Nothing is due, and nothing is slipping.',
        style: Typo.body.copyWith(color: p.inkSoft),
      );
    }

    return Panel(children: rows);
  }
}

class _NextRow extends StatelessWidget {
  const _NextRow({
    required this.concept,
    required this.name,
    required this.heat,
  });

  final String concept;
  final String name;
  final Heat heat;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Temperature token = Census._token(heat);
    return AppRow(
      // From the core's lexicon. Never derived from the id (ADR-0026).
      title: name,
      // The word travels with the colour, from the one place that draws each.
      subtitle: token.word,
      leading: Tile(spec: Glyphs.map, color: p.of(token)),
      onTap: () => showConcept(context, concept),
    );
  }
}

/// What the companion noticed, in the core's own words.
///
/// **Nothing here is composed on this side.** `brain_check_in` returns the
/// sentence already written, because three surfaces have to agree about what is
/// worth noticing and how it is worded — a surface that assembles its own
/// sentence is one that will eventually tell somebody something the evidence
/// does not support (ADR-0015).
///
/// It draws nothing most days, and that is the design rather than a gap. The
/// core speaks when it has something a stranger could not have said: that this
/// concept keeps coming back right *and slowly*, that the library is growing
/// while the reader is not, that they are back after a stretch away. Each one
/// is a claim it can prove from the log.
///
/// ## Why this latches, and why it writes an op
///
/// A notice is heard once, ever. The core enforces that from the log — but only
/// if somebody tells it, and `NoticeShown` is how. **A screen that draws `said`
/// without recording `notice` gets the same sentence every morning for ever**,
/// which is how a remark becomes nagging.
///
/// Recording it immediately creates the opposite problem: the write triggers a
/// re-read, the next check-in correctly has nothing left to say, and the
/// sentence the reader was halfway through vanishes under them. So the text is
/// **latched in state** the first time it arrives and kept for as long as this
/// screen lives. One notice per sitting, which is the same rule the ladder
/// keeps for arrivals — two in one sitting reads as a tutorial.
class _Noticed extends StatefulWidget {
  const _Noticed({required this.view});

  final CoreView view;

  @override
  State<_Noticed> createState() => _NoticedState();
}

class _NoticedState extends State<_Noticed> {
  /// The sentence being shown, held against the re-read that this widget's own
  /// op causes.
  String? _said;

  /// Whether the op has been written, so a rebuild cannot write it twice.
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _latch();
  }

  @override
  void didUpdateWidget(_Noticed old) {
    super.didUpdateWidget(old);
    _latch();
  }

  void _latch() {
    if (_said != null) return;
    final CheckIn? check = widget.view.checkIn;
    final String? said = check?.said;
    if (said == null || said.isEmpty) return;
    _said = said;

    final String? notice = check?.notice;
    // A notice with no id cannot be recorded as heard, so it is shown and left
    // alone rather than dropped — the sentence is still true.
    if (notice == null || notice.isEmpty || _recorded) return;
    _recorded = true;
    // **After the frame.** Writing an op re-reads the core and calls setState on
    // the host, and doing that during a build is the setState-during-build
    // error rather than a subtle bug.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      CoreHost.maybeActOn(
        context,
      )?.act((brain) => brain.noticeShown(notice, DateTime.now()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? said = _said;
    if (said == null) return const SizedBox.shrink();
    final Palette p = Skin.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Text(
        said,
        // The reading voice, not the display one. A notice is a remark, and
        // setting it in the hero face would make every observation an
        // announcement.
        style: Typo.body.copyWith(color: p.inkSoft, height: 1.5),
      ),
    );
  }
}

/// What is already held and about to be lost.
///
/// **The honest form of urgency, and the reason there is no countdown on this
/// screen.** The number is hours already paid for, it falls when the reader
/// studies, and it says nothing at all when no exam date has been set — a
/// horizon nobody named is not a horizon.
///
/// A countdown, by contrast, grows more frightening every morning whether or
/// not anything about the reader changed, which is a streak wearing a different
/// hat. The days remaining are here as a quiet label and never as the headline.
class _AtRisk extends StatelessWidget {
  const _AtRisk({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Outlook? o = view.outlook;
    if (o == null || !o.hasDate || o.atRisk <= 0) {
      return const SizedBox.shrink();
    }
    final Palette p = Skin.of(context);
    final int days = o.daysLeft.round();

    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${o.atRisk} things you know will have faded',
            style: Typo.body.copyWith(color: p.ink),
          ),
          const SizedBox(height: 2),
          Text(
            // The date, quietly, as context for the number above rather than as
            // a number of its own.
            days > 0 ? 'by the exam, $days days out' : 'by exam day',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ),
    );
  }
}

/// The core's explanation for what keeps going wrong.
///
/// ## What it may say
///
/// Only [Diagnosis.isMissingFoundation]. The other two verdicts are real and
/// are deliberately silent here: *needs repetition* is what the review queue is
/// already for, and saying it out loud is the app telling somebody they are bad
/// at something it has no plan to help with. A missing foundation is different
/// in kind — it names a specific thing to go and learn, and there is a screen
/// to send them to.
///
/// **Absent, not empty.** Most days nothing is being failed enough times to
/// explain, and a heading with nothing under it is a hole advertised.
class _Diagnoses extends StatelessWidget {
  const _Diagnoses({required this.view, required this.onOpenMap});

  final CoreView view;

  /// Whether the map exists to be sent to. Null before it arrives, and then a
  /// missing foundation opens its sheet instead — an affordance that goes
  /// nowhere is worse than none.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final List<Diagnosis> found = <Diagnosis>[
      for (final Diagnosis d in view.diagnoses)
        if (d.isMissingFoundation && d.missing.isNotEmpty) d,
    ];
    if (found.isEmpty) return const SizedBox.shrink();

    final Palette p = Skin.of(context);
    // **One at a time.** Somebody failing four cards for four different reasons
    // does not need a report, they need somewhere to start. The core orders
    // these, so this takes the first rather than choosing for itself.
    final Diagnosis worst = found.first;

    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The finding, stated. Composed here only because the companion has
          // no notice for it yet — every *name* in it is the core's, and the
          // shape is fixed so it cannot drift into a judgement about the
          // person. When `Companion` grows a notice for this, it moves there
          // and this reads `said` like everything else.
          Text(
            'You keep missing ${view.nameOf(worst.concept)}.',
            style: Typo.title(context).copyWith(color: p.ink),
          ),
          const SizedBox(height: 4),
          Text(
            worst.missing.length == 1
                ? 'It stands on something you have not learned yet.'
                : 'It stands on ${worst.missing.length} things you have not '
                      'learned yet.',
            style: Typo.body.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 10),
          Panel(
            children: <Widget>[
              for (int i = 0; i < worst.missing.length; i++) ...<Widget>[
                if (i > 0)
                  RowRule(inset: RowRule.forRow(context, hasTile: true)),
                _MissingRow(
                  concept: worst.missing[i],
                  name: view.nameOf(worst.missing[i]),
                  heat: Today._heatOf(view, worst.missing[i]),
                  onOpenMap: onOpenMap,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// One prerequisite the reader does not hold.
///
/// Tapping it **puts it in front of them on the map**, traced to everything it
/// opens up — which answers the question a person actually has here: *is this
/// worth going back for*. Where the map has not arrived yet it opens the
/// concept's own sheet, which says the same thing in a list.
class _MissingRow extends StatelessWidget {
  const _MissingRow({
    required this.concept,
    required this.name,
    required this.heat,
    required this.onOpenMap,
  });

  final String concept;
  final String name;
  final Heat heat;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Temperature t = heatToken(heat);
    final VoidCallback? go = onOpenMap;
    return AppRow(
      title: name,
      subtitle: go == null ? t.word : '${t.word} · show on the map',
      leading: Tile(spec: Glyphs.path, color: p.of(t)),
      onTap: () {
        if (go == null) {
          showConcept(context, concept);
          return;
        }
        MapTarget.aim(context, concept);
        go();
      },
    );
  }
}
