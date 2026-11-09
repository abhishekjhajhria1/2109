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

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/atmosphere.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/scene.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/capture.dart';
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
import '../shell/target.dart';
import 'curious.dart' show CuriousDest, showCurious;
import 'desk.dart' show openDesk;
import '../sheets/life.dart' show showLife;
import 'ready.dart';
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
  Widget build(BuildContext context) {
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
    final double foot = _Foot.room(context, footFill ? _verb : null) + 40;

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            // The sky and the glass card that rises into it share one
            // sliver: a viewport paints an earlier sliver over a later one,
            // so a card in the next sliver would sit behind the landscape.
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _Hero(
                    view: view,
                    day: now ?? DateTime.now(),
                    onOpenMap: onOpenMap,
                  ),
                  const _Safe(),
                  // **The day's first word, on a plain pane** rising into the
                  // bottom of the reader's own sky (ADR-0152; paper, not
                  // glass, since ADR-0156).
                  Measured(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: M.margin),
                      child: Transform.translate(
                        offset: const Offset(0, -36),
                        child: Frost(
                          blur: true,
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              _Legend(
                                census: today.census,
                                recall: today.recall,
                                lanterns: view.scene.lanterns,
                              ),
                              const SizedBox(height: 16),
                              // **The one display voice on the screen.** Which
                              // sentence gets it is decided in one place,
                              // because two things set in Fraunces thirty
                              // points apart is a screen with two headlines,
                              // and the reader picks the wrong one.
                              _Lead(view: view, today: today),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
                    children: [
                      // The review, first thing under the lead, when the
                      // foot holds the Ask box instead (ADR-0156).
                      if (due && asks)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _begin(today),
                        ),
                      // ---- the spine, which the reader cannot compose ----
                      //
                      // The census, the one display sentence, and — in the foot
                      // below — the capture key. A reader who could hide the
                      // lead would have an app that never says the thing it
                      // exists to say, and one who could hide the key would
                      // have an app with no door. ADR-0081 section 2.
                      // Only on a launch that started safe (ADR-0084) —
                      // absent every other day, which is nearly all of them:
                      // drawn above, under the sky.
                      // **Ward, when it has something to offer** (ADR-0138):
                      // an introduction until the reader sets it up, the
                      // look-back in the evening, and a word when a kind of
                      // nudge stopped. Part of the spine, absent most of the
                      // day.
                      _Ward(
                        ward: view.ward,
                        back: view.resurfaced,
                        week: view.week,
                      ),
                      // **Ready for your go-ahead** (ADR-0157): everything
                      // prepared and waiting on one tap - a note's line, a
                      // class to mark, a task in the way, a skill behind,
                      // the hours the nights suggest. Absent when nothing
                      // is ready.
                      ReadyList(offers: view.ready, asks: view.life.ask),
                      // **The week in view** (ADR-0145): the stop sign, what
                      // cannot be missed, today's exercise, a class at risk,
                      // what keeps moving, a heavy week ahead - first, so the
                      // things that matter most are the easiest to see. What
                      // the go-ahead list already holds is not drawn twice.
                      TodayLife(
                        life: view.life,
                        ready: <String>{
                          for (final Offer o in view.ready)
                            ?(o.task ?? o.course),
                        },
                      ),

                      // ---- the bands, in the reader's own order ----
                      //
                      // **No branch here decides whether a band appears.** The
                      // core answers an ordered list, already filtered by what
                      // has arrived, and this loop draws it — so the policy
                      // lives in one place all three surfaces read, and a band
                      // that has not arrived is not in the widget tree at all
                      // rather than drawn and disabled (ADR-0028, ADR-0081).
                      for (final String band in view.composition.bands)
                        _band(
                          band,
                          view: view,
                          today: today,
                          next: next,
                          onOpenMap: onOpenMap,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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
              child: _Foot(
                fill: footFill ? _begin(today) : null,
                onCapture: () => showCapture(context),
                onAsk: onAsk,
              ),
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
        return _Day(view: view, onReview: onReview);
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
  const _Foot({required this.fill, required this.onCapture, this.onAsk});

  /// The reader's own queue, when there is one. Typed as a [Capsule] rather
  /// than a `Widget` because the arrangement below turns on its verb, and a
  /// foot that cannot read the word it has to fit is back to guessing.
  final Capsule? fill;

  final VoidCallback onCapture;

  /// Opens Ask, from the box that leads the foot (ADR-0156).
  final VoidCallback? onAsk;

  /// Between the two objects, and above them when they stack.
  static const double _gap = 10;

  /// Whether the verb still fits beside the key at this reader's size.
  ///
  /// **The word is measured, not the column.** A threshold on the type scale
  /// would be a guess about a phone's width: the same 200% that overruns a
  /// 360pt phone leaves room on a 430pt one, and stacking there would be the
  /// layout giving up for nothing.
  ///
  /// [verb] is null on a day with nothing due, when there is no fill to fit.
  static bool stacks(BuildContext context, String? verb) {
    if (verb == null) return false;
    final TextPainter word = TextPainter(
      text: TextSpan(text: verb, style: weighted(Typo.row, 600)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double wanted = word.width + Capsule.pad * 2;
    word.dispose();

    // The room the foot is laid out in: the measured column, less the margins
    // `CapsuleFoot` insets it by, less the key and the gap beside it.
    final double beside =
        measuredWidth(context) -
        M.margin * 2 -
        Capsule.height * drawScale(context) -
        _gap;
    return wanted > beside;
  }

  /// How tall the foot stands, so the list above can scroll clear of it.
  ///
  /// Read by [Today.build] for its bottom padding and by [build] for the
  /// arrangement itself — one answer, because a list that reserves a row less
  /// than the foot draws buries its own last line.
  static double room(BuildContext context, String? verb) {
    final double side = Capsule.height * drawScale(context);
    return stacks(context, verb) ? side * 2 + _gap : side;
  }

  @override
  Widget build(BuildContext context) {
    final Widget key = CaptureKey(onTap: onCapture);
    final Capsule? fill = this.fill;
    final VoidCallback? onAsk = this.onAsk;
    if (fill == null) {
      return Row(
        children: <Widget>[
          if (onAsk != null)
            Expanded(child: AskBox(onTap: onAsk))
          else
            const Spacer(),
          if (onAsk != null) const SizedBox(width: _gap),
          key,
        ],
      );
    }

    if (!stacks(context, fill.label)) {
      return Row(
        children: <Widget>[
          Expanded(child: fill),
          const SizedBox(width: _gap),
          key,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        fill,
        const SizedBox(height: _gap),
        Align(alignment: Alignment.centerRight, child: key),
      ],
    );
  }
}

/// The reader's own sky, with the census standing on its horizon.
///
/// Full-bleed and above the safe area, because a sky that stops at the status
/// bar is a picture in a box. **One gesture, a tap**, which opens the map —
/// it is a picture of the map, not the map, so it takes no pan and no pinch.
class _Hero extends StatelessWidget {
  const _Hero({required this.view, required this.day, required this.onOpenMap});

  final CoreView view;
  final DateTime day;
  final VoidCallback? onOpenMap;

  /// How far below the status bar the stars may begin: the eyebrow's inset
  /// and its line, and a little air, so no star is ever placed under a word.
  static const double _eyebrowRoom = 40;

  /// The moon's radius (ADR-0092). A quarter of the sky's own height, which is
  /// what makes it the one thing in the picture the eye goes to first - the
  /// way a moon is drawn in a frame, not the way it is measured in the sky -
  /// and small enough that it covers under a twentieth of the stars.
  static const double _moonRadius = 23;

  /// How far the moon's top stands below where the stars begin.
  static const double _moonDrop = 8;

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

  @override
  Widget build(BuildContext context) {
    final double top = MediaQuery.paddingOf(context).top;
    // The date and the path stand on the painted sky, whose top is always its
    // deepest tone - so they are the sky's light, in either theme.
    final TextStyle eyebrow = Typo.section.copyWith(
      color: const Color(0xF2FFFFFF),
      shadows: const <Shadow>[Shadow(color: Color(0x66050A1C), blurRadius: 6)],
    );
    final List<String> following = view.today.exams
        .map((String exam) => view.examName(exam))
        .toList(growable: false);
    final String path = following.length > 2
        // What this sky is being measured against. Past two it is a count,
        // because five names in capitals is a line nobody reads.
        ? '${following.length} PATHS'
        : following.join(' + ');
    final String date =
        '${_days[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';
    final double? recall = view.today.recall;

    // **The moon stands in the column the words stand in**, its limb on the
    // margin the path's name ends at, so on a tablet it does not drift to the
    // edge of a window the eyebrow never reaches.
    final double width = MediaQuery.sizeOf(context).width;
    final double columnRight = (width + measuredWidth(context)) / 2 - M.margin;
    final Offset moonAt = Offset(
      columnRight - _moonRadius,
      _moonDrop + _moonRadius,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The status bar sits on the painted sky, whose top is dark at every
      // hour, so its icons are light over it in either theme. The shell's own
      // region takes over again as soon as the hero scrolls away.
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpenMap,
        child: SizedBox(
          // **Never scaled by the reader's type size.** The sky is a picture, and
          // two people at different text sizes must see the same one.
          height: SkyTuning.todayHero.height + top,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // **The sky starts below the date, rather than behind it.** A lit
              // star landed on "SEP"; a vignette dimmed it to a smudge on the
              // letters, and then solid ground hid it — and on a first week that
              // was the reader's only star, which is the one thing this picture
              // exists to show. Stars are placed by a hash, so the only fix that
              // holds for everybody is a box the eyebrow is not in.
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  // **The moon moves only when the core's answer moved** - after
                  // a review it waxes by what the review earned, over the same
                  // time and curve the ticks rise on, so the two read as one
                  // consequence. A rebuild with the same share starts nothing,
                  // and under Reduce Motion it is simply at the new share.
                  tween: Tween<double>(end: recall ?? 0),
                  duration: travel(context, D.census),
                  curve: ease,
                  builder: (BuildContext context, double lit, Widget? _) =>
                      SceneCanvas(
                        // **The landscape is the path** (ADR-0094): every
                        // concept a tree at its temperature, each path a
                        // mountain, what is slipping mist, today's work
                        // lanterns, what is due clouds - composed by the core,
                        // drawn here, and painted in the hour's light behind the
                        // date as well as under it (ADR-0095).
                        scene: view.scene,
                        stageTop: top + _eyebrowRoom,
                        moon: recall == null
                            ? null
                            : Moon(
                                lit: lit,
                                centre: moonAt,
                                radius: _moonRadius,
                              ),
                      ),
                ),
              ),
              // A shade at the very top, so the status bar and the date read on
              // the brightest noon sky: the painting's own zenith, deepened.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top + _eyebrowRoom + 16,
                child: const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[Color(0x40050A1C), Color(0x00050A1C)],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: top + 14,
                left: 0,
                right: 0,
                child: Measured(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: M.margin),
                    child: LayoutBuilder(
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
                          children: [
                            Text(
                              left,
                              style: eyebrow,
                              // A pause, not a symbol: read aloud, the middle
                              // dot is either skipped or named.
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
                  ),
                ),
              ),
              // **The ruler steps aside for the landscape** (ADR-0094). A tick
              // per concept in its temperature and a tree per concept in its
              // temperature are two pictures of one count, and two pictures of
              // one thing fight. The forest is the census now; the legend under
              // it keeps the numbers, and the landscape's spoken line keeps what
              // a screen reader heard from the ruler. With no scene - no path,
              // or a core older than the scene - the ruler is still the horizon.
              if (view.scene.isEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Measured(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: M.margin),
                      child: CensusTicks(census: view.today.census),
                    ),
                  ),
                ),
              // What the landscape holds, for somebody who cannot see it -
              // heard after the date and before the moon, which is the order
              // a sighted reader's eye takes it in.
              if (!view.scene.isEmpty)
                Positioned.fill(
                  top: top + _eyebrowRoom,
                  child: Semantics(
                    image: true,
                    label: _sceneSpoken(view.scene, view.today.census),
                    child: const SizedBox.expand(),
                  ),
                ),
              // What the moon is, for somebody who cannot see it. The picture
              // says it to everybody else, and the legend says the number.
              //
              // **Last in the stack, so it is heard last.** The hero is one
              // node to a screen reader - it is one tap, to the map - and its
              // children are read in paint order: the date and season, the
              // path, the census, then this. Where you are before how much of
              // it you hold. It draws nothing and takes no touch, so being on
              // top changes nothing else.
              if (recall != null)
                Positioned(
                  top: top + _eyebrowRoom + _moonDrop,
                  left: moonAt.dx - _moonRadius,
                  width: _moonRadius * 2,
                  height: _moonRadius * 2,
                  child: Semantics(
                    image: true,
                    label: _moonSpoken(recall),
                    child: const SizedBox.expand(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Between the date and the path's name.
  static const double _gap = 12;

  /// The date, with the solar term beside it **when the whole line fits**
  /// (ADR-0092).
  ///
  /// The term is the first thing to go: the path's name says what the sky is
  /// measured against, and the term is only the season it is measured in. It
  /// goes whole rather than being cut to "AWAKENING OF IN...", because a
  /// season with its last word missing is not a shorter season, it is a
  /// broken label.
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

  /// What a screen reader hears for the landscape: what has grown, what is
  /// slipping, and today's lanterns - the facts the picture is drawn from.
  static String _sceneSpoken(SceneView scene, Map<Heat, int> census) {
    final int trees = scene.trees.length;
    final int grown = scene.trees
        .where((SceneTree t) => t.stage != Heat.unlit)
        .length;
    final int bare = scene.trees
        .where((SceneTree t) => t.stage == Heat.cooling)
        .length;
    final int peaks = scene.peaks.length;
    // The census in words, as the ruler used to say it - the counts behind
    // the trees, whatever the cap on how many are drawn.
    final String counted = <String>[
      for (final Heat h in censusOrder)
        if ((census[h] ?? 0) > 0)
          '${census[h]} ${heatToken(h).word.toLowerCase()}',
    ].join(', ');
    final List<String> parts = <String>[
      'Your landscape: ${peaks == 1 ? 'one mountain for your path' : '$peaks mountains for your paths'}',
      grown == 0
          ? '$trees seeds, nothing grown yet'
          : '$grown of $trees trees grown',
      if (counted.isNotEmpty) counted,
      if (bare > 0) '$bare bare and losing leaves, slipping',
      if (scene.mist > 0) 'mist in the valley',
      if (scene.lanterns > 0)
        '${scene.lanterns} ${scene.lanterns == 1 ? 'lantern' : 'lanterns'} '
            "lit for today's work",
      _skySpoken(scene),
    ];
    return '${parts.join(', ')}.';
  }

  /// The sky in words: the hour it is painted in, and what its clouds are.
  static String _skySpoken(SceneView scene) {
    final String hour = switch (scene.light.phase) {
      SkyPhase.night => 'a night sky',
      SkyPhase.dawn => 'a dawn sky',
      SkyPhase.golden => 'low golden light',
      SkyPhase.day => 'a day sky',
      SkyPhase.dusk => 'a dusk sky',
    };
    if (scene.clouds == 0) return '$hour, clear: nothing is due';
    return '$hour with ${scene.clouds} '
        '${scene.clouds == 1 ? 'cloud' : 'clouds'} for '
        '${scene.due} ${scene.due == 1 ? 'card' : 'cards'} due';
  }

  /// What a screen reader hears for the moon. Rounded to a whole percent, as
  /// the legend draws it, so the two never disagree.
  static String _moonSpoken(double recall) {
    final int percent = (recall * 100).round();
    return percent == 0
        ? 'A new moon: nothing on your path has been answered yet, so there '
              'is nothing yet to recall.'
        : 'The moon is $percent percent lit: you could recall about '
              '$percent percent of what your path covers, right now.';
  }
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

/// The words under the horizon: each temperature present, counted, with its
/// pip — **the word travels with the colour** (I-35).
class _Legend extends StatelessWidget {
  const _Legend({
    required this.census,
    required this.recall,
    this.lanterns = 0,
  });

  /// Today's lanterns (ADR-0094), keyed after the moon: absent at none, like
  /// the lanterns themselves.
  final int lanterns;

  final Map<Heat, int> census;

  /// The moon's share (ADR-0092), keyed last as a small moon and a percent.
  /// **Absent below one percent**: a new moon on day one is a picture of a
  /// beginning, and "00% RECALL" under it would be a zero said out loud.
  final double? recall;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double? r = recall;
    final int percent = r == null ? 0 : (r * 100).round();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => CensusLegend(
        census: census,
        // Measured at the same width the ruler above was, so when one tick
        // stands for several the legend says how many.
        per: Ticks.per(
          box.maxWidth,
          census.values.fold<int>(0, (int a, int b) => a + b),
        ),
        after: <Widget>[
          if (r != null && percent >= 1)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // A little larger than a star's pip, because this one is a
                // shape rather than a hue, and a crescent at six points is a
                // comma.
                MoonPip(size: 9 * drawScale(context)),
                const SizedBox(width: 6),
                Text(
                  '${padded(percent)}% RECALL',
                  style: Typo.instrument.copyWith(color: p.inkSoft),
                ),
              ],
            ),
          if (lanterns > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                LanternPip(size: 11 * drawScale(context)),
                const SizedBox(width: 6),
                Text(
                  '${padded(lanterns)} TODAY',
                  style: Typo.instrument.copyWith(color: p.inkSoft),
                ),
              ],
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

/// The day, planned by the core (ADR-0103).
///
/// **A schedule the reader can read in one pass, and nothing else.** Each row
/// is a block: what, then when and for how long and why, every word of it the
/// core's. No progress through the day, no count of what was done, no ring
/// filling — a plan is a suggestion about time, not a score for keeping it.
///
/// Absent when there is no plan and nothing on the list: day one has the lead
/// and *Next*, and a heading over nothing is not a band. The last row is the
/// door to everything the reader means to do, with or without a date.
class _Day extends StatelessWidget {
  const _Day({required this.view, required this.onReview});

  final CoreView view;

  /// Begins the review, for a review block.
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final DayView day = view.day;
    if (day.isEmpty && view.tasks.open.isEmpty) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    final String? said = day.said;
    final String? moved = view.moved.said;

    return Padding(
      padding: const EdgeInsets.only(top: M.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionLabel('Your day'),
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
          // **On frosted glass, each block marked by its kind** (ADR-0152):
          // a class, study, the gym, the reader's own - the colour beside the
          // word that says it, never alone.
          Frost(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            child: Ledger(
              children: <Widget>[
                for (final DayBlock block in day.blocks) ...<Widget>[
                  AppRow(
                    flat: true,
                    leading: _KindMark(kind: block.kind),
                    title: block.title,
                    // **Where it came from** (ADR-0157), in the core's
                    // words - your timetable, your calendar, a note - so a
                    // block the reader did not put there says who did.
                    subtitle: <String>[
                      ?kindWord(block.kind),
                      clockSaid(block.starts),
                      '${block.minutes} min',
                      ?block.from,
                      block.why,
                    ].join(' · '),
                    subtitleLines: 3,
                    onTap: _open(context, block),
                  ),
                  // Study mode under the study block on now or next (ADR-0128),
                  // once the reader allowed it. Their tap starts it.
                  if (identical(block, _focusable(day)))
                    FocusStartRow(block: block),
                ],
                AppRow(
                  flat: true,
                  leading: HueTile(hue: Hue.coral, glyph: Glyphs.list),
                  title: 'Things to do',
                  subtitle: 'Write one down, or see them all',
                  onTap: () => showTasks(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The study block on now or next that may offer Study mode, if any.
  static DayBlock? _focusable(DayView day) {
    final DateTime now = DateTime.now();
    for (final DayBlock block in day.blocks) {
      final DateTime? ends = block.ends;
      if (block.focus && ends != null && ends.isAfter(now)) return block;
    }
    return null;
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
      _ => null,
    };
  }
}

/// A block's kind as a mark: a short bar in its colour, or nothing for a
/// kind that keeps the ground (a rest, a break, a review).
class _KindMark extends StatelessWidget {
  const _KindMark({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final Color? tint = kindTint(context, kind);
    final double k = drawScale(context);
    return SizedBox(
      width: 4 * k,
      height: 34 * k,
      child: tint == null
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(2 * k),
              ),
            ),
    );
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
    final List<String> said = <String>[
      if (today.mix case final Mix mix) mix.said,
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
      if (opens >= 5) 'opens $opens',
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

/// Ward on Today (ADR-0138): only what it has to offer now.
///
/// **Absent beats empty.** Set up, in the morning and the afternoon, with
/// nothing paused, this draws nothing - the day below is the brief.
class _Ward extends StatelessWidget {
  const _Ward({required this.ward, this.back, this.week = WeekView.none});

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
