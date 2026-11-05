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
import '../design/atmosphere.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/life.dart' show Act, showLife;
import '../sheets/capture.dart';
import '../sheets/settings.dart';
import '../shell/shell.dart';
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
        // First light at the top of the page (ADR-0152).
        const Positioned(top: 0, left: 0, right: 0, child: SunriseWash()),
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
                      const SizedBox(height: 18),
                      // **Your week** (ADR-0145): exercise, classes and marks,
                      // one tap from You as well as from Today.
                      Act(
                        label: 'Your week: exercise, classes, marks',
                        onTap: () => showLife(context),
                      ),
                      const SizedBox(height: 24),
                      Desk(view: view),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        // **The same key in the same corner as on Today** (ADR-0074, ADR-0117):
        // the way to write, say or record is never hunted for.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ShellFoot(
            child: CapsuleFoot(
              child: Row(
                children: <Widget>[
                  const Spacer(),
                  CaptureKey(onTap: () => showCapture(context)),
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
                  color: p.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.rule, width: M.hair),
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
