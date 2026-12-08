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
import '../design/glyph.dart';
import '../design/instrument.dart' show Capsule, CapsuleFoot;
import '../design/kit.dart' show bottomRoom, drawScale;
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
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
    final Paper p = Paper.of(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final WardView ward = view.ward;
    final double gutter = PaperSpace.gutterFor(
      mq.size.width < measure ? mq.size.width : measure,
    );
    // The foot holds the add key alone; the list scrolls clear of it.
    final double foot = Capsule.height * drawScale(context) + 40;

    // **Today's head**, so the three screens' lines sit at the same height:
    // the date, then the core's greeting in the sentence face. Settings is
    // the word in the corner above it, as the redo drawing has it.
    final Widget head = Padding(
      padding: EdgeInsets.fromLTRB(gutter, mq.padding.top + 22, gutter, 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 20),
                child: Padding(
                  // Clear of the word in the corner.
                  padding: const EdgeInsets.only(right: 96),
                  child: Text(
                    ward.date,
                    style: PaperType.small.copyWith(color: p.inkFaint),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Semantics(
                header: true,
                child: Text(
                  ward.hello.isEmpty ? 'You' : ward.hello,
                  style: PaperType.say(context).copyWith(color: p.ink),
                ),
              ),
            ],
          ),
          Positioned(
            top: -12,
            right: -12,
            child: Builder(
              builder: (BuildContext word) => Semantics(
                label: 'Settings',
                button: true,
                excludeSemantics: true,
                child: WordButton(
                  label: 'Settings',
                  onTap: () => showSettings(word),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final Widget body = Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // **One line from the core**: the soonest dated thing, then what
          // waits to be read and done. Absent on day one, when the Desk says
          // what gathers here.
          if (ward.you.isNotEmpty) ...<Widget>[
            const SizedBox(height: PaperSpace.s3),
            Text(ward.you, style: PaperType.body.copyWith(color: p.ink)),
          ],
          // **What is logged, first** (the redo drawing): money and food and
          // water, one tap each.
          const SizedBox(height: PaperSpace.s5),
          const PaperLabel('Log', gutter: 0),
          // **Money** (ADR-0168): the week's spending, logged by tap or by
          // saying it.
          MoneyRow(spending: view.spending),
          // **Food and water** (ADR-0171): today, one tap each.
          HealthRow(health: view.health, rule: false),
          // **Your things** (ADR-0159): what was kept, by kind, and the
          // dates found in it that are still ahead - then the Desk itself,
          // where each opens.
          const SizedBox(height: PaperSpace.s5),
          const PaperLabel('Your things', gutter: 0),
          const SizedBox(height: PaperSpace.s3),
          _Counts(things: view.things),
          if (view.things.found.isNotEmpty) ...<Widget>[
            const SizedBox(height: PaperSpace.s2),
            _Found(found: view.things.found),
          ],
          // **A letter from Saekhi** (ADR-0170): the last month, from the
          // reader's own record, in their tone - something kept for them.
          LetterRow(letter: view.letter),
          const SizedBox(height: PaperSpace.s3),
          Desk(view: view),
          // **Timetable** (ADR-0145, ADR-0197): exercise, classes and marks,
          // one tap from You as well as from Today; and **studying with
          // you** (ADR-0096): a friend, a guardian or a group, by the
          // reader's choice and on their terms.
          const SizedBox(height: PaperSpace.s5),
          const PaperLabel('Timetable and people', gutter: 0),
          WeekRow(started: view.life.started),
          PaperRow(
            title: 'Studying with you',
            titleLines: 2,
            sub: 'A friend, a guardian or a group',
            chevron: true,
            rule: false,
            onTap: (BuildContext row) => showParty(row),
          ),
          const SizedBox(height: PaperSpace.s5),
          // Not "Settings": that is the word at the top, and two things
          // with one name on one screen read as two ways to one place.
          const PaperLabel('Look, devices and data', gutter: 0),
          PaperRow(
            title: "Saekhi's voice and the look",
            titleLines: 2,
            chevron: true,
            onTap: (_) => showSettings(context, at: SettingsGroup.look),
          ),
          PaperRow(
            title: 'Your devices',
            titleLines: 2,
            chevron: true,
            onTap: (BuildContext row) => showDevices(row),
          ),
          PaperRow(
            title: 'Your data and backup',
            titleLines: 2,
            chevron: true,
            onTap: (_) => showSettings(context, at: SettingsGroup.data),
          ),
          PaperRow(
            title: 'Every setting',
            titleLines: 2,
            chevron: true,
            rule: false,
            onTap: (_) => showSettings(context),
          ),
        ],
      ),
    );

    return ColoredBox(
      color: p.ground,
      child: Stack(
        children: <Widget>[
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Measured(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: bottomRoom(context) + foot,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[head, body],
                    ),
                  ),
                ),
              ),
            ],
          ),
          // **Add, with its word** (ADR-0178): every way in - say, record,
          // write, photos, scan, a PDF, a thing to do - in the corner the
          // round key held. A circle with a microphone read as voice only;
          // Today's four labelled buttons said so first (ADR-0177).
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ShellFoot(
              child: CapsuleFoot(
                child: Row(
                  children: <Widget>[
                    const Spacer(),
                    Builder(
                      builder: (BuildContext key) =>
                          _AddPill(onTap: () => showCapture(key)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What was kept, counted by kind (ADR-0159): four cards, each opening its
/// part of the Desk below. The counts are the core's.
class _Counts extends StatelessWidget {
  const _Counts({required this.things});

  final ThingsView things;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double k = drawScale(context);
    Widget tile(GlyphSpec glyph, String label, int count, DeskPart part) =>
        Expanded(
          child: PaperPress(
            squish: true,
            label: count == 0 ? '$label, none yet' : '$label, $count',
            onTap: () => openDesk(context, part),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.sheet,
                borderRadius: BorderRadius.circular(PaperRadius.tile),
                border: Border.all(color: p.hairline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(PaperSpace.tilePad),
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Glyph(glyph, size: 22 * k, color: p.ink),
                      SizedBox(height: PaperSpace.s3 * k),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PaperType.body.copyWith(
                                color: p.ink,
                                fontWeight: FontWeight.w500,
                                fontVariations: const <FontVariation>[
                                  FontVariation('wght', 500),
                                ],
                              ),
                            ),
                          ),
                          // **Unknown is not zero, and absent beats empty**
                          // (ADR-0164): four tiles each reading 0 said the
                          // app was empty four times over.
                          if (count > 0)
                            Text(
                              '$count',
                              style: PaperType.time.copyWith(color: p.inkFaint),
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
            const SizedBox(width: PaperSpace.tileGap),
            tile(Glyphs.window, 'Screenshots', things.pictures, DeskPart.saved),
          ],
        ),
        const SizedBox(height: PaperSpace.tileGap),
        Row(
          children: <Widget>[
            tile(
              Glyphs.thread,
              'Links and pages',
              things.links,
              DeskPart.saved,
            ),
            const SizedBox(width: PaperSpace.tileGap),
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final FoundThing f in found)
        PaperRow(
          title: '${f.title} · ${f.said}',
          titleLines: 2,
          sub: f.from,
          chevron: true,
          onTap: (BuildContext row) {
            if (f.note case final String note) {
              showNote(row, note);
            } else if (f.capture case final String capture) {
              showKeptPage(row, capture: capture, title: f.title);
            }
          },
        ),
    ],
  );
}

/// The labelled way in on You (ADR-0178): a plus and the word, as tall as
/// the capsule it replaced, ink on the sheet - not a second accent.
class _AddPill extends StatelessWidget {
  const _AddPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double k = drawScale(context);
    return PaperPress(
      squish: true,
      label: 'Add something: say, record, write, a photo, a scan or a PDF',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Container(
          constraints: BoxConstraints(minHeight: Capsule.height * k),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: p.sheet,
            borderRadius: BorderRadius.circular(PaperRadius.action),
            border: Border.all(color: p.rule, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Glyph(Glyphs.plus, size: 18 * k, color: p.ink),
              const SizedBox(width: PaperSpace.s2),
              Text(
                'Add',
                style: PaperType.control.copyWith(
                  color: p.ink,
                  fontWeight: FontWeight.w600,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 600),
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

/// The row on You: the week's money in the core's sentence. It opens the
/// money sheet (`sheets/money.dart`), grown from the row.
class MoneyRow extends StatelessWidget {
  const MoneyRow({super.key, required this.spending});

  final Spending spending;

  @override
  Widget build(BuildContext context) => PaperRow(
    title: 'Money this week',
    titleLines: 2,
    // Until something is logged or a budget set, what the row is for.
    sub: spending.total == 0 && spending.budget == null
        ? 'Log what you spend, by tap or by saying it'
        : spending.said,
    subLines: 2,
    chevron: true,
    onTap: (BuildContext row) => showMoney(row),
  );
}

/// The door to *Timetable* - exercise, classes and marks - as a row: an
/// invitation until something is set up, the way back in after.
class WeekRow extends StatelessWidget {
  const WeekRow({super.key, required this.started});

  /// Whether a gym plan or a course has been set up.
  final bool started;

  @override
  Widget build(BuildContext context) => PaperRow(
    title: started ? 'Timetable' : 'Set up your timetable',
    titleLines: 2,
    sub: started
        ? 'Exercise, classes and marks'
        : 'Your gym plan and courses: the sessions placed, attendance kept',
    subLines: 2,
    chevron: true,
    onTap: (BuildContext row) => showLife(row),
  );
}

/// The letter's row on You (ADR-0170): the month it is for, and how it
/// opens.
class LetterRow extends StatelessWidget {
  const LetterRow({super.key, required this.letter});

  final Letter letter;

  @override
  Widget build(BuildContext context) => PaperRow(
    title: letter.month.isEmpty
        ? 'A letter each month'
        : 'A letter for ${letter.month}',
    titleLines: 2,
    sub: letter.month.isEmpty
        ? 'Your month, from your own record'
        : letter.opening,
    subLines: 2,
    chevron: true,
    onTap: (BuildContext row) => showLetter(row),
  );
}
