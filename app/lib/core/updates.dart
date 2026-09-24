/// Fetching content from the database — the first network calls this project
/// has ever made.
///
/// ## What this is for, and why it is not sync
///
/// The syllabus is the part of this product **most likely to be wrong and most
/// cheaply fixed**. A reversed prerequisite is a real defect that teaches
/// somebody the wrong order, and without this it sits behind a two-week app
/// store review. With it, a correction is a row edit and two launches.
///
/// It is deliberately the *first* thing to talk to a server, ahead of syncing
/// anybody's log, because it needs **no account, sends nothing, and cannot lose
/// data**. The worst failure here is that a reader keeps the syllabus they
/// already had.
///
/// ## Three calls (ADR-0055)
///
/// - [fetchContent] — anything newer, for every bundle **this phone already
///   holds** and nothing else. What arrives is used on the **next** launch.
/// - [fetchCatalog] — every roadmap the host knows, so the picker can offer
///   one this build never shipped.
/// - [fetchPath] — the bundles one path needs, **its own and the ones its
///   prerequisites live in** (`paths/<id>.json`), never a partial bundle: the core
///   validates a bundle as a graph, and half a graph is one it cannot check.
///   Called when a reader follows a path whose content is not on the phone, and
///   used **at once** — the one exception to "next launch", because somebody
///   who tapped *follow* asked for the change.
///
/// ## Three rules, each load-bearing
///
/// 1. **Nothing is sent** but the name of what is wanted. No identifier, no log,
///    no telemetry, and never which other paths a reader follows.
/// 2. **It never blocks a screen.** Every call starts after the first frame.
/// 3. **Every failure keeps what we have.** No network, a wrong host, a 500, a
///    truncated body, JSON that does not parse — all land in the same place:
///    the reader keeps the content they had, and nothing is said to them about
///    it. A followed path with no content yet says so on its own row.
///
/// ## Four files on a page host, and no database (ADR-0082)
///
/// Every question this file asks has an answer that changes only when
/// `content/` changes, and not one of them is about the reader — so none of
/// them needs a database at request time. `tools/build-content-site.cjs`
/// computes all four at publish and writes them as files:
///
/// ```text
///   index.json            [{name, version, bytes}]
///   catalog.json          [{id, name, blurb, group, bundle, concepts}]
///   paths/<id>.json       [{bundle, version}]
///   bundles/<name>.json   the bundle itself
/// ```
///
/// **There is no key, because there is nothing to authenticate to.** A static
/// host serves the same bytes to everybody; the publishable Supabase key this
/// used to carry existed only to name a project, and a URL already does that.
/// One less public secret to rotate, and one less thing a build can leak.
///
/// ## Off unless the build turns it on
///
/// ```text
/// flutter build apk --release \
///   --dart-define=BRAIN_CONTENT_URL=https://<user>.github.io/<repo>/content
/// ```
///
/// An APK built without it makes **zero** network requests, which is the
/// honest default and what the store's data-safety answer currently claims.
/// It is also why the seed bundle still ships: see `view.dart`.
library;

import 'dart:convert';
import 'dart:io';

/// Where the content site is, or empty for "there is no server".
///
/// Private and under its own name because [ContentServer] has a field called
/// `origin`, and inside that class the field would hide this constant.
///
/// **No trailing slash.** Every path below starts with one, and an origin that
/// ends with one produces `//index.json` — which most hosts answer and Pages
/// does not.
const String _builtOrigin = String.fromEnvironment('BRAIN_CONTENT_URL');

/// The content site this build talks to, or empty.
const String origin = _builtOrigin;

/// Where content comes from.
///
/// A value rather than two constants read in every call, so a test can point
/// the same code at a server it started itself — the only way to prove the
/// requests and the failure handling without a real database.
class ContentServer {
  const ContentServer(this.origin);

  /// The build's own server, or none.
  static const ContentServer build = ContentServer(_builtOrigin);

  /// Everything before the path, with no trailing slash.
  final String origin;

  /// Whether this talks to anything at all.
  bool get configured => origin.isNotEmpty;
}

/// Whether this build talks to anything at all.
bool get configured => ContentServer.build.configured;

/// How long one exchange may take before it is abandoned.
///
/// Short on purpose. Nothing waits on this — it runs behind a screen that has
/// already drawn — so a long timeout buys nothing and holds a socket open on a
/// phone that has walked out of range.
const Duration _patience = Duration(seconds: 12);

/// A guard rather than a limit. The whole shipped syllabus is a few hundred
/// kilobytes; a body far past that is a misconfigured host or something that is
/// not a bundle, and reading it into memory on a phone is the wrong way to find
/// out.
const int _tooBig = 8 * 1024 * 1024;

/// One roadmap the database lists (ADR-0055).
///
/// **What a picker needs to draw its row, and nothing about the reader.** The
/// concepts themselves arrive with the bundle, when the reader follows it.
class CatalogEntry {
  const CatalogEntry({
    required this.id,
    required this.name,
    required this.blurb,
    required this.group,
    required this.bundle,
    required this.concepts,
  });

  /// Reads one row, or null for a row that is not a roadmap.
  static CatalogEntry? from(Object? row) {
    if (row is! Map<String, dynamic>) return null;
    final Object? id = row['id'];
    final Object? name = row['name'];
    if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
      return null;
    }
    return CatalogEntry(
      id: id,
      name: name,
      blurb: (row['blurb'] as String?) ?? '',
      group: (row['group'] as String?) ?? '',
      bundle: (row['bundle'] as String?) ?? '',
      // Whole numbers arrive as int from PostgREST and as double from a
      // hand-edited cache. Either way, never a bare cast.
      concepts: (row['concepts'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final String blurb;
  final String group;
  final String bundle;
  final int concepts;

  Map<String, Object> toJson() => <String, Object>{
    'id': id,
    'name': name,
    'blurb': blurb,
    'group': group,
    'bundle': bundle,
    'concepts': concepts,
  };
}

/// The bundles fetched so far, cached on disk beside the log.
///
/// A *cache*, not storage: it can be deleted at any moment and the app falls
/// back to the copies it shipped with. That is what makes a bad bundle
/// survivable — see [clear].
class ContentCache {
  ContentCache(this.dir);

  /// `<support>/content`.
  final Directory dir;

  File get _etags => File('${dir.path}${Platform.pathSeparator}etags.json');

  /// **Not `.json`**, so [names] — which is what the loader concatenates into
  /// the core's content — can never mistake the catalogue for a bundle.
  File get _catalog =>
      File('${dir.path}${Platform.pathSeparator}catalog.cache');

  File fileFor(String name) =>
      File('${dir.path}${Platform.pathSeparator}$name');

  /// The version held for each bundle. Compared against the server's, which is
  /// the sha256 of the bytes it would send — so holding the version is holding
  /// exactly those bytes and there is no staleness window to reason about.
  Map<String, String> versions() {
    try {
      final Object? parsed = jsonDecode(_etags.readAsStringSync());
      if (parsed is! Map<String, dynamic>) return <String, String>{};
      return <String, String>{
        for (final MapEntry<String, dynamic> e in parsed.entries)
          if (e.value is String) e.key: e.value as String,
      };
    } on Object {
      return <String, String>{};
    }
  }

  /// One cached bundle's text, or null when there is none.
  String? read(String name) {
    try {
      final File f = fileFor(name);
      return f.existsSync() ? f.readAsStringSync() : null;
    } on Object {
      return null;
    }
  }

  /// Every cached bundle's filename.
  List<String> names() {
    try {
      if (!dir.existsSync()) return const <String>[];
      return <String>[
        for (final FileSystemEntity e in dir.listSync())
          if (e is File && e.path.endsWith('.json')) e.uri.pathSegments.last,
      ]..remove('etags.json');
    } on Object {
      return const <String>[];
    }
  }

  /// The last catalogue fetched, or empty. Never throws.
  List<CatalogEntry> catalog() {
    try {
      if (!_catalog.existsSync()) return const <CatalogEntry>[];
      final Object? parsed = jsonDecode(_catalog.readAsStringSync());
      if (parsed is! List) return const <CatalogEntry>[];
      return <CatalogEntry>[
        for (final Object? row in parsed) ?CatalogEntry.from(row),
      ];
    } on Object {
      return const <CatalogEntry>[];
    }
  }

  void _write(String name, String body, String version) {
    if (!dir.existsSync()) dir.createSync(recursive: true);
    fileFor(name).writeAsStringSync(body, flush: true);
    _etags.writeAsStringSync(
      jsonEncode(versions()..[name] = version),
      flush: true,
    );
  }

  void _writeCatalog(List<CatalogEntry> entries) {
    if (!dir.existsSync()) dir.createSync(recursive: true);
    _catalog.writeAsStringSync(
      jsonEncode(<Map<String, Object>>[
        for (final CatalogEntry e in entries) e.toJson(),
      ]),
      flush: true,
    );
  }

  /// Throws everything away.
  ///
  /// **The safety net that stops a bad bundle bricking every install.** The core
  /// refuses content it cannot build a graph from — a cycle formed across two
  /// files, a weight that is not a weight — and a cached copy that fails would
  /// otherwise fail at every launch forever, on a phone, with nothing the reader
  /// could do. One bad start and the cache is gone.
  void clear() {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } on Object {
      // Nothing to do and nowhere to say it. The next launch tries again.
    }
  }
}

/// Asks the host for a newer copy of every bundle **this phone already holds**,
/// and nothing else.
///
/// "Holds" is the cache plus [shipped], the seed the APK carries, which is not
/// in the cache until a correction to it has arrived once.
///
/// ## Why not every bundle the host lists
///
/// It was every bundle until 24 Sep 2026, and that quietly undid ADR-0055's
/// promise that *a phone downloads only what its reader follows*: the first
/// launch with a network pulled all eight bundles, and the second loaded every
/// one of them into the core, so a reader who chose GMAT carried fifty other
/// roadmaps they never asked for. A bundle now arrives when a path that needs
/// it is followed ([fetchPath]), and is kept current here once it has.
///
/// Answers how many bundles were replaced — for a log line, not for a screen.
/// Nothing about this is worth interrupting a reader with. Never throws.
Future<int> fetchContent(
  ContentCache cache, {
  Iterable<String> shipped = const <String>[],
  ContentServer server = ContentServer.build,
}) async {
  if (!server.configured) return 0;
  final Set<String> held = <String>{...cache.names(), ...shipped};
  if (held.isEmpty) return 0;
  return _session(server, (HttpClient client) async {
    // Name, the sha256 of the exact bytes, and the size — one row per bundle
    // the host publishes. Only the rows this phone holds are taken.
    final Object? listed = await _get(client, server, '/index.json');
    if (listed is! List) return 0;
    return _take(client, server, cache, <Object?>[
      for (final Object? row in listed)
        if (row is Map<String, dynamic> && held.contains(row['name'])) row,
    ]);
  });
}

/// Asks the database for every roadmap it knows, and caches the list.
///
/// Answers how many it listed, or zero on any failure — in which case the last
/// catalogue fetched is kept. Never throws.
Future<int> fetchCatalog(
  ContentCache cache, {
  ContentServer server = ContentServer.build,
}) async {
  if (!server.configured) return 0;
  return _session(server, (HttpClient client) async {
    final Object? listed = await _get(client, server, '/catalog.json');
    if (listed is! List) return 0;
    final List<CatalogEntry> entries = <CatalogEntry>[
      for (final Object? row in listed) ?CatalogEntry.from(row),
    ];
    // An empty answer from a server that has roadmaps is a misconfigured view,
    // not news; keeping the old list is the safer reading of it.
    if (entries.isEmpty) return 0;
    cache._writeCatalog(entries);
    return entries.length;
  });
}

/// Fetches every bundle one path needs that is not already held at the
/// server's version (ADR-0055).
///
/// **Only the name of the path is sent** — never the reader, and never what else
/// they follow. Answers how many bundles were written; zero means either that
/// everything was already here or that the network said no, and the caller
/// learns which by whether the path's content has arrived. Never throws.
Future<int> fetchPath(
  ContentCache cache,
  String exam, {
  ContentServer server = ContentServer.build,
}) async {
  if (!server.configured || !_safePathId(exam)) return 0;
  return _session(server, (HttpClient client) async {
    final Object? listed = await _get(client, server, '/paths/$exam.json');
    if (listed is! List) return 0;
    // A path file names its column `bundle`; `index.json` names it `name`.
    // One loop takes both.
    return _take(client, server, cache, <Object?>[
      for (final Object? row in listed)
        if (row is Map<String, dynamic>)
          <String, Object?>{'name': row['bundle'], 'version': row['version']},
    ]);
  });
}

/// Whether a path id may be pasted into a URL as a path segment.
///
/// **A path id now names a file**, where it used to be a query-string value
/// that `Uri.encodeQueryComponent` made harmless. Ids arrive from the
/// catalogue — which is content, fetched from a host — so an id of `..%2f..`
/// is a request this app would otherwise happily make. The generator refuses
/// to publish an id this rejects, so the two ends agree by construction.
bool _safePathId(String id) {
  if (id.isEmpty || id.length > 64) return false;
  return RegExp(r'^[a-z0-9][a-z0-9-]*$').hasMatch(id);
}

/// Downloads every listed bundle whose version differs from the one held.
Future<int> _take(
  HttpClient client,
  ContentServer server,
  ContentCache cache,
  List<Object?> listed,
) async {
  final Map<String, String> held = cache.versions();
  int taken = 0;

  for (final Object? row in listed) {
    if (row is! Map<String, dynamic>) continue;
    final Object? name = row['name'];
    final Object? version = row['version'];
    if (name is! String || version is! String) continue;
    // A name is a filename written beside the log. Anything that could climb
    // out of the directory, or is not a bundle, is refused.
    if (name.contains('/') || name.contains('\\') || !name.endsWith('.json')) {
      continue;
    }
    if (held[name] == version && cache.read(name) != null) continue;

    // **The bundle itself, not a row holding one.** PostgREST had to wrap it
    // as `[{"body": {…}}]` because a view returns rows; a file server serves
    // the file, and the unwrapping that used to happen here was the only
    // thing about this client that knew a database was on the other end.
    final Object? body = await _get(client, server, '/bundles/$name');
    // A bundle is an object. Anything else is a misconfigured host, and
    // writing it would replace a good file with something the core will
    // refuse on the next launch.
    if (body is! Map<String, dynamic>) continue;

    cache._write(name, jsonEncode(body), version);
    taken++;
  }
  return taken;
}

/// One client for one exchange, closed however it ends, and every failure
/// turned into zero.
Future<int> _session(
  ContentServer server,
  Future<int> Function(HttpClient) run,
) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = _patience
    ..userAgent = 'constellation';
  try {
    return await run(client);
  } on Object {
    // Every failure is the same failure: the reader keeps what they had.
    return 0;
  } finally {
    client.close(force: true);
  }
}

/// One read, decoded, or null for anything that is not a clean 200.
Future<Object?> _get(
  HttpClient client,
  ContentServer server,
  String path,
) async {
  final HttpClientRequest req = await client.getUrl(
    Uri.parse('${server.origin}$path'),
  );
  // **No credential, and nothing that identifies anybody.** Rule 1 of this
  // file is that nothing is sent but the name of what is wanted, and a static
  // host has nothing to authenticate to — so the only header is what shape of
  // answer is expected. `userAgent` is set once, on the client, in `_session`.
  req.headers.set(HttpHeaders.acceptHeader, 'application/json');

  final HttpClientResponse res = await req.close().timeout(_patience);
  if (res.statusCode != 200) {
    await res.drain<void>();
    return null;
  }
  if (res.contentLength > _tooBig) {
    await res.drain<void>();
    return null;
  }

  final List<int> bytes = <int>[];
  await for (final List<int> chunk in res.timeout(_patience)) {
    bytes.addAll(chunk);
    if (bytes.length > _tooBig) return null;
  }
  return jsonDecode(utf8.decode(bytes));
}
