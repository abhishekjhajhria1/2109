/// Fetching a kept link's page, once, so the core can keep its words
/// (ADR-0115).
///
/// **The share is the asking.** The reader chose Nogging in the system's share
/// sheet a moment ago (ADR-0102), and fetching the page is what their browser
/// did a moment before that - so this asks nothing more. It runs only after a
/// link is kept, never for one kept already, and never for a video, whose page
/// holds no words that are the video.
///
/// **Dart fetches; the core reads.** What comes back is HTML, handed to
/// `brain_capture_read_op` whole: which words are the article and which are
/// the navigation is decided once, in `page.rs`, the same on every surface.
///
/// **Every failure is the same failure: the link stays a bookmark.** No
/// network, a login wall, a page that is all script, a PDF - each answers null
/// and nothing is said, because the link was kept either way and the reader
/// has nothing to do about it.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// How long a page may take to start answering, and to finish.
const Duration _patience = Duration(seconds: 12);

/// The most of a page fetched. Past this a page is mostly script and the core
/// keeps at most 60,000 characters of its words anyway.
const int _tooBig = 3 * 1024 * 1024;

/// The page at [address] as HTML, or null for anything that is not one.
///
/// [client] is for a test; the app makes one per fetch and closes it.
Future<String?> fetchPage(String address, {HttpClient? client}) async {
  final Uri? uri = Uri.tryParse(address.trim());
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
    return null;
  }
  if (uri.host.isEmpty) return null;
  final HttpClient http =
      client ??
      (HttpClient()
        ..connectionTimeout = _patience
        // A browser's word for itself, then this app's: some hosts answer a
        // client they do not recognise with an empty page.
        ..userAgent = 'Mozilla/5.0 (Linux; Android) Nogging/1');
  try {
    final HttpClientRequest req = await http.getUrl(uri).timeout(_patience);
    // **Nothing but what is wanted.** No cookie, no credential, no referrer:
    // the page is fetched as a stranger would fetch it, so a page behind a
    // login comes back as its login page and has nothing to keep.
    req.headers.set(
      HttpHeaders.acceptHeader,
      'text/html,application/xhtml+xml',
    );
    final HttpClientResponse res = await req.close().timeout(_patience);
    final String? type = res.headers.contentType?.mimeType;
    final bool html =
        type == null || type == 'text/html' || type == 'application/xhtml+xml';
    if (res.statusCode != 200 || !html || res.contentLength > _tooBig) {
      await res.drain<void>();
      return null;
    }
    final List<int> bytes = <int>[];
    await for (final List<int> chunk in res.timeout(_patience)) {
      bytes.addAll(chunk);
      if (bytes.length > _tooBig) return null;
    }
    // **Malformed bytes are kept as a replacement mark, not refused.** A page
    // that says it is Latin-1 and is mostly ASCII still reads.
    return utf8.decode(bytes, allowMalformed: true);
  } on Object {
    return null;
  } finally {
    if (client == null) http.close(force: true);
  }
}
