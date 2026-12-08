/// You: what have I kept? (ADR-0117, ADR-0139)
///
/// The order is the argument: **a greeting**, the date, and one line from the
/// core saying what is soonest and what waits; then **the Desk** - what the
/// reader wrote, kept and said they would do. The switches are behind the disc
/// at the top right, in Settings, one tap away and out of the way.
///
/// What is deliberately **not** here is a level, a rank, a score, a badge
/// shelf, or a comparison against another person - this product refuses those
/// permanently, and You is the screen where a lesser app would have grown them.
///
/// ## The sky left You (the owner, 21 Oct 2026, Design A)
///
/// It was a short band of the reader's sky with the census ruler under it,
/// and on a new reader's phone it read as grey wire with `237 UNLIT  ONE TICK
/// = 2` under it and `0 of 237 held` - cryptic, and a zero. The sky stays on
/// Today and the Atlas, where it is the subject rather than wallpaper; where
/// the reader stands is Path's to say (ADR-0039). You is greeted instead.
///
/// ## Every word is the core's
///
/// The greeting follows the reader's clock and the line names the soonest
/// dated thing and what waits to be read and done - both answered by Ward
/// (ADR-0138), so the phone and the browser greet one reader alike. No name:
/// there is no account to take one from yet, and a name typed into one phone
/// would be a second, unsynced record of who somebody is.
///
/// ## The disc, in the one corner `mobile-ux` keeps empty
///
/// A top corner is the hardest place on the screen to reach, which is exactly
/// right for Settings: opened a few times a month, never the thing somebody
/// came to You for. Nothing else goes up there.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/hue.dart';
import '../design/glyph.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/health.dart';
import '../sheets/letter.dart' show showLetter;
import '../sheets/life.dart' show showLife;
import '../sheets/money.dart';
import '../sheets/devices.dart';
import '../sheets/note.dart' show showNote;
import '../sheets/page.dart' show showKeptPage;
import '../sheets/party.dart';
import '../sheets/capture.dart';
import '../sheets/settings.dart';
import '../shell/shell.dart';
import '../shell/target.dart';
import 'desk.dart';

/// The fourth destination. Present from the first chosen path (ADR-0071).
class You extends StatelessWidget {
  const You({super.key, required this.view, this.onOpenMap});

  /// Everything the core currently says.
  final CoreView view;

  /// Opens the Atlas. Kept for the shell, which hands every destination the
  /// same doors; You no longer draws the sky that used to open it.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final WardView ward = view.ward;
    final double top = MediaQuery.paddingOf(context).top;
    // The foot holds the capture key alone; the list scrolls clear of it.
    final double foot = Capsule.height * drawScale(context) + 40;

    return Stack(
      children: <Widget>[
        CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Measured(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: M.margin,
                    right: M.margin,
                    top: top + 18,
                    bottom: bottomRoom(context) + foot,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    ward.hello.isEmpty ? 'You' : ward.hello,
                                    style: Typo.hero(
                                      context,
                                    ).copyWith(color: p.ink),
                                  ),
                                  if (ward.date.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Text(
                                      ward.date,
                                      style: Typo.body.copyWith(
                                        color: p.inkSoft,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const _Disc(),
                        ],
                      ),
                      // **One line from the core**: the soonest dated thing,
                      // then what waits to be read and done. Absent on day
                      // one, when the Desk says what gathers here.
                      if (ward.you.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 14),
                        Text(
                          ward.you,
                          style: Typo.body.copyWith(color: p.ink, height: 1.45),
                        ),
                      ],
                      // **Your things first** (ADR-0159): what was kept, by
                      // kind, and the dates found in it that are still
                      // ahead - then the Desk itself, where each opens.
                      const SizedBox(height: M.sectionGap),
                      const SectionLabel('Your things'),
                      _Counts(things: view.things),
                      if (view.things.found.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        _Found(found: view.things.found),
                      ],
                      const SizedBox(height: 24),
                      Desk(view: view),
                      const SizedBox(height: M.sectionGap),
                      // **Timetable** (ADR-0145, ADR-0197): exercise, classes and marks,
                      // one tap from You as well as from Today.
                      WeekRow(started: view.life.started),
                      const SizedBox(height: 10),
                      // **Money** (ADR-0168): the week's spending, logged by
                      // tap or by saying it.
                      MoneyRow(spending: view.spending),
                      const SizedBox(height: 10),
                      // **Food and water** (ADR-0171): today, one tap each.
                      HealthRow(health: view.health),
                      const SizedBox(height: 10),
                      // **A letter from Saekhi** (ADR-0170): the last month,
                      // from the reader's own record, in their tone.
                      LetterRow(letter: view.letter),
                      const SizedBox(height: 10),
                      // **Studying with you** (ADR-0096): a friend, a guardian
                      // or a group, by the reader's choice and on their terms.
                      Frost(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                        child: AppRow(
                          flat: true,
                          leading: HueTile(hue: Hue.teal, glyph: Glyphs.people),
                          title: 'Studying with you',
                          subtitle: 'A friend, a guardian or a group',
                          onTap: () => showParty(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Frost(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                        child: Ledger(
                          children: <Widget>[
                            AppRow(
                              flat: true,
                              title: "Saekhi's voice and the look",
                              onTap: () =>
                                  showSettings(context, at: SettingsGroup.look),
                            ),
                            AppRow(
                              flat: true,
                              title: 'Your devices',
                              onTap: () => showDevices(context),
                            ),
                            AppRow(
                              flat: true,
                              title: 'Your data and backup',
                              onTap: () =>
                                  showSettings(context, at: SettingsGroup.data),
                            ),
                            AppRow(
                              flat: true,
                              title: 'Every setting',
                              onTap: () => showSettings(context),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        // **Add, with its word** (ADR-0178): every way in - say, record,
        // write, photos, scan, a PDF, a thing to do - in the corner the round
        // key held. A circle with a microphone read as voice only; Today's
        // four labelled buttons said so first (ADR-0177).
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ShellFoot(
            child: CapsuleFoot(
              child: Row(
                children: <Widget>[
                  const Spacer(),
                  _AddPill(onTap: () => showCapture(context)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The way to Settings: a 44pt target holding a disc with the person glyph.
///
/// **Ground on ground**, a hairline round it and the glyph in ink: it sits on
/// plain ground now, not on a picture, so it needs no backing to be read.
class _Disc extends StatelessWidget {
  const _Disc();

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final double disc = 38 * k;
    return Semantics(
      button: true,
      label: 'Settings',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => showSettings(context),
        builder: (BuildContext context, bool down, Duration follow) => SizedBox(
          width: 44 * k,
          height: 44 * k,
          child: Center(
            child: Pressed(
              down: down,
              follow: follow,
              child: Container(
                width: disc,
                height: disc,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.pane,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.rim, width: M.hair * 2),
                ),
                child: Glyph(Glyphs.gear, size: 20 * k, color: p.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What was kept, counted by kind (ADR-0159): four panes, each opening its
/// part of the Desk below. The counts are the core's.
class _Counts extends StatelessWidget {
  const _Counts({required this.things});

  final ThingsView things;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    Widget tile(GlyphSpec glyph, String label, int count, DeskPart part) =>
        Expanded(
          child: Semantics(
            button: true,
            label: count == 0 ? '$label, none yet' : '$label, $count',
            excludeSemantics: true,
            child: Pressable(
              onTap: () => openDesk(context, part),
              builder: (BuildContext _, bool down, Duration follow) => Pressed(
                down: down,
                follow: follow,
                child: Frost(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Glyph(glyph, size: 22 * k, color: p.ink),
                      SizedBox(height: 14 * k),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Typo.row.copyWith(color: p.ink),
                            ),
                          ),
                          // **Unknown is not zero, and absent beats empty**
                          // (ADR-0164): four tiles each reading 0 said the
                          // app was empty four times over.
                          if (count > 0)
                            Text(
                              '$count',
                              style: Typo.sub.copyWith(color: p.inkFaint),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            tile(Glyphs.note, 'Notes', things.notes, DeskPart.notes),
            const SizedBox(width: 10),
            tile(Glyphs.window, 'Screenshots', things.pictures, DeskPart.saved),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            tile(
              Glyphs.thread,
              'Links and pages',
              things.links,
              DeskPart.saved,
            ),
            const SizedBox(width: 10),
            tile(Glyphs.page, 'PDFs', things.documents, DeskPart.saved),
          ],
        ),
      ],
    );
  }
}

/// Dates still ahead, found in what was kept (ADR-0159): what, when, and
/// where it was found, each opening the note or the page it came from.
class _Found extends StatelessWidget {
  const _Found({required this.found});

  final List<FoundThing> found;

  @override
  Widget build(BuildContext context) {
    return Frost(
      strong: true,
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
      child: Ledger(
        children: <Widget>[
          for (final FoundThing f in found)
            AppRow(
              flat: true,
              leading: HueTile(hue: Hue.orange, glyph: Glyphs.calendar),
              title: '${f.title} · ${f.said}',
              subtitle: f.from,
              onTap: () {
                if (f.note case final String note) {
                  showNote(context, note);
                } else if (f.capture case final String capture) {
                  showKeptPage(context, capture: capture, title: f.title);
                }
              },
            ),
        ],
      ),
    );
  }
}

/// The labelled way in on You (ADR-0178): a plus and the word, as tall as
/// the capsule it replaced, ink on the surface - not a second accent.
class _AddPill extends StatelessWidget {
  const _AddPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Semantics(
      button: true,
      label: 'Add something: say, record, write, a photo, a scan or a PDF',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) =>
            AnimatedContainer(
              duration: follow,
              height: Capsule.height * k,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: down ? p.surfaceHover : p.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.rule, width: M.hair * 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Glyph(Glyphs.plus, size: 18 * k, color: p.ink),
                  const SizedBox(width: 8),
                  Text(
                    'Add',
                    style: weighted(Typo.body, 600).copyWith(color: p.ink),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}

/// The row on You: the week's money in the core's sentence. It opens the
/// money sheet (`sheets/money.dart`).
class MoneyRow extends StatelessWidget {
  const MoneyRow({super.key, required this.spending});

  final Spending spending;

  @override
  Widget build(BuildContext context) => Frost(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: AppRow(
      flat: true,
      leading: HueTile(hue: Hue.green, glyph: Glyphs.tag),
      title: 'Money this week',
      // Until something is logged or a budget set, what the row is for.
      subtitle: spending.total == 0 && spending.budget == null
          ? 'Log what you spend, by tap or by saying it'
          : spending.said,
      subtitleLines: 2,
      onTap: () => showMoney(context),
    ),
  );
}

/// The door to *Timetable* - exercise, classes and marks - as a row: an
/// invitation until something is set up, the way back in after. Drawn on
/// You; it moved here from Today's old file when Needs you went to Paper.
class WeekRow extends StatelessWidget {
  const WeekRow({super.key, required this.started});

  /// Whether a gym plan or a course has been set up.
  final bool started;

  @override
  Widget build(BuildContext context) => Frost(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: AppRow(
      flat: true,
      leading: HueTile(hue: Hue.teal, glyph: Glyphs.calendar),
      title: started ? 'Timetable' : 'Set up your timetable',
      subtitle: started
          ? 'Exercise, classes and marks'
          : 'Your gym plan and courses: the sessions placed, attendance kept',
      subtitleLines: 2,
      onTap: () => showLife(context),
    ),
  );
}

/// The letter's row on You (ADR-0170), in You's own card until You moves
/// to the paper look with the rest of it (M5): a paper row alone in a stack
/// of cards read as a mistake.
class LetterRow extends StatelessWidget {
  const LetterRow({super.key, required this.letter});

  final Letter letter;

  @override
  Widget build(BuildContext context) => Frost(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: AppRow(
      flat: true,
      leading: HueTile(hue: Hue.violet, glyph: Glyphs.page),
      title: letter.month.isEmpty
          ? 'A letter each month'
          : 'A letter for ${letter.month}',
      subtitle: letter.month.isEmpty
          ? 'Your month, from your own record'
          : letter.opening,
      subtitleLines: 2,
      onTap: () => showLetter(context),
    ),
  );
}
