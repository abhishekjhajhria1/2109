/// The sentence this product exists to say, on a screen.
///
/// `Session::diagnose` has computed *you are not failing this, you never learned
/// the thing under it* since the beginning. It was exported to WASM and **never
/// put on the FFI**, so the phone could not ask; and no surface drew it. This
/// file is the guard on both halves of that being fixed.
///
/// The old Today drew it, and the tests of that drawing went with the old
/// Today on 7 Dec 2026 (ADR-0195): it had not been on screen since the new
/// Today replaced it on 6 Dec. The concept sheet, the card and the review
/// read the same answer.
///
/// Every answer below is a **literal core answer** in the shape
/// `brain_diagnose` returns, not a mock, because the bug class this has is the
/// surface and the core disagreeing about a field name — which reads as a
/// screen that is simply always empty.
library;


import 'package:constellation/core/answers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// Exactly what the core answers for a reader failing one card with a cold
/// prerequisite under it.
const String _missingFoundation =
    '[{"card":"k-bayes","concept":"quant/stats/bayes","lapses":4,'
    '"missing":["quant/stats/conditional"],"verdict":"missing_foundation"}]';

/// The same reader, failing something with nothing missing underneath.
const String _needsRepetition =
    '[{"card":"k-bayes","concept":"quant/stats/bayes","lapses":4,'
    '"missing":[],"verdict":"needs_repetition"}]';

void main() {
  setUpAll(loadShippedFonts);

  test('a diagnosis parses every field the core sends', () {
    final List<Diagnosis> found = Diagnosis.parseAll(_missingFoundation);
    expect(found, hasLength(1));
    expect(found.first.card, 'k-bayes');
    expect(found.first.concept, 'quant/stats/bayes');
    // `lapses` is a whole number in the JSON, so it decodes as `int`. A bare
    // `as double?` on it is the single most common cause of a grey screen in
    // this app, and this is the assertion that would catch it.
    expect(found.first.lapses, 4);
    expect(found.first.missing, <String>['quant/stats/conditional']);
    expect(found.first.isMissingFoundation, isTrue);
  });

  test('an empty answer is a legitimate one', () {
    expect(Diagnosis.parseAll('[]'), isEmpty);
  });

  test('only a missing foundation is actionable', () {
    expect(
      Diagnosis.parseAll(_needsRepetition).first.isMissingFoundation,
      isFalse,
      reason:
          'needs_repetition is what the review queue is already for; saying it '
          'out loud is telling somebody they are bad at something',
    );
  });
}
