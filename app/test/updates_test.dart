/// The network half of ADR-0055, against a real HTTP server.
///
/// A server started on the loopback address and answering in PostgREST's shape
/// — the same three views `db/schema.sql` defines. **Not a fake of the client**:
/// the requests go through `dart:io` exactly as they do on a phone, so the
/// paths, the query strings, the refusals and the failure handling are the real
/// ones. What this cannot prove is that the database answers the same way; the
/// views are checked against a real Postgres in `docs/runbooks/content-database.md`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/updates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late Directory dir;
  late ContentCache cache;
  late ContentServer at;
  final List<Uri> asked = <Uri>[];

  /// What `path_bundles` answers, by exam.
  final Map<String, List<Map<String, String>>> needs =
      <String, List<Map<String, String>>>{
        'rust': <Map<String, String>>[
          <String, String>{'bundle': 'skills.json', 'version': 'v2'},
          <String, String>{'bundle': 'roadmaps.json', 'version': 'v1'},
        ],
        'escape': <Map<String, String>>[
          <String, String>{'bundle': '../outside.json', 'version': 'x'},
        ],
      };

  setUpAll(() {
    // flutter_test swaps in an HttpClient that answers 400 to everything once
    // a binding exists. This file uses no binding, and says so explicitly so
    // that stays true.
    HttpOverrides.global = null;
  });

  setUp(() async {
    asked.clear();
    dir = await Directory.systemTemp.createTemp('constellation-content');
    cache = ContentCache(dir);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    at = ContentServer('http://127.0.0.1:${server.port}', 'publishable');
    server.listen((HttpRequest req) async {
      asked.add(req.uri);
      final String? exam = req.uri.queryParameters['exam']?.replaceFirst(
        'eq.',
        '',
      );
      final String? name = req.uri.queryParameters['name']?.replaceFirst(
        'eq.',
        '',
      );
      final Object? body = switch (req.uri.path) {
        '/rest/v1/roadmap_catalog' => <Object>[
          <String, Object>{
            'id': 'rust',
            'name': 'Rust',
            'blurb': 'ownership, and the compiler as a reviewer',
            'group': 'Languages and platforms',
            'bundle': 'skills.json',
            'concepts': 9,
          },
          <String, Object>{'id': 'broken'},
        ],
        '/rest/v1/path_bundles' when exam == 'down' => null,
        '/rest/v1/path_bundles' => needs[exam] ?? <Object>[],
        '/rest/v1/bundle_json' => <Object>[
          <String, Object>{
            'body': <String, Object>{'format': 1, 'about': '$name'},
          },
        ],
        _ => null,
      };
      if (body == null) {
        req.response.statusCode = HttpStatus.internalServerError;
      } else {
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(body));
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test(
    'following a path fetches the bundles it needs, and names only it',
    () async {
      final int taken = await fetchPath(cache, 'rust', server: at);

      expect(taken, 2, reason: 'its own bundle and the one it leans on');
      expect(cache.read('skills.json'), contains('skills.json'));
      expect(cache.read('roadmaps.json'), isNotNull);
      expect(cache.versions(), <String, String>{
        'skills.json': 'v2',
        'roadmaps.json': 'v1',
      });
      // **Nothing identifying is sent**: the one question about the reader is
      // which path, and it carries no other path and no identity.
      final Uri first = asked.first;
      expect(first.path, '/rest/v1/path_bundles');
      expect(first.queryParameters['exam'], 'eq.rust');
    },
  );

  test(
    'a bundle already held at the server\'s version is not fetched again',
    () async {
      await fetchPath(cache, 'rust', server: at);
      final int before = asked.length;

      expect(await fetchPath(cache, 'rust', server: at), 0);
      expect(
        asked.length - before,
        1,
        reason: 'the list is asked for, and no body is downloaded twice',
      );
    },
  );

  test(
    'a name that could climb out of the cache directory is refused',
    () async {
      expect(await fetchPath(cache, 'escape', server: at), 0);
      expect(File('${dir.parent.path}/outside.json').existsSync(), isFalse);
    },
  );

  test('a server that fails leaves the cache exactly as it was', () async {
    await fetchPath(cache, 'rust', server: at);
    final Map<String, String> held = cache.versions();

    expect(await fetchPath(cache, 'down', server: at), 0);
    expect(cache.versions(), held);
    expect(cache.read('skills.json'), isNotNull);
  });

  test('the catalogue is kept, and is never mistaken for a bundle', () async {
    expect(await fetchCatalog(cache, server: at), 1, reason: 'one real row');

    final List<CatalogEntry> listed = cache.catalog();
    expect(listed.single.id, 'rust');
    expect(listed.single.concepts, 9);
    expect(listed.single.group, 'Languages and platforms');
    // `names()` is what the loader concatenates into the core's content. A
    // catalogue in that list would be handed to the core as a syllabus.
    expect(cache.names(), isNot(contains('catalog.cache')));
  });

  test('a build with no server makes no request at all', () async {
    const ContentServer none = ContentServer('', '');
    expect(await fetchPath(cache, 'rust', server: none), 0);
    expect(await fetchCatalog(cache, server: none), 0);
    expect(await fetchContent(cache, server: none), 0);
    expect(asked, isEmpty);
  });
}
