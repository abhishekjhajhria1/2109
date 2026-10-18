/// Fetching a kept link's page (ADR-0115), against a real socket on this
/// machine: what comes back is a page or nothing, and every way of being
/// nothing is the same quiet null, because the link was kept either way.
library;

import 'dart:io';

import 'package:constellation/core/reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late String at;

  setUpAll(() {
    // flutter_test swaps in an HttpClient that answers 400 to everything once
    // a binding exists. This file uses no binding, and says so explicitly so
    // that stays true.
    HttpOverrides.global = null;
  });

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    at = 'http://127.0.0.1:${server.port}';
    server.listen((HttpRequest req) async {
      final HttpResponse res = req.response;
      switch (req.uri.path) {
        case '/article':
          res.headers.contentType = ContentType.html;
          res.write('<html><body><p>Base rates matter.</p></body></html>');
        case '/paper.pdf':
          res.headers.contentType = ContentType('application', 'pdf');
          res.write('%PDF-1.7');
        case '/huge':
          res.headers.contentType = ContentType.html;
          res.write('<p>${'word ' * 700000}</p>');
        default:
          res.statusCode = HttpStatus.notFound;
      }
      await res.close();
    });
  });

  tearDown(() => server.close(force: true));

  test('a page comes back whole, as the HTML it was', () async {
    final String? html = await fetchPage('$at/article');
    expect(html, contains('Base rates matter.'));
  });

  test('what is not a page is nothing: a PDF, a 404, a page too big', () async {
    expect(await fetchPage('$at/paper.pdf'), isNull);
    expect(await fetchPage('$at/gone'), isNull);
    expect(await fetchPage('$at/huge'), isNull);
  });

  test('only a web address is fetched', () async {
    // A shared link is the reader's, but `file:` and `intent:` are not pages,
    // and this must never become a way to read the phone's own files.
    expect(await fetchPage('file:///etc/hosts'), isNull);
    expect(await fetchPage('intent://scan#Intent;end'), isNull);
    expect(await fetchPage('javascript:alert(1)'), isNull);
    expect(await fetchPage(''), isNull);
    expect(await fetchPage('http://'), isNull);
  });

  test('a host that does not answer is nothing, not an error', () async {
    await server.close(force: true);
    expect(await fetchPage('$at/article'), isNull);
  });
}
