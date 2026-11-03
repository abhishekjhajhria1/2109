/// Saekhi Horizon on the phone (ADR-0147, plan steps M56 and M06).
///
/// Horizon is the own-key path with Saekhi holding the key. The core builds
/// the same Anthropic request it builds for a reader's own Claude key; this
/// file only says where it goes (the relay the build names) and what stands in
/// for a key (an anonymous install id the relay counts answers against). The
/// relay chooses the model, holds the key and keeps nothing it was asked.
///
/// ## Off unless the build turns it on
///
/// ```text
/// flutter build apk --release \
///   --dart-define=BRAIN_HORIZON_URL=https://saekhi-horizon.<account>.workers.dev
/// ```
///
/// Built without it, Horizon is not offered at all, and neither is *Report
/// this answer*, which sends to the same relay.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'ai.dart';

/// Where the relay is, or empty: no trailing slash.
const String horizonUrl = String.fromEnvironment('BRAIN_HORIZON_URL');

/// Whether this build offers Horizon.
bool get horizonBuilt => horizonUrl.isNotEmpty;

/// The provider id Horizon is kept under, beside the own-key providers.
const String horizonId = 'horizon';

/// What a reader chooses when they choose Horizon. The model is the relay's to
/// pick; `horizon` only fills the field the core requires.
AiSetup get horizonSetup => const AiSetup(
  provider: horizonId,
  dialect: 'anthropic',
  baseUrl: horizonUrl,
  model: horizonId,
);

/// A fresh install id: `hz_` and 128 random bits. Not a secret and not a
/// person: it counts this phone's answers per day, and nothing else.
String mintInstall() {
  final Random random = Random.secure();
  final StringBuffer out = StringBuffer('hz_');
  for (int i = 0; i < 16; i++) {
    out.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return out.toString();
}

/// Why a reader reported an answer, as the relay takes it.
enum ReportReason {
  wrong('wrong', 'It is wrong'),
  harmful('harmful', 'Harmful or unsafe'),
  offensive('offensive', 'Offensive'),
  other('other', 'Something else');

  const ReportReason(this.wire, this.label);

  /// The relay's word.
  final String wire;

  /// What the button says.
  final String label;
}

/// Sends a report of one answer to Saekhi (Play's rule for generative AI: a
/// report from inside the app, without leaving it). True when it was kept.
Future<bool> reportAnswer({
  required String install,
  required ReportReason reason,
  required String answer,
  required String purpose,
  required String provider,
}) async {
  if (!horizonBuilt) return false;
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final HttpClientRequest sending = await client.postUrl(
      Uri.parse('$horizonUrl/v1/report'),
    );
    sending.headers.set('content-type', 'application/json');
    sending.headers.set('x-api-key', install);
    sending.add(
      utf8.encode(
        jsonEncode(<String, Object?>{
          'reason': reason.wire,
          'answer': answer.length > 8000 ? answer.substring(0, 8000) : answer,
          'purpose': purpose,
          'provider': provider,
        }),
      ),
    );
    final HttpClientResponse got = await sending.close().timeout(
      const Duration(seconds: 20),
    );
    await got.drain<void>();
    return got.statusCode == 200;
  } on Object {
    return false;
  } finally {
    client.close();
  }
}
