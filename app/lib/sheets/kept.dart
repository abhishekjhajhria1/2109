/// The receipt for a link shared from another app (ADR-0102).
///
/// **Kept on the share, receipted here.** The reader chose Saekhi in the system's
/// share sheet - that tap is the explicit action rule 4 asks for - so the link
/// is in the library before this opens, filed against whatever concepts its
/// words named. Asking "keep it?" a second time would be the four taps too
/// many that ADR-0083 took out of the screenshot path. What this sheet offers
/// is what comes *after* keeping: when to be brought back to it.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/reading.dart';
import '../core/view.dart';

import '../design/instrument.dart' show Ledger;
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'caught.dart';
import 'remind.dart';

/// Keeps what another app shared and shows what became of it (ADR-0102).
///
/// The core reads the share: a link comes back with its `CaptureSaved` op,
/// which is appended and then filed against the concepts its words name, the
/// same filing a page saved in the browser gets; words with no link go to the
/// note offer; a link already kept writes nothing. Dart decides none of it.
///
/// **Then its page is fetched and its words kept** (ADR-0115), so it is found
/// by what it says and gains a reading time - unless it is a video.
void keepShared(BuildContext context, String text, String subject) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  if (host == null) return;
  Map<String, dynamic>? answer;
  int filed = 0;
  host.act((Brain brain) {
    final DateTime now = DateTime.now();
    final Object? read = jsonDecode(brain.keepShared(text, subject, now));
    if (read is! Map<String, dynamic>) return;
    answer = read;
    if (read['kind'] == 'link' && read['op'] is Map) {
      brain.append(jsonEncode(read['op']));
      final Object? capture = read['capture'];
      final Object? title = read['title'];
      if (capture is String) {
        filed = brain.fileCapture(
          capture,
          '${title is String ? title : ''} $text',
          now,
        );
      }
    }
  });
  final Map<String, dynamic>? read = answer;
  if (read == null) return;
  final Object? capture = read['capture'];
  final Object? title = read['title'];
  switch (read['kind']) {
    case 'link' when capture is String && title is String:
      final Object? url = read['url'];
      if (read['video'] != true && url is String) {
        unawaited(_readKept(host, capture, url));
      }
      showKept(
        context,
        capture: capture,
        title: title,
        as: KeptAs.saved,
        video: read['video'] == true,
        filed: filed,
      );
    case 'duplicate' when capture is String && title is String:
      showKept(context, capture: capture, title: title, as: KeptAs.already);
    case 'text':
      final Object? words = read['text'];
      if (words is String) {
        showCaught(
          context,
          words,
          heading: 'Keep what you shared?',
          shared: true,
        );
      }
  }
}

/// Fetches the page a link just kept points at, and keeps its words
/// (ADR-0115) - after the receipt is up, so the receipt never waits on the
/// network. A page that does not load stays a bookmark, and nothing is said.
Future<void> _readKept(CoreHostState host, String capture, String url) async {
  final String? html = await fetchPage(url);
  if (html == null || !host.mounted) return;
  host.act(
    (Brain brain) =>
        brain.readPage(capture: capture, html: html, at: DateTime.now()),
  );
}

/// What happened to a shared link.
enum KeptAs {
  /// Kept now.
  saved,

  /// Already in the library; nothing new was written.
  already,
}

/// Shows the receipt.
void showKept(
  BuildContext context, {
  required String capture,
  required String title,
  required KeptAs as,
  bool video = false,
  int filed = 0,
}) {
  showSheet(
    context,
    (BuildContext _) => KeptSheet(
      capture: capture,
      title: title,
      as: as,
      video: video,
      filed: filed,
    ),
  );
}

/// The receipt.
class KeptSheet extends StatelessWidget {
  const KeptSheet({
    super.key,
    required this.capture,
    required this.title,
    required this.as,
    this.video = false,
    this.filed = 0,
  });

  /// The capture it is, or was already.
  final String capture;

  /// What it is called.
  final String title;

  /// Whether this share kept it or found it kept.
  final KeptAs as;

  /// Whether it is a video, which is kept to watch rather than to read.
  final bool video;

  /// How many concepts its words named, and so how many it was filed against.
  final int filed;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String kind = video ? 'to watch' : 'to read';
    final String line = switch (as) {
      KeptAs.already => 'Already in your library. Nothing new was kept.',
      KeptAs.saved when filed == 0 =>
        'Kept $kind. Nothing on your paths names it yet.',
      KeptAs.saved when filed == 1 =>
        'Kept $kind, and filed under one concept it names.',
      KeptAs.saved => 'Kept $kind, and filed under $filed concepts it names.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(as == KeptAs.already ? 'Already kept' : 'Kept'),
        Text(
          title,
          style: weighted(Typo.body, 600).copyWith(color: p.ink),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Text(line, style: Typo.body.copyWith(color: p.inkSoft)),
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Remind me later',
              subtitle: 'Choose when it comes back to you',
              onTap: () {
                final ShellScope shell = ShellScope.of(context);
                shell.dismissTop();
                showRemind(context, capture: capture, title: title);
              },
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Done',
              subtitle: 'It waits in your library',
              onTap: () => ShellScope.of(context).dismissTop(),
            ),
          ],
        ),
      ],
    );
  }
}
