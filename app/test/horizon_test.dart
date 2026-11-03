// Saekhi Horizon on the phone (ADR-0147): what stands in for a key, and what
// a reader chooses when they choose it.

import 'package:constellation/core/horizon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an install id is the relay\'s shape, and never twice the same', () {
    final RegExp shape = RegExp(r'^hz_[0-9a-f]{32}$');
    final Set<String> minted = <String>{
      for (int i = 0; i < 200; i++) mintInstall(),
    };
    expect(minted.length, 200);
    expect(minted.every(shape.hasMatch), isTrue);
  });

  test('Horizon speaks the Anthropic shape at the build\'s address', () {
    expect(horizonSetup.provider, 'horizon');
    expect(horizonSetup.dialect, 'anthropic');
    expect(horizonSetup.baseUrl, horizonUrl);
    // A test build names no relay, so nothing offers Horizon or a report.
    expect(horizonBuilt, horizonUrl.isNotEmpty);
  });

  test('every reason a reader can give has the relay\'s word', () {
    expect(
      ReportReason.values.map((ReportReason r) => r.wire).toSet(),
      <String>{'wrong', 'harmful', 'offensive', 'other'},
    );
  });
}
