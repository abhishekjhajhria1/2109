/// You: the person, and the switches.
///
/// The order is the argument: your standing, then your rhythm, then how the app
/// looks and speaks, then your data. What is deliberately **not** here is a
/// level, a rank, a score, a badge shelf, or a comparison against another
/// person — this product refuses those permanently, and You is the screen where
/// a lesser app would have grown them.
///
/// ## The sky is the portrait
///
/// The screen is called You and it was ninety percent switches: a census strip,
/// one figure, and then six equally-loud headings over five groups of pills.
/// Nothing on it was *the person*.
///
/// So it opens with **this reader's own sky** — every star a concept they have
/// actually touched, at the temperature the core reports. It is the same
/// drawing Today puts in an 84pt band, given the room to be a portrait instead
/// of a mood, and it is the one place in the app where the picture is of the
/// reader rather than of the syllabus. Nothing about it is invented: an empty
/// sky on day one is an honest empty sky.
///
/// ## The percentage went
///
/// It said `2%` over `of your syllabus held`, and a percentage of a person is a
/// **score** — the thing this file's own header refuses, three lines up from
/// where it was drawn. It is now `3 of 48 held`, which is the same fact, cannot
/// be compared to anybody, and matches how Path states the same quantity
/// (ADR-0039). One number, one spelling, two screens.
///
/// ## Every control says what it sets
///
/// Six segmented pickers sat under two headings with **no labels at all**.
/// *Automatic / Light / Dark* is guessable. *Constellation / Stellar stream*
/// is not — nothing on the screen said it was about the sky, or that there was
/// a sky it applied to. Neither is *Plain / Warm / Roast*, or a row of
/// *10 / 25 / 45 min* with no unit of what.
///
/// That is mystery meat: a control whose meaning is a puzzle, which `taste`
/// names as a failure mode and which this screen had six of. Every one now
/// carries a caption naming what it changes, and the two whose *consequence*
/// is not obvious carry a second line saying what picking it does.
///
/// ## Four groups, not seven
///
/// Every heading was `Typo.title` in the display face, so seven things were
/// equally loud and nothing led. They are now four, and they are grouped by what
/// a thing *is*: what you told us about your life, how the app looks and
/// speaks, and your data. Fewer ideas, in the order somebody would look for
/// them.
///
/// **What arrived is a receipt, not a store.** A system that decides what you
/// see owes you the list of what it decided and a switch to overrule it — so the
/// features that have arrived are shown with the true reason each one did, and a
/// single row turns on everything still waiting. Nothing here is a locked door
/// with a price under it; the earlier design that did that was deleted.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../core/lending.dart';
import '../core/ai.dart';
import '../core/opening.dart';
import '../core/rest.dart';
import '../core/screen.dart';
import '../core/answers.dart';
import '../core/brain.dart';
import '../core/catching.dart';
import '../core/link.dart';
import '../core/party.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/connect.dart';
import '../sheets/exam_day.dart';
import '../sheets/note.dart';
import '../sheets/notes.dart';
import '../sheets/party.dart' show showParty;
import '../sheets/partner.dart' show showPartner;
import '../sheets/roadmaps.dart';
import '../sheets/browser.dart';
import '../sheets/compose.dart';
import '../sheets/share.dart';
import '../sheets/assistant.dart';
import '../sheets/listen.dart';
import '../sheets/speak.dart';
import '../sheets/words.dart';
import '../sheets/yours.dart';
import '../shell/prefs.dart';

/// The fourth destination. Present from day one, once an exam is chosen.
class You extends StatelessWidget {
  const You({super.key, required this.view, this.onOpenMap});

  /// Everything the core currently says.
  final CoreView view;

  /// Opens the Atlas. Null before the map has arrived, and then the portrait is
  /// simply a picture.
  ///
  /// **A door rather than a poster.** The sky here is the reader's own, and the
  /// place to actually explore it is one tap away — Today's band already works
  /// exactly this way, so a sky that did nothing on the one screen it fills
  /// was the odd one out.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TodayView today = view.today;

    final double top = MediaQuery.paddingOf(context).top;
    // A portrait, not a map: tall enough to be a picture of somebody and short
    // enough that the first switch is still reachable without scrolling far.
    // **Never scaled by the reader's type size** — the sky is a picture, and two
    // people at different text sizes must see the same one.
    final double skyHeight = MediaQuery.sizeOf(context).height * 0.22;

    return CustomScrollView(
      slivers: [
        // The reader's own sky, full-bleed and above the safe area, because a
        // portrait that stops at the status bar is a picture in a box. It fades
        // into the ground over its last quarter, which is what lets it be
        // full-bleed with no radius and still not end in a hard edge.
        SliverToBoxAdapter(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenMap,
            child: SizedBox(
              height: skyHeight + top,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SkyView(
                    // The whole path, lit where the reader has been.
                    nodes: view.sky,
                    tuning: SkyTuning.portrait,
                    style: SettingsHost.skyOf(context),
                    fadeBottom: true,
                  ),
                  // The title sits on the picture rather than above it, over a
                  // vignette in the ground's own colour — which is what keeps it
                  // legible on the day a mastered star, the one temperature that
                  // glows, lands directly behind the word. The strip ignores
                  // pointers, so nothing about the sky underneath changes.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Container(
                        padding: EdgeInsets.only(
                          left: M.margin,
                          right: M.margin,
                          top: top + 12,
                          bottom: 22,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              p.ground,
                              p.ground.withValues(alpha: 0),
                            ],
                          ),
                        ),
                        child: Text(
                          'You',
                          style: Typo.hero(context).copyWith(color: p.ink),
                        ),
                      ),
                    ),
                  ),
                ],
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
                bottom: bottomRoom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Standing: the sky counted. Not a claim the surface
                  // composed — and it sits directly under the picture it is
                  // counting, which is the only place it reads as a caption
                  // rather than as a scoreboard.
                  // The sky counted, as the same ruler Today stands on its
                  // horizon (ADR-0054) — one tick per concept, so the two
                  // screens state one quantity in one drawing.
                  CensusTicks(census: today.census),
                  const SizedBox(height: 9),
                  LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints box) =>
                        CensusLegend(
                          census: today.census,
                          per: Ticks.per(
                            box.maxWidth,
                            today.census.values.fold<int>(
                              0,
                              (int a, int b) => a + b,
                            ),
                          ),
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _held(view.roadmap),
                    style: Typo.body.copyWith(color: p.inkSoft),
                  ),
                  const SizedBox(height: 14),
                  // **The portrait's other half.** The sky above is a picture of
                  // this reader and, on a short roadmap with nothing lit, a
                  // third of a screen of grey dust — space that was real and was
                  // not earning it. This is what the space is for: the map as
                  // something that can leave the app, which is the only organic
                  // reach a product refusing streaks and badges is allowed.
                  Ledger(
                    children: <Widget>[
                      AppRow(
                        flat: true,
                        title: 'Share your map',
                        subtitle: 'Drawn on the phone · nothing uploaded',
                        onTap: () => showShareCard(context, view),
                      ),
                    ],
                  ),
                  // **The people you study with** (ADR-0096), under the map
                  // that leaves the app - the other way it reaches a person.
                  // Absent from a build with no party server, rather than a
                  // row that cannot work.
                  _Party(view: view),
                  const SizedBox(height: 34),
                  // **The address for the writing half.** It lived on Today
                  // as well, under the queue, until the instrument pass
                  // (ADR-0054) gave Today one object and moved everything that
                  // is not about the day here — which is where somebody looks
                  // for a thing they know they have.
                  const Heading('What you write'),
                  _Writing(
                    key: const ValueKey<String>('what-you-write'),
                    view: view,
                  ),
                  const SizedBox(height: 34),
                  // Everything the reader has told the app about their own life,
                  // in one group. All three are the same kind of fact — a thing
                  // they state, which the app then has to be honest about — and
                  // they were three separate headings saying so three times.
                  const Heading('Your rhythm'),
                  _Routine(routine: view.routine),
                  // The promise, joined to the record - ADR-0035. Directly
                  // under the control it measures, because a mirror somewhere
                  // else on the screen is a scoreboard.
                  _Kept(kept: view.kept, routine: view.routine),
                  // **The other mirror, beside the first** (ADR-0074). Sleep
                  // is the same kind of fact as the rest of this group: a thing
                  // about the reader's own life that the app then has to be
                  // honest about. It sat under *Your browser* until this pass,
                  // which is where nobody would ever have looked for it.
                  _Sleep(opCount: view.opCount),
                  // **The other signal the day is planned around** (ADR-0103),
                  // beside the nights for the same reason they are here.
                  _ScreenTime(watching: view.watching),
                  const SizedBox(height: 16),
                  // The horizon, and the only thing that gives the outlook on
                  // Today anything to measure against.
                  _ExamDay(view: view),
                  const SizedBox(height: 34),
                  // How the app *presents*, in one group. Theme and sky style
                  // are ways of looking and live in `settings.json`; tone is
                  // said rather than inferred and is an op, because it belongs
                  // in the log beside the sentences it changed. Different
                  // storage, same question from the reader's side.
                  const Heading('Look and voice'),
                  const _Field(label: 'Theme', child: ThemePicker()),
                  const SizedBox(height: 16),
                  const _Field(
                    label: 'The sky',
                    // Names the thing it changes *and* what the other option
                    // does, because "Stellar stream" is a name rather than a
                    // description and nothing else on screen explains it.
                    note:
                        'Stellar stream drifts slowly. Constellation holds '
                        'still.',
                    child: SkyStylePicker(),
                  ),
                  const SizedBox(height: 16),
                  _Field(
                    label: 'How it speaks',
                    note:
                        'Only ever changes the wording, never what gets '
                        'said.',
                    child: _ToneChoice(tone: view.checkIn?.tone ?? 'plain'),
                  ),
                  const SizedBox(height: 16),
                  // **What Today shows, chosen by the reader** (ADR-0081).
                  //
                  // Here rather than on Today itself, and beside tone rather
                  // than beside the switches that stop things: this is the same
                  // kind of statement as *how it speaks* - a reader saying how
                  // the app should present itself - and a control that reshapes
                  // a screen does not belong on that screen, where the first
                  // tap would change what is under the finger.
                  _Composition(composition: view.composition),
                  const SizedBox(height: 34),
                  // **What the app has noticed, beside the switches that stop
                  // it** (ADR-0057): somebody who allowed watching is owed
                  // what the watching found, on the same screen as the way to
                  // turn it off.
                  const Heading('How it learns'),
                  _Learning(
                    usage: view.usage,
                    fit: view.fit,
                    weightFit: view.weightFit,
                  ),
                  const SizedBox(height: 34),
                  // **Directly under what the app works out for itself**, and
                  // the order is the argument again: that section is everything
                  // the core concludes from the log alone, and this one is the
                  // honest admission of where that stops. Until there is a
                  // model of our own, it asks the reader's.
                  const Heading('Your own AI'),
                  const _Assistant(),
                  const SizedBox(height: 34),
                  // **The other direction** (ADR-0089): not this app asking
                  // the reader's AI, but the reader's AI app asking about them.
                  // Directly under it for that reason. Absent from a build
                  // with no connector host, rather than drawn as a row that
                  // cannot work.
                  if (connectHostUrl.isNotEmpty) ...<Widget>[
                    const Heading('In your AI app'),
                    _Connectors(connectors: view.connectors),
                    const SizedBox(height: 34),
                  ],
                  // **What you make elsewhere on the phone** (ADR-0080).
                  //
                  // Directly above the browser, because the two answer the same
                  // question from the reader's side — how does a thing I made
                  // somewhere else get in here — and directly below *Your own
                  // AI* rather than inside *How it learns*, because this is not
                  // the app concluding anything. It is a door.
                  const Heading('What you make elsewhere'),
                  const _Catching(),
                  const SizedBox(height: 34),
                  // **Where what you saved elsewhere comes in** (ADR-0069).
                  // Above the backup rather than below it: one is how this
                  // phone meets the browser every day, the other is what you do
                  // once before changing phones.
                  const Heading('Your browser'),
                  const _Browser(),
                  const SizedBox(height: 34),
                  const Heading('Your data'),
                  _Backup(opCount: view.opCount),
                  const SizedBox(height: 30),
                  _Arrived(ladder: view.ladder),
                  const SizedBox(height: 30),
                  _Roadmaps(view: view),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// How much of the syllabus is held, **as counts and never as a percentage**.
  ///
  /// It used to read `2%` over `of your syllabus held`. A percentage of a person
  /// is a score, and a score is the one thing this screen exists not to grow —
  /// it can be compared, and the moment two of them sit side by side one of them
  /// is losing. Counts say exactly the same thing and cannot.
  ///
  /// Read from `roadmap`, which is where Path reads it, rather than summed from
  /// the census — **one source, so the two screens cannot disagree.** They
  /// happen to agree today because the census covers exactly the syllabus, and
  /// "happens to agree" is how two numbers drift.
  ///
  /// Path states the same quantity the same way (ADR-0039). One number, one
  /// spelling, two screens.
  String _held(RoadmapView roadmap) {
    final int total = roadmap.total;
    if (total <= 0) return 'Your sky fills in as concepts come into scope.';
    final int held = (roadmap.mastery * total).round().clamp(0, total);
    return '$held of $total held';
  }
}

/// Who the reader studies with, alphabetically, and the way to study with
/// somebody new (ADR-0096).
///
/// **A partner row is two fields and no more** (I-40): what the reader calls
/// them, and the day they were last here. Their landscape is a place the
/// reader goes to, a tap away, never drawn on a screen they open anyway. The
/// door - *Study with someone* - is drawn with nobody in the list too: a verb
/// that is a place, like *Write something*, not an empty state asking to be
/// filled.
class _Party extends StatelessWidget {
  const _Party({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Party? party = CoreHost.maybeActOn(context)?.party;
    if (party == null || !party.configured) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: party,
      builder: (BuildContext context, Widget? _) {
        final DateTime now = DateTime.now();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 34),
            const Heading('Studying with you'),
            Ledger(
              children: <Widget>[
                for (final ({String id, String name}) partner
                    in view.party.partners)
                  AppRow(
                    flat: true,
                    title: partner.name,
                    subtitle: _subline(party.person(partner.id), now),
                    onTap: () => showPartner(context, partner.id, partner.name),
                  ),
                AppRow(
                  flat: true,
                  title: 'Study with someone',
                  subtitle: party.signedIn
                      ? 'Show your code, or enter theirs'
                      : 'Sign in with your email, then share a code',
                  onTap: () => showParty(context),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static String? _subline(Person? person, DateTime now) {
    if (person == null) return null;
    if (!person.sharesWithMe) return 'Shares nothing with you';
    final String here = presence(person.seen, now);
    return here.isEmpty ? null : here;
  }
}

/// Your own writing, and the way into it.
///
/// Draws even with nothing written, as one row that is a verb. **That is not a
/// nag** — it is a place, stated once. Nothing counts up, nothing is due, and it
/// says the same thing on the day after a long silence as it does on the day
/// after an evening of writing.
class _Writing extends StatelessWidget {
  const _Writing({super.key, required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<NoteRow> recent = view.notes.take(2).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (recent.isEmpty) ...[
          Text(
            'Anything you write stays on the phone, in your own log.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
          const SizedBox(height: 10),
        ],
        Ledger(
          children: [
            for (final NoteRow note in recent)
              AppRow(
                flat: true,
                title: note.name,
                subtitle: note.isBlank
                    ? 'Empty'
                    : '${note.words} ${note.words == 1 ? "word" : "words"}',
                onTap: () => showNote(context, note.id),
              ),
            AppRow(
              flat: true,
              title: view.notes.isEmpty ? 'Write something' : 'All notes',
              subtitle: _about(view),
              onTap: () => showNotes(context),
            ),
            // **What no syllabus here holds** (ADR-0090): the reader's own
            // topics, each holding the cards they wrote about it.
            AppRow(
              flat: true,
              title: view.yours.isEmpty
                  ? 'A topic of your own'
                  : 'Your own topics',
              subtitle: view.yours.isEmpty
                  ? 'For what no syllabus here holds'
                  : '${view.yours.length} '
                        '${view.yours.length == 1 ? "topic" : "topics"}',
              onTap: () => showYours(context),
            ),
            // **The one thing a phone can do that a browser cannot.** Typing on
            // a phone is bad enough to lose a thought on the way to the
            // keyboard, and a thought spoken lands in the syllabus before the
            // sentence is finished. See `sheets/speak.dart`.
            AppRow(
              flat: true,
              title: 'Say it instead',
              subtitle: 'Held on the phone · nothing kept until you say so',
              onTap: () => showSpeak(context),
            ),
            // The longer form of the same thing: a class, not a sentence.
            // Read on the phone by a model the reader chose to download
            // (ADR-0072).
            AppRow(
              flat: true,
              title: 'Record the room',
              subtitle: 'A lecture or a conversation · read on this phone',
              onTap: () => showListen(context),
            ),
            // **What to find in all of it** (ADR-0104): a forty-minute
            // transcript is a wall, and the three lines that matter are the
            // ones holding the reader's own words.
            AppRow(
              flat: true,
              title: 'Words to listen for',
              subtitle: view.keywords.isEmpty
                  ? 'The lines that hold them, found in what you keep'
                  : view.keywords.join(', '),
              onTap: () => showWords(context),
            ),
          ],
        ),
        // **The way in from outside the app** (ADR-0076). Drawn last because it
        // is about reaching the three rows above rather than being a fourth —
        // and absent on a phone that cannot be asked, rather than offered and
        // then doing nothing.
        const _QuickTile(),
        // **Nogging as the phone's assistant** (ADR-0114): the same way in,
        // from a long press over any app, with the screen's own words.
        const _PhoneAssistant(),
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

/// Capture from the top of the screen, offered once (ADR-0076).
///
/// A Quick Settings tile is one swipe from anywhere on the phone, including
/// over the lock screen — which is the moment this product's capture story is
/// actually about. **The app cannot add it**; it can only ask the system to
/// ask, which is exactly right for something that would otherwise be an app
/// putting a button on somebody's phone uninvited.
///
/// Absent entirely where the platform has no such thing, rather than drawn as a
/// row that cannot work. Android gives no way to ask whether the tile is
/// already there, so the row stays — offering one that exists costs nothing and
/// the system answers without a dialog.
///
/// **And a second tile, *Keep the screen*** (ADR-0112): what is on screen in
/// any app, kept in two taps - the tile, then Android's own *Start*.
class _QuickTile extends StatefulWidget {
  const _QuickTile();

  @override
  State<_QuickTile> createState() => _QuickTileState();
}

class _QuickTileState extends State<_QuickTile> {
  /// Null until the platform has answered. Nothing is drawn in the meantime.
  bool? _offerable;

  /// The tiles the reader said yes to, so each row can stop being an offer.
  final Set<TileKind> _added = <TileKind>{};

  @override
  void initState() {
    super.initState();
    unawaited(
      canOfferTile().then((bool can) {
        if (mounted) setState(() => _offerable = can);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_offerable != true) return const SizedBox.shrink();
    final Palette p = Skin.of(context);

    Future<void> offer(TileKind tile) async {
      final bool yes = await offerTile(tile);
      if (mounted && yes) setState(() => _added.add(tile));
    }

    final List<String> added = <String>[
      if (_added.contains(TileKind.capture)) 'Capture',
      if (_added.contains(TileKind.keep)) 'Keep the screen',
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (added.length < 2)
            Ledger(
              children: <Widget>[
                if (!_added.contains(TileKind.capture))
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: 'Capture from anywhere',
                    subtitle:
                        'Put it in Quick Settings · one swipe, even from the '
                        'lock screen',
                    subtitleLines: 2,
                    onTap: () => offer(TileKind.capture),
                  ),
                if (!_added.contains(TileKind.keep))
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: 'Keep the screen',
                    subtitle:
                        'Put it in Quick Settings · what is on screen in any '
                        'app, kept after Android asks',
                    subtitleLines: 2,
                    onTap: () => offer(TileKind.keep),
                  ),
              ],
            ),
          if (added.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: added.length < 2 ? 8 : 0),
              child: Text(
                '${added.join(' and ')} ${added.length == 1 ? 'is' : 'are'} '
                'in your Quick Settings.',
                style: Typo.caption.copyWith(color: p.inkFaint),
              ),
            ),
        ],
      ),
    );
  }
}

/// Nogging as the phone's assistant (ADR-0114), offered once and said plainly.
///
/// **What it replaces is said before the tap**: a long press of the power
/// button opens whatever assistant the reader chose, usually Gemini, and only
/// one app can answer it. The role is chosen in Android's own setting - the
/// app opens the page, and asks again when it comes back to the front.
///
/// Absent where the platform cannot say, rather than a row that does nothing.
class _PhoneAssistant extends StatefulWidget {
  const _PhoneAssistant();

  @override
  State<_PhoneAssistant> createState() => _PhoneAssistantState();
}

class _PhoneAssistantState extends State<_PhoneAssistant>
    with WidgetsBindingObserver {
  /// Null until the platform has answered, and where it cannot.
  bool? _held;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  /// **The role is given in another app**, so the answer arrives as this one
  /// coming back to the front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _look() async {
    final bool? held = await assistantHeld();
    if (mounted) setState(() => _held = held);
  }

  @override
  Widget build(BuildContext context) {
    final bool? held = _held;
    if (held == null) return const SizedBox.shrink();
    final Palette p = Skin.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: held
          ? Text(
              'Nogging is your assistant. Hold the power button over any app '
              'and it reads what is on screen for you to keep. Change it back '
              'in Settings, Default apps.',
              style: Typo.caption.copyWith(color: p.inkFaint),
            )
          : Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'Make Nogging your assistant',
                  subtitle:
                      'Hold the power button over any app · it reads what is '
                      'on screen, instead of Gemini',
                  subtitleLines: 2,
                  onTap: () => unawaited(chooseAssistant()),
                ),
              ],
            ),
    );
  }
}

/// The two switches over how the app learns, and what it has concluded.
///
/// - **Noticing** is a consent (ADR-0057): off until the reader said yes, and
///   switching it off makes the core forget what it had concluded.
/// - **Adapting** is a preference (ADR-0056): on until switched off, and off
///   returns the plain plan — the one anybody starting today would get.
///
/// The receipt is the core's sentences, drawn as they arrive. Absent for
/// somebody who said no; one plain line for somebody who said yes and for whom
/// nothing has its evidence yet.
class _Learning extends StatelessWidget {
  const _Learning({
    required this.usage,
    required this.fit,
    required this.weightFit,
  });

  final UsageView usage;

  /// How close this reader is to their own forgetting curve (ADR-0017).
  final FitView fit;

  /// The second, larger fit: all twenty-one weights, which needs whole review
  /// chains and so counts cards as well as reviews.
  final WeightFitView weightFit;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field(
          label: 'Notice how I study',
          note:
              'The pause before you check an answer, where you stop, what you '
              'open. Kept on this phone.',
          child: Segmented<bool>(
            options: const <bool>[true, false],
            selected: usage.observing,
            label: (bool on) => on ? 'On' : 'Off',
            onChanged: (bool on) => CoreHost.actOn(
              context,
            ).act((brain) => brain.allowObserving(on, DateTime.now())),
          ),
        ),
        if (usage.observing) ...[
          const SizedBox(height: 12),
          if (usage.noticed.isEmpty)
            Text(
              'Nothing concluded yet.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            )
          else
            for (final String line in usage.noticed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(line, style: Typo.sub.copyWith(color: p.ink)),
              ),
        ],
        // **Why nothing has been personalised yet, as a number.**
        //
        // The forgetting curve is fitted to this reader's own reviews once
        // there are enough of them, and until then everyone is on the
        // population default — which is correct, and was completely
        // unexplained. A count is not a target: it is stated once, it is not
        // drawn as a bar, nothing counts up on screen, and **the line
        // disappears the moment it is reached** rather than turning into a
        // badge for having got there.
        if (usage.adapting && fit.more > 0) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            'Your own forgetting curve is fitted after '
            '${fit.more} more ${fit.more == 1 ? "review" : "reviews"}. '
            'Until then the plan uses the one that fits people in general.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
        // **And the second, larger fit — but only once the first is done.**
        //
        // Two waits stated at once would read as a queue to get through, which
        // is exactly the shape this product refuses. The whole model is fitted
        // long after the curve is, so saying so before the curve exists would
        // be describing something months away to somebody in their first week.
        if (usage.adapting && fit.more == 0 && !weightFit.ready) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            _wholeModelWait(weightFit),
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
        const SizedBox(height: 16),
        _Field(
          label: 'Adapt to how I study',
          note:
              'Off gives the plain plan — the same one anybody starting today '
              'would get.',
          child: Segmented<bool>(
            options: const <bool>[true, false],
            selected: usage.adapting,
            label: (bool on) => on ? 'On' : 'Off',
            onChanged: (bool on) => CoreHost.actOn(
              context,
            ).act((brain) => brain.allowAdapting(on, DateTime.now())),
          ),
        ),
      ],
    );
  }
}

/// One labelled control.
///
/// **A segmented picker with no caption is a puzzle**, and this screen had six
/// of them stacked in two groups. *Automatic / Light / Dark* is guessable;
/// *Constellation / Stellar stream* is not, and nothing else on the screen said
/// what it applied to.
///
/// [note] is for the ones where naming the control is not enough — where a
/// reader would still have to pick one and watch what happened. It says what
/// the choice *does*, in one line, and it is absent where the label already
/// answers that.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.note});

  /// What this control sets.
  final String label;

  /// What picking one does, when that is not obvious from the options.
  final String? note;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final String? note = this.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 7 * k),
          child: Text(
            label.toUpperCase(),
            style: Typo.section.copyWith(color: p.inkFaint),
          ),
        ),
        child,
        if (note != null)
          Padding(
            padding: EdgeInsets.only(left: 4, top: 7 * k),
            child: Text(note, style: Typo.caption.copyWith(color: p.inkFaint)),
          ),
      ],
    );
  }
}

/// When the reader means to work, as days and a time of day.
///
/// **There is no streak here and there will not be one.** This records when
/// somebody is willing to be spoken to (`RoutineSet`, ADR-0015). It is a
/// commitment they set and can change at any time, not a counter the app holds
/// over them, and nothing about it can be *broken* - the worst that happens is
/// that it stops being true and they change it.
///
/// The hour is stored in the reader's own local time, deliberately: "evenings"
/// is a fact about a person's life, not about a moment, and storing it as an
/// instant would make it wrong the first time they travelled.
class _Routine extends StatelessWidget {
  const _Routine({required this.routine});

  final RoutineView routine;

  /// The seven days, in the order a week is read. The wire name is what the
  /// core parses; the letter is all a chip has room for.
  static const List<(String, String)> _week = [
    ('mon', 'M'),
    ('tue', 'T'),
    ('wed', 'W'),
    ('thu', 'T'),
    ('fri', 'F'),
    ('sat', 'S'),
    ('sun', 'S'),
  ];

  /// Times of day rather than a clock. A picker asking for 07:34 asks a
  /// precision nobody has about their own habits, and the core only wants an
  /// hour.
  static const List<(int, String)> _times = [
    (7, 'Morning'),
    (12, 'Midday'),
    (19, 'Evening'),
    (22, 'Night'),
  ];

  /// **25 is here because the core's default is 25.** An option set that does
  /// not contain the default draws a row with nothing selected in it, which
  /// reads as broken rather than as unset — and the reader cannot tell the
  /// difference between "no choice made" and "your choice is missing".
  static const List<(int, String)> _lengths = [
    (10, '10 min'),
    (25, '25 min'),
    (45, '45 min'),
  ];

  void _write(
    BuildContext context, {
    List<String>? days,
    int? hour,
    int? minutes,
  }) {
    final List<String> next = days ?? routine.days;
    if (next.isEmpty) {
      // An empty routine is refused by the core, and rightly: "never" is said by
      // not setting one, not by setting one with no days in it.
      return;
    }
    CoreHost.actOn(context).act(
      (brain) => brain.setRoutine(
        days: next,
        hour: hour ?? routine.hour,
        minutes: minutes ?? routine.minutes,
        at: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Set<String> chosen = routine.days.toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field(
          label: 'Days you mean to work',
          child: Row(
            children: [
              for (int i = 0; i < _week.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _DayChip(
                    letter: _week[i].$2,
                    wire: _week[i].$1,
                    on: chosen.contains(_week[i].$1),
                    onTap: () {
                      final Set<String> next = {...chosen};
                      if (!next.remove(_week[i].$1)) next.add(_week[i].$1);
                      _write(
                        context,
                        days: [
                          for (final (String wire, _) in _week)
                            if (next.contains(wire)) wire,
                        ],
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Field(
          label: 'When, roughly',
          child: Segmented<int>(
            options: [for (final (int h, _) in _times) h],
            selected: routine.hour,
            label: (int h) => _times
                .firstWhere((t) => t.$1 == h, orElse: () => (h, '$h:00'))
                .$2,
            onChanged: (int h) => _write(context, hour: h),
          ),
        ),
        const SizedBox(height: 16),
        _Field(
          label: 'How long you can give it',
          // The one control on this screen whose number the app actually
          // *uses* for something a reader will notice, so it says so.
          note: 'The plan on Today is sized to this.',
          child: Segmented<int>(
            options: [for (final (int m, _) in _lengths) m],
            selected: routine.minutes,
            label: (int m) => _lengths
                .firstWhere((l) => l.$1 == m, orElse: () => (m, '$m min'))
                .$2,
            onChanged: (int m) => _write(context, minutes: m),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          // Absence is said plainly rather than hedged.
          routine.set
              ? 'The app may speak to you then, and not otherwise.'
              : 'Nothing set. Pick the days you mean to work.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// The exam day, and the row that sets it.
///
/// **Nothing on Today's outlook can draw until this is set**, which is why the
/// absence is stated in words rather than left as a blank row. `brain_outlook`
/// answers `has_date: false` and every number in it is zero until a `GoalSet`
/// op exists, and that is the honest answer: a horizon nobody named is not a
/// horizon, and a deadline the app picked for the reader would be a countdown
/// with extra steps.
///
/// **One date, because the core holds one.** `GoalSet` names an exam and the
/// companion keeps the last target regardless of which — so drawing a date per
/// chosen exam would show the same day twice and call it two facts. The row
/// says so instead.
class _ExamDay extends StatelessWidget {
  const _ExamDay({required this.view});

  final CoreView view;

  /// The date as a person writes it. `12 October 2026`, never `12/10` — half
  /// the people who could read this screen would read that as the tenth of
  /// December.
  static String spell(DateTime day) =>
      '${day.day} ${monthNames[day.month - 1]} ${day.year}';

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<ExamStanding> chosen = [
      for (final ExamStanding e in view.exams)
        if (e.chosen) e,
    ];
    // No exam, no sitting. The picker needs one to name in the op, and a reader
    // who has not chosen a syllabus has not got an exam day to give.
    if (chosen.isEmpty) return const SizedBox.shrink();

    final DateTime? day = view.outlook?.day;
    final int days = (view.outlook?.daysLeft ?? 0).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Ledger(
          children: [
            AppRow(
              flat: true,
              title: 'Exam day',
              subtitle: day == null
                  ? 'Not set'
                  // The count is the second half of the line and never the
                  // first: the date is the fact, the days are context. A
                  // number of days on its own, growing more urgent every
                  // morning whether or not the reader did anything, is the
                  // countdown this product refuses.
                  : '${spell(day)} — $days days',
              onTap: () => showExamDay(
                context,
                chosen.first.id,
                view.examName(chosen.first.id),
                current: day,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          day == null
              ? 'Without one, Today cannot say what will have faded by then.'
              : chosen.length > 1
              ? 'One sitting is held. Setting another replaces it.'
              : 'Used only to say what will have faded by then.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// How the companion words what it noticed.
///
/// **Tone changes the wording and never which notice fires.** The evidence is
/// the same in all three; a companion that softened *what* it had seen rather
/// than how it said it would be lying politely, which is worse than being
/// blunt. See ADR-0015.
class _ToneChoice extends StatelessWidget {
  const _ToneChoice({required this.tone});

  /// `plain`, `warm` or `roast`, as the core reports it.
  final String tone;

  static const List<(String, String)> _tones = [
    ('plain', 'Plain'),
    ('warm', 'Warm'),
    ('roast', 'Roast'),
  ];

  @override
  Widget build(BuildContext context) => Segmented<String>(
    options: [for (final (String wire, _) in _tones) wire],
    // Falls back to the first rather than to nothing: the core's own default is
    // plain, and a control with nothing selected in it reads as broken rather
    // than as unset.
    selected: _tones.any((t) => t.$1 == tone) ? tone : 'plain',
    label: (String wire) =>
        _tones.firstWhere((t) => t.$1 == wire, orElse: () => (wire, wire)).$2,
    onChanged: (String wire) => CoreHost.actOn(
      context,
    ).act((brain) => brain.chooseTone(wire, DateTime.now())),
  );
}

/// The two grants over what this app may notice elsewhere on the phone
/// (ADR-0080).
///
/// ## Two switches, never one
///
/// A screenshot and the clipboard are different intrusions — one wants the
/// phone's photo library, the other sees what people paste, which is where
/// passwords live. Saying yes to the first must never say yes to the second,
/// and neither is folded into *noticing how I study*, which a reader may have
/// allowed months ago about something else entirely (ADR-0057).
///
/// ## What is drawn is what this phone can do
///
/// iOS has **no API** by which an app can learn a screenshot was taken outside
/// itself — not restricted, absent. So on an iPhone there is no screenshot row
/// here at all, rather than a switch that would do nothing. Nothing is drawn
/// locked and there is no list of what you cannot have (ADR-0028).
///
/// **Since ADR-0083 Android answers the same**, so the screenshot row is drawn
/// on no phone at all: a screenshot arrives by share, which needs no switch.
/// The branch is kept rather than deleted because it is the host that decides
/// what it can do, and this screen was right to ask.
///
/// ## The order is: the log first, the phone second
///
/// The grant is recorded from this screen, which says in words what will
/// happen, and only then is Android's permission dialog raised. A reader who
/// allows it here and refuses the phone gets a row saying **the phone is not
/// allowing it** — not a silently dead feature, which is what every one of
/// these looks like when it is wired the other way round.
///
/// Withdrawing is one tap and stops the watcher at once. **The system
/// permission is deliberately not revoked with it**: this app cannot revoke a
/// permission, and pretending otherwise would be a lie. The row says where.
class _Catching extends StatefulWidget {
  const _Catching();

  @override
  State<_Catching> createState() => _CatchingState();
}

class _CatchingState extends State<_Catching> {
  Catching? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Catching? host = CoreHost.maybeActOn(context)?.catching;
    if (identical(host, _host)) return;
    _host?.removeListener(_changed);
    _host = host?..addListener(_changed);
  }

  @override
  void dispose() {
    _host?.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // **`maybeOf`, not `of`.** This row is inside a screen the camera
    // photographs standing alone and several tests pump with no core above
    // them, and a `!` on a missing scope is a crash rather than a blank row.
    // It still subscribes, so a grant withdrawn from anywhere redraws this.
    final CatchingView allowed =
        CoreHost.maybeOf(context)?.catching ?? CatchingView.none;
    final Catching? host = _host;

    // No host at all — the camera, a test, a platform with no channel. An app
    // that cannot catch still runs, and this section simply has nothing to say.
    final CatchAbility can = host?.can ?? CatchAbility.none;
    if (!can.screenshot && !can.clipboard) {
      return Text(
        'This phone cannot offer you what you make in other apps.',
        style: Typo.sub.copyWith(color: p.inkSoft),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (can.screenshot) ...<Widget>[
          _Field(
            label: 'Screenshots',
            note:
                'When you screenshot anything, this offers to keep it. '
                'Nothing is read until you say yes.',
            child: Segmented<bool>(
              options: const <bool>[true, false],
              selected: allowed.screenshot,
              label: (bool on) => on ? 'On' : 'Off',
              onChanged: (bool on) => _set(Catch.screenshot, on),
            ),
          ),
          // **Allowed here, refused by the phone.** The one state that would
          // otherwise be a feature that looks on and does nothing.
          if (allowed.screenshot &&
              !(host?.permitted[Catch.screenshot] ?? true))
            _Refused(
              said:
                  'Your phone is not allowing this. Turn on Photos and '
                  'videos for this app in Android settings.',
            ),
          const SizedBox(height: 16),
        ],
        if (can.clipboard)
          _Field(
            label: 'What you copy',
            // Says exactly when it is read, because "the clipboard" sounds
            // like always and neither phone permits that.
            note:
                'Read when you open this app, and at no other time. Neither '
                'phone allows more than that.',
            child: Segmented<bool>(
              options: const <bool>[true, false],
              selected: allowed.clipboard,
              label: (bool on) => on ? 'On' : 'Off',
              onChanged: (bool on) => _set(Catch.clipboard, on),
            ),
          ),
        if (allowed.any) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            // The sentence the whole feature rests on, said where the reader
            // is deciding rather than only in an ADR nobody reads.
            'Nothing is kept until you tap Keep. What you ignore leaves no '
            'trace at all.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ],
      ],
    );
  }

  /// Records the grant, then asks the phone — in that order, always.
  Future<void> _set(String source, bool on) async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    core.act((Brain brain) => brain.allowCatching(source, on, DateTime.now()));

    final Catching? host = _host;
    if (host == null) return;

    if (on) {
      // The dialog comes after the op, so a refusal leaves a grant with a row
      // explaining what the phone did rather than no record of having asked.
      await host.ask(source);
    } else {
      // Turning it off and on again is a reader asking to be shown things
      // afresh, so the last offer is forgotten with it.
      host.forgetLastOffered();
    }
  }
}

/// One line saying the phone is refusing what the reader allowed.
///
/// Not an error and not drawn as one: it is a true statement about where the
/// switch that matters now lives, and the only thing this app can do about it
/// is say so.
class _Refused extends StatelessWidget {
  const _Refused({required this.said});

  final String said;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, top: 7),
    child: Text(
      said,
      style: Typo.caption.copyWith(color: Skin.of(context).inkSoft),
    ),
  );
}

/// The way into the composer (ADR-0081).
///
/// One row, because the choosing is a sheet's worth of rows and putting them
/// inline here would make *Look and voice* the longest section on a screen
/// that is already long.
///
/// **The subtitle is a fact, not a score.** It says whether the reader has
/// changed anything and how much is hidden; it is not a fraction, nothing
/// counts up, and having hidden nothing is not drawn as better than having
/// hidden something.
class _Composition extends StatelessWidget {
  const _Composition({required this.composition});

  final CompositionView composition;

  @override
  Widget build(BuildContext context) => Ledger(
    children: <Widget>[
      AppRow(
        flat: true,
        title: 'What Today shows',
        subtitle: _said(composition),
        onTap: () => showCompose(context),
      ),
    ],
  );

  static String _said(CompositionView c) {
    if (c.isDefault) return 'Everything, in the order it was designed in';

    final int hidden = c.offerable.where((BandChoice b) => !b.wanted).length;
    return switch (hidden) {
      // Chosen, and they chose all of it. Not the same as never having chosen
      // - the log keeps both - but the same screen, so it says the same thing
      // without the word "default", which would be untrue here.
      0 => 'Everything',
      1 => 'One section hidden',
      _ => '$hidden sections hidden',
    };
  }
}

/// One day of the week, on or off.
class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.letter,
    required this.wire,
    required this.on,
    required this.onTap,
  });

  final String letter;
  final String wire;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      selected: on,
      // The letter alone is ambiguous - two Ts and two Ss in a week - and a
      // screen reader gets no help at all from the shape.
      label: wire,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          constraints: BoxConstraints(
            minHeight: (M.touch - 6) * drawScale(context),
          ),
          // **A ring, never a fill** (ADR-0058). Chosen is an ink ring and an
          // ink letter; not chosen is a hairline and a faint one. Shape and
          // weight carry the state, so it survives greyscale (I-35), and a row
          // of seven filled pills is no longer the heaviest thing on the page.
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(R.chip),
            border: Border.all(
              color: on ? p.ink : p.rule,
              width: on ? 1.5 : M.hair * 2,
            ),
          ),
          child: Text(
            letter,
            maxLines: 1,
            style: weighted(
              Typo.label,
              on ? 600 : 500,
            ).copyWith(color: on ? p.ink : p.inkFaint),
          ),
        ),
      ),
    );
  }
}

/// Writing the whole log out as a file the reader owns.
///
/// **This is the answer to "what happens if I drop my phone".** Everything a
/// reader has ever done is in the op log, `brain_export` turns it into one
/// portable archive (ADR-0018), and `brain_import` merges it back on any device
/// without destroying anything — ops carry ids, so importing twice adds nothing
/// the second time.
///
/// It writes to the app's external files directory rather than opening a share
/// sheet, because a share sheet needs a platform channel this app does not have
/// yet. The path is shown because a backup nobody can find is not a backup.
class _Backup extends StatefulWidget {
  const _Backup({required this.opCount});

  /// From the core's snapshot, so this row refreshes with everything else.
  final int opCount;

  @override
  State<_Backup> createState() => _BackupState();
}

class _BackupState extends State<_Backup> {
  String? _wrote;
  String? _failed;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = null;
      _wrote = null;
    });
    try {
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      if (brain == null) throw StateError('the core is not open');
      final String archive = brain.export(DateTime.now());
      // External on Android, so a file manager can reach it; documents
      // everywhere else, where external has no meaning.
      final Directory dir =
          await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final String stamp = DateTime.now()
          .toIso8601String()
          .split('.')
          .first
          .replaceAll(':', '-');
      final File file = File(
        '${dir.path}${Platform.pathSeparator}constellation-$stamp.json',
      );
      file.writeAsStringSync(archive, flush: true);
      if (!mounted) return;
      setState(() => _wrote = file.path);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _failed = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final int ops = widget.opCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Ledger(
          children: [
            AppRow(
              flat: true,
              title: _busy ? 'Saving…' : 'Save a backup',
              // The op count is the honest measure of what a backup contains:
              // the log *is* the history, so this is the whole of it.
              subtitle: switch (ops) {
                0 => 'Nothing has been recorded yet',
                1 => 'Everything you have done — 1 entry',
                _ => 'Everything you have done — $ops entries',
              },
              chevron: false,
              onTap: _busy ? null : _save,
            ),
          ],
        ),
        if (_wrote != null) ...[
          const SizedBox(height: 10),
          Text(
            'Saved to $_wrote',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ],
        if (_failed != null) ...[
          const SizedBox(height: 10),
          Text(
            'The backup could not be written. $_failed',
            style: Typo.caption.copyWith(color: p.inkSoft),
          ),
        ],
      ],
    );
  }
}

/// The way to the browser on the same network.
///
/// One row, and it says which of the two states it is in: nothing paired, or
/// how many browsers are. The work is in the sheet, because pairing is a thing
/// a reader does once and then never thinks about again.
class _Browser extends StatelessWidget {
  const _Browser();

  @override
  Widget build(BuildContext context) {
    final List<PairedBrowser> paired =
        CoreHost.maybeActOn(context)?.link?.keeper.paired ??
        const <PairedBrowser>[];
    return Ledger(
      children: <Widget>[
        AppRow(
          flat: true,
          title: paired.isEmpty ? 'Pair a browser' : 'Your browser',
          subtitle: switch (paired.length) {
            0 => 'What you save while reading arrives here',
            1 => paired.first.name,
            _ => '${paired.length} browsers',
          },
          onTap: () => showBrowser(context),
        ),
      ],
    );
  }
}

/// The two connectors (ADR-0089), each its own switch.
///
/// The sublines say what each lends, in the reader's words, before anything is
/// on: a row that only says "off" would ask somebody to open it to find out
/// what they would be agreeing to.
class _Connectors extends StatelessWidget {
  const _Connectors({required this.connectors});

  final ConnectorsView connectors;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ledger(
          children: <Widget>[
            for (final String which in connectorNames)
              AppRow(
                flat: true,
                title: connectorTitle(which),
                subtitle: connectors.open(which)
                    ? 'On · an AI app you connected can read it'
                    : which == 'studied'
                    ? 'Paths and how you stand · never the course itself'
                    : 'Your notes, and saved pages by title',
                onTap: () => showConnector(context, which),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Ask Claude, ChatGPT or another AI app about your studying. Nothing '
          'is shared until you turn one on, and each is its own switch.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// Where the AI comes from, and whose key pays for it (ADR-0070).
///
/// Absent from nothing and loud in nothing: a row that says what it is, and
/// says the honest thing about why it exists — this app has no model of its
/// own yet, so it asks the reader's.
/// What is still missing before the whole model can be fitted, in words.
///
/// **Two ways to be short, and they need different advice.** Missing reviews
/// means keep going. Missing *cards* means keep going will not work: a review
/// chain stops at its cap, so a reader grinding thirty cards can answer them
/// for a year and never arrive. Telling them to keep reviewing would be false
/// advice delivered with a number attached, which is the worst kind.
String _wholeModelWait(WeightFitView fit) {
  const String tail =
      ' Until then the plan uses the schedule that fits people in general.';

  if (fit.needsMoreCards) {
    return 'The rest of your model is fitted once you are working on '
        '${fit.cardsNeeded} cards rather than ${fit.cards} — it needs variety '
        'more than repetition now.$tail';
  }
  if (fit.moreCards > 0) {
    return 'The rest of your model is fitted after ${fit.moreReviews} more '
        '${fit.moreReviews == 1 ? "review" : "reviews"}, across at least '
        '${fit.cardsNeeded} cards.$tail';
  }
  return 'The rest of your model is fitted after ${fit.moreReviews} more '
      '${fit.moreReviews == 1 ? "review" : "reviews"}.$tail';
}

class _Assistant extends StatelessWidget {
  const _Assistant();

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final AiSetup? setup = CoreHost.maybeActOn(context)?.assistant?.setup;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: setup == null ? 'Bring your own AI' : 'Your own AI',
              subtitle: setup == null
                  ? 'Until this app has a model of its own, it asks yours'
                  : '${setup.provider} · ${setup.model}',
              onTap: () => showAssistant(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // **Where it actually appears**, which nothing else on the screen says.
        // The assistant is deliberately not a chat box — it is offered on the
        // two things it can be grounded in — and a feature with no front door
        // needs its two doors naming, or a reader sets a key up and then never
        // finds the thing they paid for.
        Text(
          setup == null
              ? 'With a key, two things gain a line you can ask for: a concept '
                    'you have open, and something you saved that has come back '
                    'as a task. Nothing is ever asked without a tap.'
              : 'Offered on a concept you have open, and on something you '
                    'saved that has come back as a task. Nothing is asked '
                    'without a tap, and an answer you paid for is kept.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}

/// What this reader's nights did to what they remembered (ADR-0073).
///
/// **Absent entirely on a phone with no health store**, rather than drawn as a
/// row that cannot work — the same rule the rest of this screen follows. And
/// silent until the core has enough of both kinds of night to compare, which
/// for somebody who sleeps well is forever.
///
/// Nothing read here is stored. The nights are fetched, handed to the core to
/// answer one question, and dropped.
///
/// **And on a log too short to hold a finding, the health store is never woken
/// at all** (ADR-0074). Three platform calls, sixty days of sleep sessions and
/// a core call, on every cold start, to be told `null` — that is what every new
/// reader was paying for a row they cannot see yet.
class _Sleep extends StatefulWidget {
  const _Sleep({required this.opCount});

  /// How much is in the log, from the same snapshot everything else reads.
  final int opCount;

  @override
  State<_Sleep> createState() => _SleepState();
}

class _SleepState extends State<_Sleep> {
  final Rest _rest = Rest();
  RestFinding? _found;
  bool _looked = false;

  /// Whether the store has been asked, in flight or not — so the floor being
  /// crossed mid-session cannot start a second look over the first.
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _rest.addListener(_changed);
    _maybeLook();
  }

  @override
  void didUpdateWidget(_Sleep old) {
    super.didUpdateWidget(old);
    // The log crossed the floor while this screen was open. Waiting for the
    // next launch to notice would hold a row back for a day for no reason.
    _maybeLook();
  }

  void _maybeLook() {
    if (_asked || !Rest.couldSayAnything(widget.opCount)) return;
    _asked = true;
    unawaited(_look());
  }

  @override
  void dispose() {
    _rest.removeListener(_changed);
    _rest.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    await _rest.look();
    if (!mounted) return;
    setState(() => _looked = true);
    if (_rest.allowed) await _read();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (_rest.allowed && _found == null) unawaited(_read());
  }

  Future<void> _read() async {
    final List<Night> nights = await _rest.nights();
    if (!mounted) return;
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return;
    final RestFinding? found = RestFinding.parse(
      brain.rested(Rest.encode(nights), DateTime.now()),
    );
    if (!mounted) return;
    setState(() => _found = found);
  }

  @override
  Widget build(BuildContext context) {
    // A phone without Health Connect gets no row at all. A row that cannot
    // work is a list of what you cannot have.
    if (!_looked || _rest.store != HealthStore.available) {
      return const SizedBox.shrink();
    }

    final Palette p = Skin.of(context);
    final String? said = _found?.said;

    // Sits in *Your rhythm* now, so it keeps the same air above it that the
    // record of kept days does — the two are the same kind of statement and
    // should read as a pair rather than as a row that wandered in.
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: switch ((_rest.allowed, said)) {
        (false, _) => Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: 'What your nights cost you',
              subtitle: 'Reads sleep only · nothing about it is kept',
              onTap: () => unawaited(_rest.ask()),
            ),
          ],
        ),
        (true, null) => Text(
          'Not enough nights yet to say anything about sleep.',
          style: Typo.sub.copyWith(color: p.inkFaint),
        ),
        (true, final String line) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(line, style: Typo.body.copyWith(color: p.ink, height: 1.55)),
            const SizedBox(height: 6),
            Text(
              'Your own reviews, against your own nights. Nothing is stored.',
              style: Typo.caption.copyWith(color: p.inkFaint),
            ),
          ],
        ),
      },
    );
  }
}

/// Today's screen time, given to the plan (ADR-0103 section 4).
///
/// **Two switches, and this row is honest about both.** The one drawn here is
/// the log's — `WatchingAllowed`, the grant that has always meant signals from
/// outside the app. The other is Android's *Usage access*, which only the
/// system's own screen can turn on; when the reader has said yes here and the
/// phone has not, the row says where the switch that matters now lives.
///
/// Absent on a phone that cannot report screen time at all, rather than a
/// switch that does nothing.
class _ScreenTime extends StatefulWidget {
  const _ScreenTime({required this.watching});

  /// Whether the log holds the grant.
  final bool watching;

  @override
  State<_ScreenTime> createState() => _ScreenTimeState();
}

class _ScreenTimeState extends State<_ScreenTime> with WidgetsBindingObserver {
  /// Whether this phone can be asked. Null until it has been.
  bool? _can;
  bool _granted = false;
  int? _minutes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  @override
  void didUpdateWidget(_ScreenTime old) {
    super.didUpdateWidget(old);
    if (old.watching != widget.watching) unawaited(_look());
  }

  /// **Usage access is switched in another app**, so the answer arrives as
  /// this one coming back to the front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _look() async {
    final ScreenTime? screen = CoreHost.maybeActOn(context)?.screen;
    if (screen == null) {
      if (mounted) setState(() => _can = false);
      return;
    }
    final bool can = await screen.available();
    final bool granted = can && await screen.granted();
    // Read only with the grant in the log as well as the phone's.
    final int? minutes = granted && widget.watching
        ? await screen.today()
        : null;
    if (!mounted) return;
    setState(() {
      _can = can;
      _granted = granted;
      _minutes = minutes;
    });
  }

  /// Records the grant first, then sends the reader to the system's switch —
  /// the order catching uses, so a refusal there still leaves a record here.
  Future<void> _set(bool on) async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    core.act((Brain brain) => brain.allowWatching(on, DateTime.now()));
    if (on && !_granted) await core.screen.ask();
    unawaited(core.sense());
  }

  @override
  Widget build(BuildContext context) {
    if (_can != true) return const SizedBox.shrink();
    final int? minutes = _minutes;
    final String note = widget.watching && _granted && minutes != null
        ? '${_spoken(minutes)} on screens today. Only the total is read, and '
              'nothing is kept.'
        : 'After a long day on screens, the plan starts with a rest away from '
              'them. Only today’s total is read — never which apps '
              '— and nothing is kept.';

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Field(
            label: 'Screen time',
            note: note,
            child: Segmented<bool>(
              options: const <bool>[true, false],
              selected: widget.watching,
              label: (bool on) => on ? 'On' : 'Off',
              onChanged: (bool on) => unawaited(_set(on)),
            ),
          ),
          if (widget.watching && !_granted) ...<Widget>[
            const _Refused(
              said:
                  'Your phone is not allowing this yet. Turn on Usage access '
                  'for Nogging in Android settings.',
            ),
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: 'Open Usage access',
                  subtitle: 'The system’s own switch',
                  onTap: () => unawaited(
                    CoreHost.maybeActOn(context)?.screen.ask(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// "45 minutes", "3 hours and 10 minutes".
  static String _spoken(int minutes) {
    if (minutes < 60) return '$minutes minutes';
    final int hours = minutes ~/ 60;
    final int rest = minutes % 60;
    final String h = hours == 1 ? 'An hour' : '$hours hours';
    return rest == 0 ? h : '$h and $rest minutes';
  }
}

/// The receipt: what has arrived, most recent first, each with the reason it
/// did, and one row that turns on everything still waiting.
class _Arrived extends StatelessWidget {
  const _Arrived({required this.ladder});

  final List<LadderRung> ladder;

  @override
  Widget build(BuildContext context) {
    // Arrived, newest first. Without a per-feature arrival time the ladder's own
    // position is the honest proxy — later rungs became relevant later — so it
    // is stated as a proxy and not dressed up as a timeline.
    final List<LadderRung> arrived = [
      for (final LadderRung r in ladder)
        if (r.arrived) r,
    ]..sort((a, b) => b.position.compareTo(a.position));

    final bool anyWaiting = ladder.any((LadderRung r) => !r.arrived);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('What arrived'),
        if (arrived.isEmpty && !anyWaiting)
          Text(
            'Nothing has been held back.',
            style: Typo.body.copyWith(color: Skin.of(context).inkSoft),
          )
        else
          Ledger(
            children: [
              for (final LadderRung rung in arrived)
                AppRow(
                  flat: true,
                  title: _featureName(rung.feature),
                  subtitle: _receipt(rung),
                  // A receipt is read, not followed. No arrow, no tap — the
                  // feature already lives wherever it lives.
                  chevron: false,
                ),
              if (anyWaiting)
                AppRow(
                  flat: true,
                  title: 'Turn everything on',
                  subtitle: 'Reveal every feature now, without waiting for it.',
                  chevron: false,
                  onTap: () => _enableAll(context),
                ),
            ],
          ),
      ],
    );
  }

  /// Enables every feature not already here, in one op-batch and one re-read.
  /// This is the switch that discharges the obligation: nothing on the ladder
  /// gates anything, and a reader may say so all at once.
  void _enableAll(BuildContext context) {
    final DateTime now = DateTime.now();
    CoreHost.actOn(context).act((brain) {
      for (final LadderRung r in ladder) {
        if (!r.arrived) brain.enableFeature(r.feature, now);
      }
    });
  }

  /// Why a feature arrived, in a phrase. When the reader switched it on early,
  /// the receipt says so rather than inventing a trigger it never met.
  static String _receipt(LadderRung r) {
    if (r.enabled && !r.met) return 'Turned on by you';
    return switch (r.needs) {
      'captures_saved' => 'After saving ${r.count} things',
      'highlights_made' => 'After ${r.count} highlights',
      'cards_reviewed' =>
        r.count == 1 ? 'After your first review' : 'After ${r.count} reviews',
      'concepts_lit' => 'After lighting ${r.count} concepts',
      'same_card_failed' => 'After a card slipped ${r.count} times',
      'something_cooling' => 'When something began to cool',
      'inbox_unread' => 'When ${r.count} were waiting unread',
      'videos_saved' => 'After saving ${r.count} videos',
      'notes_written' => 'After your first note',
      'active_days' => 'After ${r.count} active days',
      // **The count, not a hardcoded 'second'.** Two rungs use this trigger
      // now — the map at one roadmap and subject filters at two — and the
      // wording said "with a second exam" for both, so the map's receipt named
      // a condition the reader had not met.
      'exams_chosen' =>
        r.count <= 1 ? 'After choosing a roadmap' : 'With a second roadmap',
      _ => 'Available now',
    };
  }

  /// A feature id as a reader would read it. A fixed vocabulary, like the exam
  /// names — the core sends the id and holds no display string for it.
  static String _featureName(String id) => switch (id) {
    'highlighting' => 'Highlighting',
    'flashcards' => 'Flashcards',
    'review_queue' => 'Review queue',
    'map' => 'The map',
    'roadmap_lens' => 'Roadmap lens',
    'prerequisite_diagnosis' => 'Prerequisite diagnosis',
    'decay_view' => 'Decay view',
    'triage_tools' => 'Triage tools',
    'watch_queue' => 'Watch queue',
    'linking' => 'Linking',
    'progress_over_time' => 'Progress over time',
    'subject_filters' => 'Subject filters',
    'free_recall' => 'Free recall',
    'overlap_view' => 'Overlap view',
    _ => id,
  };
}

/// The way in to the roadmaps, and what is chosen right now.
///
/// **A row rather than the list.** There are thirty-seven roadmaps; drawn out in
/// full they were the longest thing on the screen by a wide margin, and they sat
/// at the bottom of a settings page where nobody scrolls to browse. A screen
/// does not get better by having more of everything on it.
///
/// So the row says what is chosen — which is the fact somebody opening You
/// actually wants — and opens the full list as a sheet, where it has the whole
/// window and the same shelves the picker uses.
class _Roadmaps extends StatelessWidget {
  const _Roadmaps({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final List<ExamStanding> chosen = <ExamStanding>[
      for (final ExamStanding e in view.exams)
        if (e.chosen) e,
    ];
    final List<String> names =
        chosen.map((ExamStanding e) => view.examName(e.id)).toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Heading('Roadmaps'),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: names.isEmpty ? 'Nothing chosen' : names.join(' · '),
              // The count is the *other* roadmaps, not all of them: the row
              // above already names what is chosen, and "37 more" is the number
              // that answers what tapping does.
              subtitle: _more(view.exams.length - chosen.length),
              onTap: () => showRoadmaps(context, view),
            ),
          ],
        ),
      ],
    );
  }

  String _more(int rest) => switch (rest) {
    <= 0 => 'The only one there is',
    1 => '1 more to add',
    _ => '$rest more to add',
  };
}

/// What the routine came to — the promise joined to the record (ADR-0035).
///
/// **This is the one thing in the app that measures the reader**, and every
/// decision in it is about making that a mirror rather than a scoreboard:
///
/// - **Nothing is drawn until there is something true to say.** No routine, or
///   a routine set too recently for a single occasion to have come round, and
///   this renders nothing at all. A `0 of 0` in front of somebody who never
///   promised anything is an accusation, and an empty progress bar is the same
///   accusation with a shape.
/// - **The split, not the total.** "4 of 8" alone is a scold. "4 of 8, and
///   never once on a Wednesday" is a fact with an obvious next move.
/// - **The move is offered.** The only action here *removes* a day from the
///   promise. A promise made smaller is a promise made true, and it is the
///   opposite of a nag — every other app in this category escalates, and
///   escalation is what teaches people to turn notifications off.
///
/// There is deliberately no bar, no ring and no percentage. All three read as
/// completion, and a distribution is not a completion.
class _Kept extends StatelessWidget {
  const _Kept({required this.kept, required this.routine});

  final KeptView? kept;
  final RoutineView routine;

  /// A weekday as the reader reads it, from the wire word the core sends.
  static const Map<String, String> _named = <String, String>{
    'mon': 'Monday',
    'tue': 'Tuesday',
    'wed': 'Wednesday',
    'thu': 'Thursday',
    'fri': 'Friday',
    'sat': 'Saturday',
    'sun': 'Sunday',
  };

  /// Drops one day from the routine, keeping everything else exactly as it is.
  void _drop(BuildContext context, String day) {
    final List<String> left = [
      for (final String kept in routine.days)
        if (kept != day) kept,
    ];
    // The core refuses an empty routine, and rightly — "never" is said by
    // turning every day off, which is a different act from this one. Dropping
    // the last remaining day would be that act by accident.
    if (left.isEmpty) return;
    CoreHost.maybeActOn(context)?.act(
      (brain) => brain.setRoutine(
        days: left,
        hour: routine.hour,
        minutes: routine.minutes,
        at: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KeptView? k = kept;
    if (k == null || !k.tested) return const SizedBox.shrink();
    final Palette p = Skin.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Figure(
            value: '${k.kept} of ${k.asked}',
            label: 'kept, over the last four weeks',
          ),
          const SizedBox(height: 12),
          // Each day the promise names, with its own count. Wrapped rather than
          // laid out in a row: at 200% type a seven-day promise is wider than
          // any phone, and a row would clip the last day silently.
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final DayKept day in k.byDay)
                Text(
                  '${_named[day.day] ?? day.day} ${day.kept}/${day.asked}',
                  style: Typo.caption.copyWith(
                    // The days they never manage are not shouted at in red.
                    // They are simply quieter, and named underneath.
                    color: day.kept == 0 ? p.inkFaint : p.inkSoft,
                  ),
                ),
            ],
          ),
          for (final String day in k.never) ...[
            const SizedBox(height: 14),
            // **The action is the title**, because the row is a tap and a
            // tappable row says what it does. Leading with the failure would
            // make the app's one offer of help read as its one telling-off.
            // Both lines are short enough to survive `AppRow` truncating to a
            // single line at 200% type - the row is where a long sentence gets
            // silently eaten.
            AppRow(
              flat: true,
              title: 'Drop ${_named[day] ?? day}',
              subtitle: 'Never once managed, in four weeks',
              onTap: () => _drop(context, day),
            ),
          ],
        ],
      ),
    );
  }
}
