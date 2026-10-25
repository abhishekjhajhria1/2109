/// The generated content site, served over real HTTP, read by the real client.
///
/// **The one test that joins the two halves of ADR-0082.** `updates_test.dart`
/// drives the client against a hand-written server, and
/// `tools/build-content-site.cjs --check` drives the generator against nothing
/// at all — so between them a generator that writes one shape and a client that
/// expects another would pass both. That gap is exactly where the PostgREST
/// `[{"body": {…}}]` wrapper used to live.
///
/// This reads the bytes the generator actually wrote, over `dart:io`, through
/// `fetchCatalog`, `fetchPath` and `fetchContent`, and asserts on real roadmap
/// ids out of `content/`.
///
/// **It needs `site/content/`**, which is git-ignored and generated. It fails
/// rather than skips when it is absent, and says what to run: a harness that
/// skips is a harness that is green on the machine where it matters least (see
/// `wiring.cjs` and `ai.cjs` in the sweep, for the same argument).
library;

import 'dart:io';

import 'package:constellation/core/updates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late Directory cacheDir;
  late ContentCache cache;
  late ContentServer at;

  /// Relative to `app/`, which is where the whole suite is anchored.
  final Directory root = Directory('../site/content');

  setUpAll(() {
    // flutter_test swaps in an HttpClient that answers 400 to everything once a
    // binding exists. This file uses no binding, and says so explicitly.
    HttpOverrides.global = null;
  });

  setUp(() async {
    cacheDir = await Directory.systemTemp.createTemp('constellation-site');
    cache = ContentCache(cacheDir);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    at = ContentServer('http://127.0.0.1:${server.port}');

    // A file host, and nothing more: a path is a file or it is a 404. No
    // routing, no query strings, no key — if the client needs anything this
    // cannot do, it will not work on GitHub Pages either.
    server.listen((HttpRequest req) async {
      final File file = File('${root.path}${req.uri.path}');
      if (!file.existsSync()) {
        req.response.statusCode = HttpStatus.notFound;
      } else {
        req.response.headers.contentType = ContentType.json;
        req.response.add(file.readAsBytesSync());
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    if (cacheDir.existsSync()) cacheDir.deleteSync(recursive: true);
  });

  test('the generated site answers the real client', () async {
    expect(
      root.existsSync(),
      isTrue,
      reason:
          'no ../site/content — run `node tools/build-content-site.cjs` from '
          'the repo root. It is git-ignored and generated, never committed.',
    );

    // The catalogue: every roadmap the syllabus declares, including the
    // fifteen bundles' worth this APK does not carry. 51 until the UPSC, MBBS,
    // engineering and roles bundles landed on 28 Sep 2026 (ADR-0097); 72
    // until the Polymath shelf (5 Oct 2026).
    expect(await fetchCatalog(cache, server: at), 83);
    final List<CatalogEntry> listed = cache.catalog();
    final CatalogEntry gmat = listed.firstWhere(
      (CatalogEntry e) => e.id == 'gmat',
    );
    expect(gmat.name, 'GMAT Focus');
    expect(gmat.bundle, 'gmat-quant.json');
    expect(gmat.concepts, greaterThan(0), reason: 'a picker draws this');

    // A path whose closure is one bundle — the seed, and the reason it is the
    // seed. If this ever stops being 1, `view.dart` is shipping half a graph.
    expect(
      await fetchPath(cache, 'gmat', server: at),
      1,
      reason: 'gmat-quant.json is self-contained; that is why it seeds the APK',
    );

    // A path whose closure crosses four bundles and reaches a fifth
    // transitively. This is the `bundle_needs` walk, computed in Node instead
    // of Postgres, arriving intact.
    expect(await fetchPath(cache, 'diagnosis', server: at), 5);
    for (final String needed in <String>[
      'curious.json',
      'hard-won.json',
      'roadmaps.json',
      'skills.json',
      'tech-roles.json',
    ]) {
      expect(cache.read(needed), isNotNull, reason: '$needed never arrived');
    }

    // A refresh keeps what is held current and **never widens it** (ADR-0055):
    // until 24 Sep 2026 this pulled the other two bundles too, and a reader
    // who followed two paths carried the whole library.
    final int held = cache.names().length;
    expect(
      await fetchContent(cache, server: at),
      0,
      reason: 'nothing held differs, so nothing is fetched',
    );
    expect(cache.names().length, held, reason: 'a refresh adds no bundle');
    expect(cache.read('hardware.json'), isNull, reason: 'nobody followed it');

    // **A bundle, not a row holding one.** The shape that changed in ADR-0082,
    // asserted where it would actually break.
    final String body = cache.read('skills.json')!;
    expect(body, contains('"concepts"'));
    expect(body, isNot(contains('"body"')));
  });

  test('a path the host does not publish leaves the cache alone', () async {
    await fetchPath(cache, 'gmat', server: at);
    final Map<String, String> before = cache.versions();

    // A 404 is the commonest real failure here: a roadmap in a catalogue the
    // phone cached weeks ago, whose bundle has since been renamed.
    expect(await fetchPath(cache, 'nosuchpath', server: at), 0);
    expect(cache.versions(), before);
    expect(cache.read('gmat-quant.json'), isNotNull);
  });
}
