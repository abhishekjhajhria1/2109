/// **Ready for your go-ahead** (ADR-0157).
///
/// Everything Saekhi has prepared and is waiting on one tap for, in one place -
/// in *Needs you*, behind one row on Today, since ADR-0184: a line in a note
/// that says the reader means to do something, a class that ended and is not
/// marked, a task put off three times, a skill falling behind its week, the
/// hours the nights suggest.
///
/// **The list is the core's.** Which offers there are, in what order, who
/// prepared each and every word on them come from `brain_ready_with`; this
/// file draws them and sends the tap back. Nothing is written until the
/// reader taps (rule 4) - *Go ahead* writes the one op the offer stands for,
/// *Not now* writes `OfferDeclined` so it never comes back, and what is in
/// the way of a task opens its question instead of writing anything.
///
/// Each offer is signed by a **helper** - the Planner, the Keeper, the
/// Coach - a role rather than a name, because the owner turned down names
/// for the assistant.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/life.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../sheets/in_the_way.dart';
import '../sheets/life.dart' show Act;
import '../shell/shell.dart';

/// The list, or nothing when nothing is ready - which is most of the day.
class ReadyList extends StatelessWidget {
  const ReadyList({super.key, required this.offers, required this.asks});

  /// What the core has ready, the most pressing first.
  final List<Offer> offers;

  /// The tasks asked about, so *Tell Saekhi* can open the right question.
  final List<AskLine> asks;

  @override
  Widget build(BuildContext context) {
    // **What was answered goes, and the list closes over it** (ADR-0158):
    // the height collapses and what is below rises to meet it - the
    // dismissed whisper's 200 milliseconds - rather than jumping.
    return AnimatedSize(
      duration: travel(context, D.whisperOut),
      curve: ease,
      alignment: Alignment.topCenter,
      child: offers.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: M.sectionGap),
                  SectionLabel(
                    'Ready for your go-ahead',
                    trailing: offers.length > 1 ? '${offers.length}' : null,
                  ),
                  for (final Offer offer in offers) ...<Widget>[
                    _OfferCard(
                      key: ValueKey<String>(offer.key),
                      offer: offer,
                      asks: asks,
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({super.key, required this.offer, required this.asks});

  final Offer offer;
  final List<AskLine> asks;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? other = offer.other;
    return Semantics(
      container: true,
      child: Frost(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Who prepared it, and the quiet way to put it away: a word at
            // the top, out of the way of the answers (ADR-0158).
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    offer.helper,
                    style: Typo.instrument.copyWith(color: p.inkFaint),
                  ),
                ),
                _NotNow(onTap: () => notNow(context, offer)),
              ],
            ),
            Text(
              offer.title,
              style: weighted(Typo.row, 600).copyWith(color: p.ink),
            ),
            const SizedBox(height: 4),
            Text(
              offer.said,
              style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                // Sized to their words, so the answers sit side by side and
                // wrap only when the type is large (an [Act] alone fills its
                // row).
                IntrinsicWidth(
                  // **Soft, not filled** (ADR-0178): the screen's one
                  // filled button is what to do next; a go-ahead is an
                  // answer, said in the accent's colour on a wash of it.
                  child: Act(
                    label: offer.go,
                    soft: true,
                    onTap: () => goAhead(context, offer, asks: asks),
                  ),
                ),
                if (other != null)
                  IntrinsicWidth(
                    child: Act(
                      label: other,
                      onTap: () =>
                          goAhead(context, offer, asks: asks, other: true),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The quiet answer: a word at the card's top, not a button beside the
/// others, because it is the one the reader should not hit by accident.
class _NotNow extends StatelessWidget {
  const _NotNow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: 'Not now',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) =>
            Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                'Not now',
                style: Typo.body.copyWith(color: down ? p.ink : p.inkSoft),
              ),
            ),
      ),
    );
  }
}

/// *Go ahead* on [offer]: writes what it stands for and says so, with a way
/// back when what it made can be taken back. Public for the tests.
void goAhead(
  BuildContext context,
  Offer offer, {
  required List<AskLine> asks,
  bool other = false,
}) {
  // What is in the way writes nothing: it asks.
  if (offer.kind == 'way') {
    for (final AskLine a in asks) {
      if (a.task == offer.task) {
        showWhatsInTheWay(context, a);
        return;
      }
    }
    return;
  }
  final CoreHostState? host = CoreHost.maybeActOn(context);
  final String? id = host?.goAhead(offer.key, other: other);
  Feel.done();
  final ShellScope? shell = ShellScope.maybeOf(context);
  if (id == null || shell == null) return;
  switch (offer.kind) {
    // A task it made: the way back drops that task.
    case 'note':
    case 'practise':
      shell.say?.call(
        'Added to To do.',
        action: 'Undo',
        onAction: () =>
            host?.act((Brain brain) => brain.dropTask('t-$id', DateTime.now())),
      );
    case 'class':
      shell.say?.call(other ? 'Marked missed.' : 'Marked attended.');
    case 'sleep':
      shell.say?.call('Your hours are kept. Change them in Settings.');
    default:
      shell.say?.call('Done.');
  }
}

/// *Not now* on [offer]: never offered again.
void notNow(BuildContext context, Offer offer) {
  CoreHost.maybeActOn(
    context,
  )?.act((Brain brain) => brain.declineOffer(offer.key));
  Feel.done();
}
