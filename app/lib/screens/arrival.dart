/// Day one, and the reason it was written first.
///
/// This is the screen every single reader sees, and in the previous build it was
/// the last one anybody drew. Part 19, item 4.
///
/// **What the core actually answers on an empty log**, checked rather than
/// assumed (`test/fixtures/day-one.json`):
///
/// - `mapNodes` is `[]`. Not forty-nine unlit stars — *nothing*. So there is no
///   sky on this screen. Drawing one would mean inventing stars that stand for
///   no concept the reader has touched, which is decoration wearing the costume
///   of information.
/// - `roadmap` is empty, because nothing is chosen yet. The app cannot say what
///   to study until it is told what for.
/// - `today.headline` still reads "10 cards due", from the bundled deck. Which
///   is why **`exams.isEmpty` is the only reliable signal for day one** — a card
///   count is not one.
///
/// So the screen has exactly one idea on it and one decision. No tour, no
/// carousel, no "get started" button under a choice that is itself the action.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';

/// The exam picker, as the whole first screen.
class Arrival extends StatelessWidget {
  const Arrival({
    super.key,
    required this.exams,
    required this.names,
    required this.onChoose,
  });

  /// Straight from `brain_exams`. Never a hardcoded list of three — the content
  /// bundle decides which exams exist, and it is updated without an app store
  /// review.
  final List<ExamStanding> exams;

  /// What each exam is called, from the content bundle.
  ///
  /// **Passed in rather than read from the host**, because the camera shoots
  /// this screen standing on its own and a `CoreHost` lookup there is a crash
  /// rather than a photograph.
  final String Function(String) names;

  /// Records an `ExamChosen` op. The shell appends it; this screen only asks.
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    // **Ordered by the name on the row, not by the id behind it.** The core
    // answers in id order, which is right for the core - a stable order is
    // I-2 - and wrong to draw, because the reader is looking at names. At
    // seventeen roadmaps `Theory of DSA` under `dsa` merely sat oddly; at
    // twenty-nine it lands between DevOps and Frontend and the whole list
    // reads as unsorted.
    final List<ExamStanding> ordered = [...exams]
      ..sort((ExamStanding a, ExamStanding b) =>
          names(a.id).toLowerCase().compareTo(names(b.id).toLowerCase()));

    return SafeArea(
      // The bottom inset is spent deliberately below, because the shell has
      // already folded the navigation bar into it. Letting SafeArea eat it here
      // and then adding room again would count it twice.
      bottom: false,
      child: Measured(
        // Centred rather than top-aligned. There is one decision on this screen
        // and nothing under it, and a block pinned to the top with two thirds of
        // the window empty below it reads as a screen that did not finish
        // loading. It still scrolls, because at 200% the block is taller than
        // the window.
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.only(
                  left: M.margin,
                  right: M.margin,
                  top: 32,
                  bottom: bottomRoom(context),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      // Chrome, not a claim about the reader — the core has no
                      // opinion about a question it has not been asked yet.
                      // Every sentence describing this reader comes from the
                      // core; this one describes the app.
                      //
                      // No hardcoded line break: a forced newline plus a natural
                      // wrap gives four ragged lines at 200% on a 360pt phone.
                      'What are you preparing for?',
                      style: Typo.hero(context).copyWith(color: p.ink),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Everything else follows from this. You can add another '
                      'later, and most of it will already be done.',
                      style: Typo.body.copyWith(color: p.inkSoft),
                    ),
                    const SizedBox(height: 28),
                    Panel(
                      children: [
                        for (int i = 0; i < ordered.length; i++) ...[
                          if (i > 0)
                            RowRule(
                              inset: RowRule.forRow(context, hasTile: false),
                            ),
                          AppRow(
                            title: names(ordered[i].id),
                            subtitle: '${ordered[i].concepts} concepts',
                            // No chevron. A chevron promises somewhere deeper to
                            // go; these rows *are* the answer to the question
                            // above them, and the screen has already said so.
                            chevron: false,
                            onTap: () => onChoose(ordered[i].id),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
