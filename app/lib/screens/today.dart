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
///
/// ## The instrument pass (ADR-0054)
///
/// The screen opens on **the reader's own sky**, the top of the frame rather
/// than an 84pt strip, and the census stands on its horizon as a ruler — one
/// tick per concept, lit ones in their temperature. After a review the new
/// ticks rise out of that horizon, which is the only animation here and the
/// only one that means anything.
///
/// Under it, rows are type between hairlines rather than filled panels of tiles
/// and chevrons, and **exactly one thing on the screen is filled**: the ink
/// capsule at thumb height, which is whatever the reader came to do. The
/// separate "N things will have faded" row became the fade line, which says the
/// same fact as a picture of it. Writing moved to You, where somebody looks for
/// a thing they know they have.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/practice_clock.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/atmosphere.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../sheets/focus.dart';
import '../sheets/look_back.dart';
import '../sheets/week.dart';
import '../sheets/note.dart' show showNote;
import '../sheets/page.dart' show showKeptPage;
import '../sheets/settings.dart' show SettingsGroup, showSettings;
import '../sheets/ward.dart' show kindSaid;
import '../sheets/shelf_note.dart';
import '../sheets/remind.dart';
import '../sheets/tasks.dart';
import '../shell/shell.dart';
import '../sheets/practice.dart' show showSkill;
import '../shell/target.dart';
import 'curious.dart' show CuriousDest, showCurious;
import 'desk.dart' show openDesk;
import '../sheets/life.dart' show Act, showLife;
import 'add_row.dart';
import 'needs_you.dart';
import 'ahead.dart';
import 'first_steps.dart';
import 'today_life.dart';

/// The first destination.
class Today extends StatelessWidget {
  const Today({
    super.key,
    required this.view,
    required this.onOpenMap,
    required this.onReview,
    this.onAsk,
    this.now,
  });

  /// Everything the core currently says.
  final CoreView view;

  /// The sky was tapped.
  final VoidCallback? onOpenMap;

  /// The capsule was pressed.
  final VoidCallback onReview;

  /// Opens Ask (ADR-0156): the box at the foot of the screen. Null draws no
  /// box, as in a test that does not ask for it.
  final VoidCallback? onAsk;

  /// The day the eyebrow names. Null in the app, where it is today; the camera
  /// fixes it, because a photograph that changes every morning is a golden that
  /// fails every morning.
  final DateTime? now;

  @override
  Widget build(BuildContext context) =>
      // **The clock keeps the screen true while it is open** (ADR-0158):
      // what is on now, how far through it is, how long until the next.
      // The camera fixes the clock; the app reads it every half minute.
      _Clock(fixed: now, builder: _page);

  Widget _page(BuildContext context, ValueListenable<DateTime> clock) {
    final TodayView today = view.today;
    final List<String> next = _next(view);
    final bool due = today.dueCards > 0;

    // The foot floats over the end of the list, so the list has to scroll far
    // enough for its last row to come clear of it. **Always**, now: the capture
    // key is there on every kind of day, including one with nothing due.
    //
    // **Asked, not assumed.** This was `52 * drawScale + 40` — one object tall,
    // which was true for as long as the foot was always a row. The moment it
    // could stack it stopped being true, and a list that reserves one row while
    // the foot draws two hides its own last line with nowhere left to scroll.
    // [_Foot.room] is the one answer both sides read.
    // **With the Ask box, the foot is one row** (ADR-0156): the box and the
    // capture key. The review moves up into the page, under the lead, so the
    // foot never stacks into half the screen at a large text size.
    final bool asks = onAsk != null;
    final bool footFill = due && !asks;
    final double foot = footFill ? _Foot.room(context, _verb) + 40 : 24;

    return Stack(
      children: [
        // **Day or Week** (ADR-0159): the switch at the top flips the page
        // between today and the week ahead the core planned.
        _WeekSwitch(
          builder: (BuildContext context, bool week, ValueChanged<bool> setWeek) => CustomScrollView(
            slivers: [
              // **The date, the switch, the one sentence and the day's arc**
              // (ADR-0159), on the moving light.
              SliverToBoxAdapter(
                child: _Ticking(
                  clock: clock,
                  builder: (DateTime at) =>
                      _Top(view: view, day: at, week: week, onWeek: setWeek),
                ),
              ),
              SliverToBoxAdapter(
                child: Measured(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: M.margin,
                      right: M.margin,
                      top: 0,
                      bottom: bottomRoom(context) + foot,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: week
                          ? <Widget>[
                              // **The week's cards** (ADR-0184): today's
                              // exercise, what keeps moving, a heavy week
                              // ahead, how full the week is - about the
                              // week, so on the Week side, above it.
                              TodayLife(
                                life: view.life,
                                ready: readyKeys(view),
                                part: LifePart.week,
                              ),
                              AheadPane(ahead: view.ahead, day: view.day),
                            ]
                          : [
                              const _Safe(),
                              // **Start here** (ADR-0176): a new reader's
                              // three first steps, each done by what the log
                              // holds, all gone once every one is.
                              FirstSteps(steps: view.firstSteps),
                              // **What to do right now** (ADR-0158): the block of the
                              // day that is on, or next, with its one action. The
                              // review rides inside it as a quiet row when something
                              // else is on - one filled button on the screen, never
                              // two - and stands alone only on a day with no plan.
                              // **Only what reads the clock follows it** (R0): the
                              // block on now and what comes after it. The rest of
                              // the page is not rebuilt every half minute.
                              _Ticking(
                                clock: clock,
                                builder: (DateTime at) {
                                  final DayBlock? first = _Now.first(
                                    view.day,
                                    at,
                                  );
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (first != null) ...<Widget>[
                                        // A block that ends hands over to the next by a
                                        // cross-fade: the system changed state, so the curve,
                                        // and no travel (`motion`).
                                        AnimatedSwitcher(
                                          duration: travel(context, D.reveal),
                                          switchInCurve: ease,
                                          switchOutCurve: ease,
                                          child: _Now(
                                            key: ValueKey<String>(
                                              '${first.kind} ${first.starts} ${first.title}',
                                            ),
                                            block: first,
                                            at: at,
                                            onReview: onReview,
                                            review:
                                                due &&
                                                    asks &&
                                                    first.kind != 'review' &&
                                                    _Now.acts(first)
                                                ? _begin(today)
                                                : null,
                                          ),
                                        ),
                                        // **What to do next, when now is a class**
                                        // (ADR-0177): a class, the gym or a busy hour
                                        // has nothing to press, so the first thing
                                        // that has stands under it as its own card,
                                        // with the one filled button on the screen.
                                        if (!_Now.acts(first))
                                          if (due &&
                                              asks &&
                                              first.kind != 'review')
                                            _NextUp(review: _begin(today))
                                          else if (_Now.nextActing(
                                                view.day,
                                                first,
                                              )
                                              case final DayBlock then)
                                            _Now(
                                              key: ValueKey<String>(
                                                'next ${then.kind} ${then.starts} ${then.title}',
                                              ),
                                              block: then,
                                              at: at,
                                              onReview: onReview,
                                            ),
                                      ] else if (due && asks)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          child: _begin(today),
                                        ),
                                    ],
                                  );
                                },
                              ),
                              // **Add** (ADR-0177): four labelled ways in,
                              // where the unlabelled round key used to
                              // float. Part of the spine: a reader cannot
                              // compose away the door.
                              const AddRow(),
                              // **Needs you** (ADR-0184): while you were
                              // busy, what you watch, the go-ahead list, a
                              // class at risk, what's in the way, Saekhi's
                              // offers and what can wait - everything that
                              // waits on one tap - behind one row that says
                              // how many and of what. Absent when nothing
                              // waits, which is most of the day.
                              NeedsYouRow(view: view),
                              // **What is about right now** (ADR-0145): the
                              // stop sign when the day ran long, what cannot
                              // be missed, and the invitation to set up the
                              // week until it is. The rest of the week's
                              // cards are on the Week side (ADR-0184).
                              TodayLife(
                                life: view.life,
                                ready: readyKeys(view),
                                part: LifePart.now,
                              ),

                              // ---- the bands, in the reader's own order ----
                              //
                              // **No branch here decides whether a band appears.** The
                              // core answers an ordered list, already filtered by what
                              // has arrived, and this loop draws it — so the policy
                              // lives in one place all three surfaces read, and a band
                              // that has not arrived is not in the widget tree at all
                              // rather than drawn and disabled (ADR-0100 §5, ADR-0081).
                              for (final String band in view.composition.bands)
                                _band(
                                  band,
                                  view: view,
                                  today: today,
                                  next: next,
                                  onOpenMap: onOpenMap,
                                  clock: clock,
                                ),
                            ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // **The foot holds at most one fill, and always one door** (ADR-0074).
        //
        // The ink capsule is the reader's own queue and draws only when there
        // is one. The capture key beside it is the way in for something they
        // arrived with, and it is the same size in the same corner whether the
        // queue is full or empty — because the app is never the one asking for
        // it, and because a control hunted for is a thought lost.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ShellFoot(
            child: CapsuleFoot(
              child: _Foot(fill: footFill ? _begin(today) : null, onAsk: onAsk),
            ),
          ),
        ),
      ],
    );
  }

  /// One band, by the core's own name for it.
  ///
  /// **The names are the core's vocabulary** — the same strings
  /// `today_composed_op` parses — so what a screen draws and what it sends
  /// back cannot drift apart.
  ///
  /// An unknown name draws nothing. An op written by a newer build may name a
  /// band this one has never heard of, and the right answer is to skip it
  /// rather than to crash or to quietly rewrite the reader's composition
  /// (ADR-0081 section 5).
  Widget _band(
    String band, {
    required CoreView view,
    required TodayView today,
    required List<String> next,
    required VoidCallback? onOpenMap,
    required ValueListenable<DateTime> clock,
  }) {
    switch (band) {
      // **What the core noticed**, because a suggestion means something
      // different once you know why it is being made. Draws nothing when there
      // is nothing true to say, which is most days.
      case 'noticed':
        return _Noticed(view: view);
      // The foundations under the sentence the lead just said. Absent when the
      // lead was not a diagnosis, because then there is nothing for these rows
      // to be the evidence for.
      case 'missing':
        return _MissingRows(view: view, onOpenMap: onOpenMap);
      // What is about to be lost, when an exam date exists to lose it by —
      // drawn, rather than counted in a sentence.
      case 'fading':
        return _Fade(view: view);
      // **The rest of today, as the core planned it** (ADR-0103): when, how
      // long, what and why, around the reader's routine, their tasks, last
      // night and today's screen time. After what is fading, because what is
      // about to be lost still leads; before what was asked for, because the
      // plan already holds the asks that have a time.
      case 'day':
        return _Ticking(
          clock: clock,
          builder: (DateTime at) => _Day(
            view: view,
            onReview: onReview,
            at: at,
            shown: _Now.first(view.day, at),
          ),
        );
      case 'asked':
        return _Asked(view: view);
      case 'waiting':
        return _Waiting(today: today);
      // **What the reader wrote**, after what they saved (ADR-0110): pinned
      // first, then the newest, four at most, and one door to the rest.
      // Absent until there is a note - the capture key is how the first one
      // is written.
      case 'notes':
        return _Notes(shelf: view.noteShelf);
      case 'next':
        if (next.isEmpty && today.pacing == null) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: M.sectionGap),
            const SectionLabel('Next'),
            // **Why this order, and why no new concepts**, in the core's own
            // sentences (ADR-0056). Each is absent on most days — absent when
            // it has no clear-cut reason, and absent with adapting off.
            _Adapted(today: today),
            if (next.isNotEmpty)
              Ledger(
                children: <Widget>[
                  for (final String concept in next)
                    _NextRow(
                      concept: concept,
                      name: view.nameOf(concept),
                      heat: _heatOf(view, concept),
                      opens: _entry(view, concept)?.unlocks ?? 0,
                      which: _which(view, concept),
                      yours: view.sources[concept]?.total ?? 0,
                    ),
                ],
              ),
          ],
        );
      // **Underneath the work, not instead of it.** A reader who came to study
      // reaches this by scrolling past their own queue — and a reader who has
      // cleared the queue finds it is what is left on the screen.
      case 'curiosity':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: M.sectionGap),
            _Curiosity(view: view),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  /// The verb on the capsule. A constant because the foot measures it to
  /// decide its own arrangement, and a verb that differed between the
  /// measurement and the drawing would stack a capsule that fits.
  static const String _verb = 'Begin review';

  /// The one filled object on the screen: begin what is due.
  ///
  /// **The count is stated exactly once, and which block says it depends on
  /// what the lead was.** When the lead is the core's *queue* headline it has
  /// already said how many are due, so the capsule says only how long. When the
  /// lead is a diagnosis, something slipping or the next gateway (ADR-0058),
  /// nothing above has mentioned the queue — so the capsule carries the count,
  /// because a reader deciding whether to start needs to know how much there
  /// is. Which it was comes from the core's `headline_kind`, never from
  /// reading the sentence.
  Capsule _begin(TodayView today) {
    final bool sayCount = _worst(view) != null || today.headlineKind != 'queue';
    final int cards = today.dueCards;
    final int minutes = today.dueMinutes;
    final String card = cards == 1 ? 'card' : 'cards';

    // **A run, not the whole queue**, once the core knows how long this
    // reader holds (ADR-0056). A size and not a wall: the session offers to
    // keep going. Minutes are left out here, because the core's minutes are
    // for the whole queue and a run's would be a figure worked out on this
    // side.
    final int? run = today.sitting;
    if (run != null && run < cards) {
      return Capsule(
        label: _verb,
        detail: sayCount ? '$run of $cards cards' : 'A run of $run',
        spoken: 'Begin review. A run of $run of $cards $card.',
        onTap: onReview,
      );
    }

    return Capsule(
      label: _verb,
      detail: sayCount ? '$cards $card · $minutes min' : 'About $minutes min',
      spoken: sayCount
          ? 'Begin review. $cards $card, about $minutes minutes.'
          : 'Begin review. About $minutes minutes.',
      onTap: onReview,
    );
  }

  /// The finding that outranks everything else the screen could say.
  ///
  /// **Only [Diagnosis.isMissingFoundation] qualifies**, for the reason the
  /// rows below give: the other two verdicts are either what the queue is
  /// already for, or a remark about the person with no action attached.
  ///
  /// The core orders these, so this takes the first rather than choosing.
  /// Somebody failing four cards for four reasons does not need a report, they
  /// need somewhere to start.
  static Diagnosis? _worst(CoreView view) {
    for (final Diagnosis d in view.diagnoses) {
      if (d.isMissingFoundation && d.missing.isNotEmpty) return d;
    }
    return null;
  }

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
      // **And whatever the headline itself named** (ADR-0060). On a reader's
      // first morning the gateway sentence says "Integers next: 38 concepts
      // stand on it" and the first row under it said "Integers - opens 38":
      // the same fact, in the two most expensive places on the screen. The
      // core says which concept its own sentence is about, so this is a lookup
      // and not a reading of the words.
      ?view.today.headlineConcept,
    };
    if (alreadySaid.isEmpty) return view.today.nextToLearn;
    return <String>[
      for (final String concept in view.today.nextToLearn)
        if (!alreadySaid.contains(concept)) concept,
    ];
  }

  /// A concept's temperature, if the reader has touched it.
  ///
  /// Absent from `nodes` means untouched, which is [Heat.unlit] — the same
  /// answer the census gives, from the same source, rather than a second guess.
  static Heat _heatOf(CoreView view, String concept) {
    for (final MapNode node in view.nodes) {
      if (node.id == concept) return node.heat;
    }
    return Heat.unlit;
  }

  /// The roadmap's step for a concept, or null when the plan does not carry it.
  static RoadmapEntry? _entry(CoreView view, String concept) {
    final RoadmapView r = view.roadmap;
    for (final RoadmapEntry e in <RoadmapEntry>[
      ...r.slipping,
      ...r.ready,
      ...r.blocked,
    ]) {
      if (e.concept == concept) return e;
    }
    return null;
  }

  /// Which followed paths want this concept, in words — for somebody following
  /// more than one (ADR-0055). Null for a reader on one path, where every step
  /// is that path's and saying so on each row is noise.
  static String? _which(CoreView view, String concept) {
    final int followed = view.roadmap.paths.length;
    if (followed < 2) return null;
    final List<String> wanting = _entry(view, concept)?.paths ?? const [];
    if (wanting.isEmpty) return null;
    if (wanting.length >= followed) {
      return followed == 2 ? 'both paths' : 'every path';
    }
    return wanting.map(view.examName).join(' + ');
  }
}

/// The foot's two objects: at most one fill, and always one door (ADR-0074).
///
/// **Side by side until the verb no longer fits beside the key** — and whether
/// it fits is measured, at this reader's type size, not guessed from the
/// column. At 200% on a 360pt phone the key is a 104pt square, so the capsule
/// was left about 160 points for *Begin review* and drew **"Begin re…"**. The
/// one thing [Capsule] says out loud must never happen is the verb losing its
/// last letters; it had been happening on the primary action of the first
/// screen, and no assertion here could see it. A golden could, and did.
///
/// **Stacked, the key does not move.** It stays the bottom trailing corner it
/// occupies on a day with nothing due, which is the whole of ADR-0074's claim
/// about it — a control found without looking. It is the fill that gives way,
/// because the fill is the thing that changes from day to day anyway.
class _Foot extends StatelessWidget {
  const _Foot({required this.fill, this.onAsk});

  /// The reader's own queue, when there is one and Ask is not a tab (a test
  /// that draws Today alone). In the app the review rides in the page.
  final Capsule? fill;

  /// Opens Ask (ADR-0156). Kept for the screens that still pass it.
  final VoidCallback? onAsk;

  /// How tall the foot stands, so the list above can scroll clear of it.
  static double room(BuildContext context, String? verb) =>
      Capsule.height * drawScale(context);

  /// **No floating key any more** (ADR-0177): the way in is the labelled
  /// *Add* row in the page. The foot is the review capsule, when there is
  /// one, or nothing.
  @override
  Widget build(BuildContext context) => fill ?? const SizedBox.shrink();
}

/// The one line a safe start owes the reader (ADR-0084).
///
/// Two launches in a row died early, so this one started nothing a grant
/// would start. Said plainly, above everything, with the way back as the whole
/// row — and **absent** on every launch that did not start safe, rather than a
/// reassuring line on the other days, because a notice that is always there
/// is a notice nobody reads the day it matters.
///
/// Reads the host directly rather than the snapshot: starting safe is a fact
/// about this process, not about the reader, so it does not belong in the
/// core's answers.
class _Safe extends StatelessWidget {
  const _Safe();

  @override
  Widget build(BuildContext context) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null || !host.safe) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Ledger(
        children: [
          AppRow(
            flat: true,
            title: 'Saekhi closed unexpectedly twice',
            subtitle:
                'Things that run in the background are off for now. Turn them back on',
            subtitleLines: 2,
            onTap: host.leaveSafe,
          ),
        ],
      ),
    );
  }
}

/// What would still be held on each day to the exam, if the reader stopped.
///
/// **A floor, not a threat** (I-30): it only falls, and the only thing that
/// lifts it is studying. Absent with no exam date — a horizon nobody named is
/// not a horizon — and absent when nothing is held yet, because there is
/// nothing for it to be a floor under.
class _Fade extends StatelessWidget {
  const _Fade({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Outlook? o = view.outlook;
    if (o == null ||
        !o.hasDate ||
        o.curve.length < 2 ||
        o.curve.first.holding <= 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      // **Opened by its label, like every other section, and not framed.**
      // It was boxed in two hairlines, and under a ledger that already ends in
      // one the screen drew two rules with nothing between them — an empty
      // band that read as a missing row. The curve's own axis is the rule.
      padding: const EdgeInsets.only(top: M.sectionGap),
      child: FadeLine(curve: o.curve, daysLeft: o.daysLeft),
    );
  }
}

/// What is waiting that is not a card: the inbox, or the plain statement that
/// nothing is.
///
/// **The library is a row on Today when the inbox has contents**, and that row
/// opens You at *Saved*, where it always lives (ADR-0117). An inbox tab with a
/// zero on it is a chore you were given rather than a place you wanted to go.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.today});

  final TodayView today;

  @override
  Widget build(BuildContext context) {
    if (today.inboxCount > 0) {
      return Padding(
        padding: const EdgeInsets.only(top: M.blockGap),
        child: Ledger(
          children: [
            AppRow(
              flat: true,
              leading: HueTile(hue: Hue.orange, glyph: Glyphs.inbox),
              title: '${today.inboxCount} to read',
              subtitle: 'about ${today.inboxMinutes} minutes',
              onTap: () => openDesk(context, DeskPart.saved),
            ),
          ],
        ),
      );
    }
    if (today.dueCards > 0) return const SizedBox.shrink();

    // A finished sentence, not a hedge, and deliberately terminal: there is no
    // action under it and none is invented. Filling an empty queue with busywork
    // is what spends the credibility every honest sentence depends on.
    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Text(
        'Nothing is due, and nothing is slipping.',
        style: Typo.body.copyWith(color: Skin.of(context).inkSoft),
      ),
    );
  }
}

/// What the reader wrote, pinned first (ADR-0110).
///
/// **Not on the default Today since ADR-0117**: the notes live on You, and a
/// reader who wants their pinned notes here turns the band on in *What Today
/// shows*. Its *All notes* opens You at *Notes* - one place, not a second
/// copy of it.
class _Notes extends StatelessWidget {
  const _Notes({required this.shelf});

  final NoteShelf shelf;

  @override
  Widget build(BuildContext context) {
    if (shelf.notes.isEmpty) return const SizedBox.shrink();
    final int total = shelf.total;
    final int more = total - shelf.notes.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: M.sectionGap),
        const SectionLabel('Notes'),
        NoteGrid(notes: shelf.notes),
        const SizedBox(height: 10),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              leading: HueTile(hue: Hue.orange, glyph: Glyphs.note),
              title: 'All notes',
              subtitle: more > 0
                  ? '$more more · pinned, labelled and put away'
                  : '$total ${total == 1 ? 'note' : 'notes'} · pinned, '
                        'labelled and put away',
              onTap: () => openDesk(context, DeskPart.notes),
            ),
          ],
        ),
      ],
    );
  }
}

/// What the reader asked to come back to, by name (ADR-0068).
///
/// **Only these, of the four kinds of thing on the list.** What is fading is
/// the fade line, what is due is the capsule, and what has waited is the row
/// below — each already on this screen in its own form, and a second copy of
/// any of them would be the screen saying one thing twice. A reminder is the
/// one thing the reader asked for by name that Today did not name.
class _Asked extends StatelessWidget {
  const _Asked({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final List<ToDoRow> asked = view.toDo.asked;
    if (asked.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionLabel('You asked for these'),
          Ledger(
            children: <Widget>[
              for (final ToDoRow row in asked)
                AppRow(
                  flat: true,
                  title: row.title,
                  subtitle: row.said,
                  onTap: _open(context, row),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Opens the choice of what happens to it, when the row is about a capture.
  static VoidCallback? _open(BuildContext context, ToDoRow row) {
    final String? capture = row.capture;
    if (capture == null) return null;
    return () => showRemind(
      context,
      capture: capture,
      title: row.title,
      current: row.since,
    );
  }
}

/// The clock Today reads (ADR-0158): moved every half minute - or never, with
/// a [fixed] instant (the camera, a test). **The page is built once against
/// it**; only the pieces that read the time follow it, through [_Ticking]
/// (R0, 5 Dec 2026). Before, the whole page - every band and card - was
/// rebuilt on each tick. Nothing animates on the tick: the screen is only kept
/// true.
class _Clock extends StatefulWidget {
  const _Clock({required this.fixed, required this.builder});

  final DateTime? fixed;
  final Widget Function(BuildContext, ValueListenable<DateTime>) builder;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late final ValueNotifier<DateTime> _at = ValueNotifier<DateTime>(
    widget.fixed ?? DateTime.now(),
  );
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.fixed == null) {
      _tick = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) _at.value = DateTime.now();
      });
    }
  }

  @override
  void didUpdateWidget(_Clock old) {
    super.didUpdateWidget(old);
    final DateTime? fixed = widget.fixed;
    if (fixed != null && fixed != old.fixed) _at.value = fixed;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _at);
}

/// The part of Today that reads the time, rebuilt when the [clock] moves.
class _Ticking extends StatelessWidget {
  const _Ticking({required this.clock, required this.builder});

  final ValueListenable<DateTime> clock;
  final Widget Function(DateTime at) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<DateTime>(
    valueListenable: clock,
    builder: (BuildContext _, DateTime at, Widget? _) => builder(at),
  );
}

/// The top of Today: the date and the one sentence the screen exists to say,
/// on **the hour's own light** (ADR-0158).
///
/// The wash is the colour of the sky at this hour on the reader's clock -
/// the landscape's own table (`SkyLook`), which the core keys by the sun's
/// height - let down into the ground. It claims only what hour it is, which
/// is a fact; it carries no reader, no count and no motion beyond a
/// cross-fade when the hour turns.
class _Top extends StatelessWidget {
  const _Top({
    required this.view,
    required this.day,
    this.week = false,
    this.onWeek,
  });

  final CoreView view;

  /// The day the date names.
  final DateTime day;

  /// Whether the page shows the week ahead (ADR-0159).
  final bool week;

  /// Flips Day and Week; null draws no switch.
  final ValueChanged<bool>? onWeek;

  static const List<String> _days = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Between the date and the path's name.
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double top = MediaQuery.paddingOf(context).top;
    final TextStyle eyebrow = Typo.section.copyWith(color: p.inkSoft);
    final List<String> following = view.today.exams
        .map((String exam) => view.examName(exam))
        .toList(growable: false);
    // Past two it is a count: five names on one line is a line nobody reads.
    final String path = following.length > 2
        ? '${following.length} paths'
        : following.join(' + ');
    final String date =
        '${_days[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';
    final ValueChanged<bool>? onWeek = this.onWeek;

    // No wash of its own since ADR-0159: the moving light is under every
    // screen, and the top stands on it like everything else.
    return Padding(
      padding: EdgeInsets.only(top: top + 20, bottom: 20),
      child: Measured(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: M.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // **Day or Week** (ADR-0159), on its own line so the date, the
              // season and the path keep the whole width beneath it.
              if (onWeek != null) ...<Widget>[
                Align(
                  alignment: Alignment.centerRight,
                  child: DayWeekSwitch(week: week, onWeek: onWeek),
                ),
                const SizedBox(height: 10),
              ],
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final String left = _withSeason(
                    context,
                    date: date,
                    season: view.today.season,
                    path: path,
                    style: eyebrow,
                    room: box.maxWidth,
                  );
                  return Row(
                    children: <Widget>[
                      Text(
                        left,
                        style: eyebrow,
                        // A pause, not a symbol: read aloud, the middle dot
                        // is either skipped or named.
                        semanticsLabel: left.replaceAll(' · ', ', '),
                      ),
                      const SizedBox(width: _gap),
                      Expanded(
                        child: Text(
                          path,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: eyebrow,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              // **The one display voice on the screen.** Which sentence gets
              // it is decided in one place, because two things set in
              // Fraunces thirty points apart is a screen with two headlines.
              _Lead(view: view, today: view.today),
              // Which path leads today, for somebody on more than one - the
              // core's sentence (ADR-0055), under the lead it explains.
              if (view.today.mix case final Mix mix) ...<Widget>[
                const SizedBox(height: 10),
                Text(mix.said, style: Typo.body.copyWith(color: p.inkSoft)),
              ],
              // **A rule of the reader's own** (ADR-0183), when it is why
              // study is thinner today - under the sentence it explains
              // (ADR-0184) rather than down among the cards.
              if (view.day.ruleSaid case final String said) ...<Widget>[
                const SizedBox(height: 10),
                Text(said, style: Typo.sub.copyWith(color: p.inkSoft)),
              ],
              // **The day as an arc** from the reader's own waking to their
              // bed (ADR-0159), now on it and the day's blocks as points.
              if (!week) DayArc(day: view.day, at: day),
            ],
          ),
        ),
      ),
    );
  }

  /// The date, with the solar term beside it **when the whole line fits**
  /// (ADR-0092). The term goes first, and whole: a season with its last word
  /// missing is not a shorter season, it is a broken label.
  static String _withSeason(
    BuildContext context, {
    required String date,
    required String? season,
    required String path,
    required TextStyle style,
    required double room,
  }) {
    if (season == null) return date;
    final String both = '$date · $season';
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    double widthOf(String text) {
      final TextPainter painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final double w = painter.width;
      painter.dispose();
      return w;
    }

    return widthOf(both) + _gap + widthOf(path) <= room ? both : date;
  }
}

/// **What to do right now** (ADR-0158): the block of the day that is on, or
/// the next one, with the one thing to do about it.
///
/// Structured, Things and Raven all open on the day itself rather than on a
/// picture; this is that, in one pane. Which block it is, what it is called
/// and why it is there are the core's; the pane only says whether it has
/// begun, and how far through it is - a fact of the clock, drawn as a
/// hairline that fills.
class _Now extends StatelessWidget {
  const _Now({
    super.key,
    required this.block,
    required this.at,
    required this.onReview,
    this.review,
  });

  final DayBlock block;

  /// The screen's clock.
  final DateTime at;

  final VoidCallback onReview;

  /// The review, when cards are due and something else is on: a quiet row
  /// under the action, never a second filled button.
  final Capsule? review;

  /// The block on now, or the next one: the first whose end is still ahead.
  static DayBlock? first(DayView day, DateTime at) {
    for (final DayBlock block in day.blocks) {
      if (_ends(block).isAfter(at)) return block;
    }
    return null;
  }

  static DateTime _ends(DayBlock block) =>
      block.ends ?? block.starts.add(Duration(minutes: block.minutes));

  /// Whether [block] has something to press: the review, a topic to learn, a
  /// task to open, a practice to start. A class, the gym, a rest and a busy
  /// hour are gone to, not pressed. The same cases [_action] answers.
  static bool acts(DayBlock block) => block.acts;

  /// The first block after [after] that has something to press, or null.
  static DayBlock? nextActing(DayView day, DayBlock after) {
    bool past = false;
    for (final DayBlock block in day.blocks) {
      if (past && acts(block)) return block;
      if (identical(block, after)) past = true;
    }
    return null;
  }

  /// `in 25 min`, `in 2 h`, `in 1 h 10 min`.
  static String _inTime(DateTime from, DateTime to) {
    // Rounded up: a block 40 seconds away is "in 1 min", never "Next · now".
    final int minutes = (to.difference(from).inSeconds / 60).ceil();
    if (minutes < 1) return 'in 1 min';
    if (minutes < 60) return 'in $minutes min';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    return m == 0 ? 'in $h h' : 'in $h h $m min';
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final bool on = !block.starts.isAfter(at);
    final DateTime ends = _ends(block);
    final Color tint = kindTint(context, block.kind) ?? p.accent;
    final double through = on
        ? (at.difference(block.starts).inSeconds /
                  math.max(1, ends.difference(block.starts).inSeconds))
              .clamp(0.0, 1.0)
        : 0;
    final String? kind = kindWord(block.kind);
    final String detail = <String>[
      ?kind,
      '${block.minutes} min',
      ?block.from,
    ].join(' · ');
    final (String, VoidCallback)? act = _action(context);
    final Capsule? review = this.review;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        child: Frost(
          strong: true,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  if (on) ...<Widget>[
                    Container(
                      width: 8 * k,
                      height: 8 * k,
                      decoration: BoxDecoration(
                        color: p.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    on ? 'Now' : 'Next',
                    style: Typo.section.copyWith(
                      color: on ? p.accent : p.inkSoft,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      on
                          ? 'until ${clockSaid(ends)}'
                          : '${clockSaid(block.starts)} · '
                                '${_inTime(at, block.starts)}',
                      textAlign: TextAlign.end,
                      style: Typo.sub.copyWith(
                        color: p.inkSoft,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      width: 4 * k,
                      decoration: BoxDecoration(
                        color: kindTint(context, block.kind) ?? p.ruleSoft,
                        borderRadius: BorderRadius.circular(2 * k),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            block.title,
                            style: weighted(
                              Typo.row,
                              600,
                            ).copyWith(color: p.ink),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            detail,
                            style: Typo.sub.copyWith(color: p.inkSoft),
                          ),
                          if (block.why.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 3),
                            Text(
                              block.why,
                              style: Typo.sub.copyWith(
                                color: p.inkSoft,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // How far through it is: a fact of the clock, never a score.
              if (on) ...<Widget>[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    height: 3,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        ColoredBox(color: p.ruleSoft),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: through,
                          child: ColoredBox(color: tint),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              // The card's one action, the width of the card (ADR-0177):
              // the answer to *what do I do now?* is the biggest thing on it.
              if (act != null) ...<Widget>[
                const SizedBox(height: 14),
                Act(label: act.$1, main: true, onTap: act.$2),
              ],
              // Study mode on a study block (ADR-0128), once allowed.
              if (block.focus) FocusStartRow(block: block),
              if (review != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: AppRow(
                    flat: true,
                    title: review.label,
                    subtitle: review.detail,
                    onTap: review.onTap,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The one thing to do about the block, by what it is: begin the review,
  /// or open what is to be learned or done. A class and the gym are simply
  /// gone to - marking them is the go-ahead list's, once they end - and a
  /// rest, a break and a busy hour have nothing to do.
  (String, VoidCallback)? _action(BuildContext context) {
    final String? task = block.task;
    final String? concept = block.concept;
    return switch (block.kind) {
      'review' => ('Begin review', onReview),
      'learn' when concept != null => (
        'Start',
        () => showConcept(context, concept),
      ),
      'task' when task != null => ('Open', () => showTask(context, task)),
      // A practice the week needs today (ADR-0172): the skill's clock, the
      // same one Path starts.
      'practice' when block.skill != null => (
        'Start',
        () {
          if (PracticeClock.start(block.skill!, block.title)) {
            Feel.captured();
            ShellScope.maybeOf(
              context,
            )?.say?.call('${block.title} started - Stop in the shade');
          }
        },
      ),
      _ => null,
    };
  }
}

/// **Next, when now is a class** (ADR-0177): the review the reader can begin
/// while nothing on the day asks them to press anything, as its own card under
/// the one that says what is on, with the filled capsule.
class _NextUp extends StatelessWidget {
  const _NextUp({required this.review});

  final Capsule review;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        child: Frost(
          strong: true,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Next', style: Typo.section.copyWith(color: p.inkSoft)),
              const SizedBox(height: 12),
              review,
            ],
          ),
        ),
      ),
    );
  }
}

/// **The rest of today, as a timeline** (ADR-0103, drawn so since ADR-0158):
/// the time down the side, each block marked by its kind beside the word
/// that says it, where it came from, and why it is there - the core's words.
/// The block on now says *Now* where its time would be.
class _Day extends StatelessWidget {
  const _Day({
    required this.view,
    required this.onReview,
    required this.at,
    this.shown,
  });

  final CoreView view;

  /// Begins the review, for a review block.
  final VoidCallback onReview;

  /// The screen's clock.
  final DateTime at;

  /// The block the Now card already shows: not drawn a second time, so the
  /// timeline under it is what comes later.
  final DayBlock? shown;

  @override
  Widget build(BuildContext context) {
    final DayView day = view.day;
    if (day.isEmpty && view.tasks.open.isEmpty) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    final String? said = day.said;
    final String? moved = view.moved.said;
    final List<DayBlock> later = <DayBlock>[
      for (final DayBlock block in day.blocks)
        if (!identical(block, shown)) block,
    ];
    final String label = later.isEmpty
        ? 'Your list'
        : shown != null
        ? 'Later today'
        : 'Your day';

    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionLabel(label),
          // What moved since this part of the day began (ADR-0146): one
          // line, the core's, and only when something the reader's life put
          // in the day moved.
          if (moved != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                moved,
                style: weighted(Typo.body, 600).copyWith(color: p.ink),
              ),
            ),
          if (said != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(said, style: Typo.body.copyWith(color: p.inkSoft)),
            ),
          // **A rail, each block a pane on it** (ADR-0159): the time down
          // the side, a dot in the kind's colour beside the kind's word,
          // and the pane says what, how long, where it came from and why.
          for (final DayBlock block in later)
            _RailRow(block: block, at: at, onTap: _open(context, block)),
          const SizedBox(height: 4),
          Frost(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
            child: AppRow(
              flat: true,
              leading: HueTile(hue: Hue.coral, glyph: Glyphs.list),
              title: 'Things to do',
              subtitle: 'Write one down, or see them all',
              onTap: () => showTasks(context),
            ),
          ),
        ],
      ),
    );
  }

  /// What a block opens: its task, its concept, or the review. A rest and a
  /// break open nothing, and so draw no arrow.
  VoidCallback? _open(BuildContext context, DayBlock block) {
    final String? task = block.task;
    final String? concept = block.concept;
    return switch (block.kind) {
      'task' when task != null => () => showTask(context, task),
      'learn' when concept != null => () => showConcept(context, concept),
      'review' => onReview,
      'class' || 'exercise' => () => showLife(context),
      'practice' when block.skill != null => () => showSkill(
        context,
        block.skill!,
      ),
      _ => null,
    };
  }
}

/// The way out of the day's work, and into anything at all.
///
/// Three things a reader has not met, drawn from the part of the graph no
/// syllabus claims. **Not a recommendation and not a nudge**: they are simply
/// what is there, and the line above them says so. Nothing here is scheduled,
/// counted, or held against anybody.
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

    // **On a working day, one quiet door** (ADR-0058). Three topics from
    // physics under a GMAT queue diluted a screen whose one question is what to
    // do now. When the queue is clear, wandering *is* the point, and the three
    // come back.
    if (view.today.dueCards > 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionLabel('While you are here'),
          Ledger(
            children: [
              AppRow(
                flat: true,
                title: 'How things work',
                subtitle: '${unmet.length} things no syllabus claims',
                onTap: () =>
                    ShellScope.of(context).pushSheet(CuriousDest.builder),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('While you are here'),
        Text(
          'Nothing below is on your path.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        const SizedBox(height: 8),
        Ledger(
          children: [
            for (final MapEntry<String, String> e in few)
              AppRow(
                flat: true,
                title: e.value,
                onTap: () => showCurious(context, e.key, e.value),
              ),
            AppRow(
              flat: true,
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

/// The core's sentences about how today's plan was shaped — which path leads,
/// and whether new concepts are waiting. Nothing when there is neither.
class _Adapted extends StatelessWidget {
  const _Adapted({required this.today});

  final TodayView today;

  @override
  Widget build(BuildContext context) {
    // Which path leads is said under the lead since ADR-0158; the pacing
    // stays here, beside the list it is about.
    final List<String> said = <String>[
      if (today.pacing case final String pacing) pacing,
    ];
    if (said.isEmpty) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final String line in said)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(line, style: Typo.sub.copyWith(color: p.inkSoft)),
            ),
        ],
      ),
    );
  }
}

class _NextRow extends StatelessWidget {
  const _NextRow({
    required this.concept,
    required this.name,
    required this.heat,
    required this.opens,
    this.which,
    this.yours = 0,
  });

  final String concept;
  final String name;
  final Heat heat;

  /// How many of the reader's own saves and notes speak of it (ADR-0090).
  ///
  /// **The shortest way into something new is what you already kept about
  /// it.** A next step the reader has two saved pages on is not a cold start,
  /// and the row says so - a count the log proves, never a nudge.
  final int yours;

  /// How many concepts it opens up.
  final int opens;

  /// Which followed paths want it, in words, or null on one path.
  final String? which;

  @override
  Widget build(BuildContext context) {
    final Temperature token = heatToken(heat);
    // **Unlit is the default here, so it goes unsaid.** Nearly everything a
    // reader has not learned yet is unlit, and the word and its grey pip on
    // every row of *Next* was the same fact three times — texture, not
    // information (found on the emulator). A temperature that is not the
    // default still travels with its word (I-35); Path already worked this way.
    final bool quiet = heat == Heat.unlit;
    final String line = <String>[
      if (!quiet) token.word,
      // Leverage only where it is worth crossing the screen for — the same
      // five Path uses, so the two screens never disagree about a gateway.
      if (opens >= 5) 'unlocks $opens',
      ?which,
      if (yours > 0) yours == 1 ? '1 of yours on it' : '$yours of yours on it',
    ].join(' · ');
    return AppRow(
      flat: true,
      // From the core's lexicon. Never derived from the id (ADR-0026).
      title: name,
      subtitle: line.isEmpty ? null : line,
      temperature: quiet ? null : token,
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

/// The one sentence on this screen set in the display face.
///
/// ## Why this exists as its own widget
///
/// Today had two headlines. `10 cards due.` was set as the hero at 30pt, and
/// two hundred points below it `You keep missing Factors and multiples.` was
/// set at 22 in the same face — so the screen opened with a queue length, which
/// every flashcard app since 2006 has shown, and buried the sentence that is
/// the entire reason this product exists underneath it. Both were serif, both
/// were large, and the eye read the wrong one first.
///
/// So the display voice is **allocated here, once**, and it goes to the most
/// specific true thing the core can say:
///
/// - A **missing foundation**, when there is one. It names a concept, explains
///   why the reader keeps failing it, and has rows underneath pointing at what
///   to do about it. Nothing else on this screen is that specific.
/// - Otherwise the core's own **headline** — the queue, in the core's words,
///   unchanged and uncomposed.
///
/// Exactly one of the two draws, ever. That is what makes the rule checkable
/// rather than a convention that decays the next time a block is added.
///
/// ## What it may say about a failure
///
/// Only [Diagnosis.isMissingFoundation]. The other two verdicts are real and
/// are deliberately silent: *needs repetition* is what the review queue is
/// already for, and saying it out loud is the app telling somebody they are bad
/// at something it has no plan to help with. A missing foundation is different
/// in kind — it names a specific thing to go and learn, and there is a screen
/// to send them to.
class _Lead extends StatelessWidget {
  const _Lead({required this.view, required this.today});

  final CoreView view;
  final TodayView today;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Diagnosis? worst = Today._worst(view);

    if (worst == null) {
      return Text(
        // Already worded by the core. Never composed here.
        today.headline,
        style: Typo.hero(context).copyWith(color: p.ink),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // The finding, stated. Composed here only because the companion has no
        // notice for it yet — every *name* in it is the core's, and the shape
        // is fixed so it cannot drift into a judgement about the person. When
        // `Companion` grows a notice for this, it moves there and this reads
        // `said` like everything else.
        Text(
          'You keep missing ${view.nameOf(worst.concept)}.',
          style: Typo.hero(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 8),
        Text(
          worst.missing.length == 1
              ? 'It stands on something you have not learned yet.'
              : 'It stands on ${worst.missing.length} things you have not '
                    'learned yet.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
      ],
    );
  }
}

/// The foundations the lead just named, as somewhere to go.
///
/// **Absent, not empty.** Most days nothing is being failed enough times to
/// explain, and a block with nothing under it is a hole advertised. It draws
/// only when [_Lead] led with the diagnosis these rows are the evidence for —
/// the two read the same answer, so they cannot disagree about whether there
/// is one.
class _MissingRows extends StatelessWidget {
  const _MissingRows({required this.view, required this.onOpenMap});

  final CoreView view;

  /// Whether the map exists to be sent to. Null before it arrives, and then a
  /// missing foundation opens its sheet instead — an affordance that goes
  /// nowhere is worse than none.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final Diagnosis? worst = Today._worst(view);
    if (worst == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Ledger(
        children: <Widget>[
          for (final String missing in worst.missing)
            _MissingRow(
              concept: missing,
              name: view.nameOf(missing),
              heat: Today._heatOf(view, missing),
              onOpenMap: onOpenMap,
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
    final Temperature t = heatToken(heat);
    final VoidCallback? go = onOpenMap;
    return AppRow(
      flat: true,
      title: name,
      subtitle: go == null ? t.word : '${t.word} · show on the map',
      temperature: t,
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

/// Ward (ADR-0138): only what it has to offer now. In *Needs you* since
/// ADR-0184.
///
/// **Absent beats empty.** Set up, in the morning and the afternoon, with
/// nothing paused, this draws nothing - the day below is the brief.
class WardCard extends StatelessWidget {
  const WardCard({
    super.key,
    required this.ward,
    this.back,
    this.week = WeekView.none,
  });

  /// How many things this card offers - the rows *Needs you* counts
  /// (ADR-0184). The week's offer and its *Not now* are one thing.
  static int count(WardView ward, {Resurfaced? back, WeekView week = WeekView.none}) =>
      (back != null ? 1 : 0) +
      (ward.setting == null && ward.hello.isNotEmpty ? 1 : 0) +
      (week.offer ? 1 : 0) +
      (week.due ? 1 : 0) +
      (ward.part == 'evening' && ward.setting != null ? 1 : 0) +
      ward.paused.length;

  final WardView ward;

  /// The week, offered all of its review day (ADR-0131).
  final WeekView week;

  /// One of the reader's own things, back when it matters (ADR-0130).
  final Resurfaced? back;

  @override
  Widget build(BuildContext context) {
    final bool meet = ward.setting == null && ward.hello.isNotEmpty;
    final bool evening = ward.part == 'evening' && ward.setting != null;
    final Resurfaced? back = this.back;
    final bool weekly = week.due;
    final bool offerWeek = week.offer;
    if (!meet &&
        !evening &&
        !weekly &&
        !offerWeek &&
        ward.paused.isEmpty &&
        back == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionLabel(ward.name),
          Ledger(
            children: <Widget>[
              if (back != null)
                AppRow(
                  flat: true,
                  title: back.title,
                  subtitle: 'Back to this · ${back.why}',
                  subtitleLines: 2,
                  onTap: () => openResurfaced(context, back),
                ),
              if (meet)
                AppRow(
                  flat: true,
                  title: 'A brief each morning, a look back each evening',
                  subtitle: '${ward.name} says nothing until you choose when',
                  subtitleLines: 2,
                  onTap: () => showSettings(context, at: SettingsGroup.butler),
                ),
              // **Offered once**, after two weeks of use (ADR-0131): either
              // answer is remembered and the row does not come back.
              if (offerWeek) ...<Widget>[
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'A quiet look back at your week',
                  subtitle:
                      'Each ${week.day}: what you kept, did and practised, by '
                      'name. Tap to turn it on',
                  subtitleLines: 2,
                  onTap: () => _answerWeek(context, true),
                ),
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'Not now',
                  subtitle: 'It stays in Settings if you want it later',
                  onTap: () => _answerWeek(context, false),
                ),
              ],
              if (weekly)
                AppRow(
                  flat: true,
                  leading: HueTile(hue: Hue.cyan, glyph: Glyphs.bars),
                  title: 'Look back at your week',
                  subtitle: week.said,
                  subtitleLines: 2,
                  onTap: () => showWeek(context),
                ),
              if (evening)
                AppRow(
                  flat: true,
                  leading: HueTile(hue: Hue.indigo, glyph: Glyphs.moon),
                  title: 'Look back at today',
                  subtitle: ward.lookBack.said,
                  subtitleLines: 2,
                  onTap: () => showLookBack(context),
                ),
              for (final String kind in ward.paused)
                AppRow(
                  flat: true,
                  title: '${kindSaid[kind] ?? kind} stopped',
                  subtitle:
                      'The last five went unopened. Start it again in '
                      'Settings',
                  subtitleLines: 2,
                  onTap: () => showSettings(context, at: SettingsGroup.butler),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The reader's answer to the week's one offer (ADR-0131).
void _answerWeek(BuildContext context, bool on) {
  final DateTime now = DateTime.now();
  CoreHost.actOn(context).act(
    (Brain brain) => on
        ? brain.enableFeature('weekly_review', now)
        : brain.dismissFeature('weekly_review', now),
  );
  if (on) ShellScope.of(context).say?.call('Your week is on.');
}

/// Opens what the core brought back: the note, or the kept page.
void openResurfaced(BuildContext context, Resurfaced back) {
  if (back.kind == 'note') {
    showNote(context, back.id);
  } else {
    showKeptPage(context, capture: back.id, title: back.title);
  }
}

/// The Ask box at Today's foot (ADR-0156): a field you tap to ask anything,
/// or to name a place to go. It opens Ask with the keyboard up; it is not
/// itself a field, so nothing typed can be lost behind a closed screen.
class AskBox extends StatelessWidget {
  const AskBox({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Semantics(
      button: true,
      label: 'Ask Saekhi, or name a place to go',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) =>
            AnimatedContainer(
              duration: follow,
              height: Capsule.height * k,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: down ? p.surfaceHover : p.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.rule, width: M.hair * 2),
              ),
              child: Row(
                children: <Widget>[
                  Glyph(Glyphs.ask, size: 18 * k, color: p.inkSoft),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      // At a large text size the short word, whole, rather
                      // than the phrase cut off.
                      k >= 1.3 ? 'Ask' : 'Ask, or name a place',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Typo.body.copyWith(color: p.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}

/// Holds whether Today shows the day or the week ahead (ADR-0159). Not
/// kept between launches: Today opens on the day.
class _WeekSwitch extends StatefulWidget {
  const _WeekSwitch({required this.builder});

  final Widget Function(
    BuildContext context,
    bool week,
    ValueChanged<bool> setWeek,
  )
  builder;

  @override
  State<_WeekSwitch> createState() => _WeekSwitchState();
}

class _WeekSwitchState extends State<_WeekSwitch> {
  bool _week = false;

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _week,
    (bool week) => setState(() => _week = week),
  );
}

/// One block on the day's rail (ADR-0159): its time - or *Now* - a dot in
/// its kind's colour on a hairline, and a pane with what it is, how long,
/// where it came from and why. The kind's word is always in the pane beside
/// the dot's colour (I-35).
class _RailRow extends StatelessWidget {
  const _RailRow({required this.block, required this.at, this.onTap});

  final DayBlock block;
  final DateTime at;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final bool on = !block.starts.isAfter(at) && _Now._ends(block).isAfter(at);
    final Color dot = kindTint(context, block.kind) ?? p.inkFaint;
    final String meta = <String>[
      ?kindWord(block.kind),
      '${block.minutes} min',
      ?block.from,
    ].join(' · ');
    final VoidCallback? onTap = this.onTap;
    // **A schedule, not a stack of cards** (ADR-0178): the time, the kind's
    // dot on the rail, and the words - no box and no arrow round each
    // block. The rail already says these belong together; a box each said
    // it again, five times.
    final Widget pane = Padding(
      padding: EdgeInsets.fromLTRB(4, 11 * k, 0, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            block.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Typo.row.copyWith(color: p.ink),
          ),
          const SizedBox(height: 3),
          Text(meta, style: Typo.sub.copyWith(color: p.inkSoft)),
          if (block.why.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              block.why,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Typo.sub.copyWith(color: p.inkFaint),
            ),
          ],
        ],
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 64 * k,
            child: Padding(
              padding: EdgeInsets.only(top: 14 * k),
              child: Text(
                on ? 'Now' : clockSaid(block.starts),
                textAlign: TextAlign.end,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: (on ? weighted(Typo.caption, 600) : Typo.caption)
                    .copyWith(
                      color: on ? p.accent : p.inkSoft,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
              ),
            ),
          ),
          SizedBox(
            width: 24 * k,
            child: Column(
              children: <Widget>[
                SizedBox(height: 18 * k),
                Container(
                  width: 10 * k,
                  height: 10 * k,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                Expanded(
                  child: Container(width: M.hair * 2, color: p.rim),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.zero,
              child: onTap == null
                  ? pane
                  : Semantics(
                      button: true,
                      child: Pressable(
                        onTap: onTap,
                        builder: (BuildContext _, bool down, Duration follow) =>
                            AnimatedOpacity(
                              opacity: down ? 0.72 : 1,
                              duration: follow,
                              child: pane,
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
