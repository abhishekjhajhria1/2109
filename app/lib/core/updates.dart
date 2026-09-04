/// Fetching content from the database — the first network call this project has
/// ever made.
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
/// ## Three rules, each load-bearing
///
/// 1. **Nothing is sent.** Two GETs. No identifier, no log, no telemetry — a
///    reader who has never signed in is not announced to anybody by opening the
///    app. The database learns that somebody asked for a syllabus.
/// 2. **It never blocks a launch, and never changes the graph underneath a
///    reader.** What arrives is written to disk and loaded on the *next* start.
///    A syllabus that reshuffled itself mid-session would be worse than a stale
///    one, and a reader part-way through a review would watch their queue move.
/// 3. **Every failure keeps what we have.** No network, a wrong host, a 500, a
///    truncated body, JSON that does not parse — all land in the same place: the
///    reader keeps the content they had, and nothing is said to them about it.
///
/// ## Off unless the build turns it on
///
/// Both constants are empty unless set at build time:
///
/// ```text
/// flutter build apk --release \
///   --dart-define=BRAIN_SUPABASE_URL=https://<ref>.supabase.co \
///   --dart-define=BRAIN_SUPABASE_KEY=<the anon key>
/// ```
///
/// An APK built without them makes **zero** network requests, which is the
/// honest default and what the store's data-safety answer currently claims.
///
/// The key here is the **publishable** one. It is designed to be public: every
/// request carrying it is still filtered by row level security, which on these
/// tables allows select and nothing else. The secret `service_role` key
/// bypasses those policies entirely and must never be in a build.
library;

import 'dart:convert';
import 'dart:io';

/// The Supabase project, or empty for "there is no server".
const String origin = String.fromEnvironment('BRAIN_SUPABASE_URL');

/// The publishable key. Public by design — see the library doc.
const String publishableKey = String.fromEnvironment('BRAIN_SUPABASE_KEY');

/// Whether this build talks to anything at all.
bool get configured => origin.isNotEmpty && publishableKey.isNotEmpty;

/// How long the whole exchange may take before it is abandoned.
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
          if (e is File && e.path.endsWith('.json'))
            e.uri.pathSegments.last,
      ]..remove('etags.json');
    } on Object {
      return const <String>[];
    }
  }

  void _write(String name, String body, String version) {
    if (!dir.existsSync()) dir.createSync(recursive: true);
    fileFor(name).writeAsStringSync(body, flush: true);
    _etags.writeAsStringSync(jsonEncode(versions()..[name] = version), flush: true);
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

/// Asks the database for anything newer than what is cached.
///
/// Answers how many bundles were replaced — for a log line, not for a screen.
/// Nothing about this is worth interrupting a reader with. Never throws.
Future<int> fetchContent(ContentCache cache) async {
  if (!configured) return 0;

  final HttpClient client = HttpClient()
    ..connectionTimeout = _patience
    ..userAgent = 'constellation';
  try {
    // `bundle_index` is a view: name, the sha256 of the exact bytes, and the
    // size. The same three fields the file server answers with, so the client
    // cannot tell which it is talking to.
    final Object? listed = await _get(
      client,
      '/rest/v1/bundle_index?select=name,version,bytes',
    );
    if (listed is! List) return 0;

    final Map<String, String> held = cache.versions();
    int taken = 0;

    for (final Object? row in listed) {
      if (row is! Map<String, dynamic>) continue;
      final Object? name = row['name'];
      final Object? version = row['version'];
      if (name is! String || version is! String) continue;
      if (name.contains('/') || !name.endsWith('.json')) continue;
      if (held[name] == version && cache.read(name) != null) continue;

      final Object? got = await _get(
        client,
        '/rest/v1/bundle_json?select=body&name=eq.${Uri.encodeQueryComponent(name)}',
      );
      if (got is! List || got.isEmpty) continue;
      final Object? first = got.first;
      if (first is! Map<String, dynamic>) continue;
      final Object? body = first['body'];
      // A bundle is an object. Anything else is a misconfigured view, and
      // writing it would replace a good file with something the core will
      // refuse on the next launch.
      if (body is! Map<String, dynamic>) continue;

      cache._write(name, jsonEncode(body), version);
      taken++;
    }
    return taken;
  } on Object {
    // Every failure is the same failure: the reader keeps what they had.
    return 0;
  } finally {
    client.close(force: true);
  }
}

/// One PostgREST read, decoded, or null for anything that is not a clean 200.
Future<Object?> _get(HttpClient client, String path) async {
  final HttpClientRequest req = await client.getUrl(Uri.parse('$origin$path'));
  // PostgREST wants the key in both places: `apikey` selects the project and
  // the bearer token is the role. For the publishable key they are the same
  // string, and sending only one is a 401 that looks like a wrong URL.
  req.headers
    ..set('apikey', publishableKey)
    ..set(HttpHeaders.authorizationHeader, 'Bearer $publishableKey')
    ..set(HttpHeaders.acceptHeader, 'application/json');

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
