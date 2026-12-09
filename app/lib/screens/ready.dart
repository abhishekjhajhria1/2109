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
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../sheets/in_the_way.dart';
import '../shell/shell.dart';

/// The section's rows, one offer each, or nothing when nothing is ready -
/// which is most of the day.
class ReadyList extends StatelessWidget {
  const ReadyList({super.key, required this.offers, required this.asks});

  /// What the core has ready, the most pressing first.
  final List<Offer> offers;

  /// The tasks asked about, so *Tell Saekhi* can open the right question.
  final List<AskLine> asks;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (final Offer offer in offers)
        _Offer(key: ValueKey<String>(offer.key), offer: offer, asks: asks),
    ],
  );
}

class _Offer extends StatelessWidget {
  const _Offer({super.key, required this.offer, required this.asks});

  final Offer offer;
  final List<AskLine> asks;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? other = offer.other;
    return PaperEntry(
      lines: <Widget>[
        // Who prepared it, and the quiet way to put it away: a word at the
        // top, out of the way of the answers (ADR-0158) - the one the reader
        // should not hit by accident.
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                offer.helper,
                style: PaperType.small.copyWith(color: p.inkFaint),
              ),
            ),
            WordButton(label: 'Not now', onTap: () => notNow(context, offer)),
          ],
        ),
        Text(
          offer.title,
          style: PaperType.body.copyWith(
            color: p.ink,
            fontWeight: FontWeight.w600,
            fontVariations: const <FontVariation>[FontVariation('wght', 600)],
          ),
        ),
        const SizedBox(height: PaperSpace.s1),
        Text(offer.said, style: PaperType.small.copyWith(color: p.inkSoft)),
      ],
      // **Neither is filled** (ADR-0178): the screen's one filled button is
      // what to do next, and a go-ahead is an answer. The two answers sit
      // side by side, the go-ahead first.
      actions: <Widget>[
        QuietButton(
          label: offer.go,
          onTap: () => goAhead(context, offer, asks: asks),
        ),
        if (other != null)
          QuietButton(
            label: other,
            onTap: () => goAhead(context, offer, asks: asks, other: true),
          ),
      ],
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
  if (!sheetWrite(
    CoreHost.maybeActOn(context),
    (Brain brain) => brain.declineOffer(offer.key),
  )) {
    return;
  }
  Feel.done();
}
