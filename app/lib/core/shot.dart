/// The perception boundary, from Dart's side (ADR-0027).
///
/// A screenshot arrives from the share sheet as a `content://` uri. Android
/// turns it into lines of text with the box each line sat in, and **that is
/// where the edge stops** — everything about what the text *means* is
/// `brain_read_shot` in the Rust core: which concepts it touches, what it is
/// about, whether it is a question or a passage, what the reader is missing to
/// understand it, and what the app chrome was.
///
/// Nothing here decides any of that, and nothing here should ever start to. The
/// core is where the lexicon lives (ADR-0026) and where near-misses are
/// suggestions rather than matches (ADR-0031).
library;

import 'package:flutter/services.dart';

/// Talks to `MainActivity`.
const MethodChannel _channel = MethodChannel('constellation/shot');

/// Images from one share (ADR-0142): one, or the first ten of many, and how
/// many past ten were left out.
typedef SharedShots = ({List<String> uris, int left});

/// What `MainActivity` sends for a share of images. Checked, never cast; a
/// bare uri is one image, the shape an older host sent.
SharedShots? shotsOf(Object? raw) {
  if (raw is String && raw.isNotEmpty) return (uris: <String>[raw], left: 0);
  if (raw is! Map) return null;
  final Object? uris = raw['uris'];
  final Object? left = raw['left'];
  if (uris is! List) return null;
  final List<String> all = <String>[
    for (final Object? uri in uris)
      if (uri is String && uri.isNotEmpty) uri,
  ];
  if (all.isEmpty) return null;
  return (uris: all, left: left is num ? left.toInt() : 0);
}

/// What the app was opened with, if a share of images opened it.
///
/// Null is the ordinary case: somebody tapped the icon. **Asking clears it**,
/// so a rebuild does not reopen the same screenshot twice.
Future<SharedShots?> pendingShots() async {
  try {
    return shotsOf(await _channel.invokeMethod<Object?>('pending'));
  } on MissingPluginException {
    // No host channel — the camera, a test, or a platform that is not Android
    // yet. An app that cannot be shared to still runs.
    return null;
  } on PlatformException {
    return null;
  }
}

/// Photos the reader chose in the system's picker (ADR-0126), up to ten, in
/// the shape of a share of many. Null when they chose nothing, or there is no
/// picker. No permission is asked: the picker is Android's, and only what was
/// chosen is handed over.
Future<SharedShots?> pickPhotos() async {
  try {
    return shotsOf(await _channel.invokeMethod<Object?>('pick'));
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// A PDF's words, as the phone read them (ADR-0127): its file name, how many
/// pages it has, its words (pages split by a form feed), whether they were
/// read from the pages' pictures, and how many pages were read.
typedef PdfWords = ({
  String name,
  int pages,
  String text,
  bool pictures,
  int read,
});

/// What `MainActivity` sends for a PDF. Checked, never cast.
PdfWords? pdfOf(Object? raw) {
  if (raw is! Map) return null;
  final Object? name = raw['name'];
  final Object? text = raw['text'];
  final Object? pages = raw['pages'];
  final Object? read = raw['read'];
  return (
    name: name is String ? name : 'A PDF',
    pages: pages is num ? pages.toInt() : 0,
    text: text is String ? text : '',
    pictures: raw['pictures'] == true,
    read: read is num ? read.toInt() : 0,
  );
}

/// The PDF the app was opened with, if a share opened it. **Asking clears
/// it.**
Future<String?> pendingPdf() async {
  try {
    return await _channel.invokeMethod<String>('pendingPdf');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// A calendar file or a chat export the app was opened with (ADR-0146), by
/// uri. **Asking clears it.**
Future<String?> pendingFile() async {
  try {
    return await _channel.invokeMethod<String>('pendingFile');
  } on Object {
    return null;
  }
}

/// A calendar file or a chat export the reader chooses in Android's file
/// picker, by uri.
Future<String?> pickTextFile() async {
  try {
    return await _channel.invokeMethod<String>('pickText');
  } on Object {
    return null;
  }
}

/// The words of a file the reader chose or shared: a zip's chat, or the
/// file itself. Null when it could not be read.
Future<String?> readTextFile(String uri) async {
  try {
    return await _channel.invokeMethod<String>('readText', uri);
  } on Object {
    return null;
  }
}

/// A PDF the reader chooses in Android's file picker, by uri.
Future<String?> pickPdf() async {
  try {
    return await _channel.invokeMethod<String>('pickPdf');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// What a scan came to (ADR-0126 §7): the PDF's uri, or why there is none.
typedef Scanned = ({String? pdf, bool noScanner});

/// Opens Google's document scanner. A PDF of the pages comes back, for the
/// PDF review; `noScanner` when this phone has none (no Play services).
Future<Scanned> scanPages() async {
  try {
    return (pdf: await _channel.invokeMethod<String>('scan'), noScanner: false);
  } on MissingPluginException {
    return (pdf: null, noScanner: true);
  } on PlatformException catch (e) {
    return (pdf: null, noScanner: e.code == 'no-scanner');
  }
}

/// The words of a PDF, read on the phone. Null when it could not be opened.
Future<PdfWords?> readPdf(String uri) async {
  try {
    return pdfOf(await _channel.invokeMethod<Object?>('readPdf', uri));
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// Every line of text in the image, with its box, as the core's `scan_json`.
///
/// **The geometry is the point.** The core rebuilds paragraphs from line
/// positions and recognises the status bar and navigation as furniture rather
/// than content; a flat string cannot support either. Sending only the text
/// would move that problem somewhere with less information.
Future<String?> readShot(String uri) async {
  try {
    return await _channel.invokeMethod<String>('read', uri);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// Words or a link shared from another app: the text, and the subject when the
/// sending app gave one (a browser gives the page title). ADR-0102.
typedef SharedText = ({String text, String subject});

/// The words or link the app was opened with, if a text share opened it.
/// **Asking clears it**, as [pendingShots] does.
Future<SharedText?> pendingText() async {
  try {
    return _textOf(await _channel.invokeMethod<Object?>('pendingText'));
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// The screen a long press read, if Saekhi is the phone's assistant and a
/// press opened the app (ADR-0114): already lines and boxes, the shape
/// [readShot] returns, so it takes the same road to the core. **Asking clears
/// it.**
Future<String?> pendingScan() async {
  try {
    return await _channel.invokeMethod<String>('pendingScan');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// Reads the map `MainActivity` sends. Checked, never cast.
SharedText? _textOf(Object? raw) {
  if (raw is! Map) return null;
  final Object? text = raw['text'];
  final Object? subject = raw['subject'];
  if (text is! String || text.trim().isEmpty) return null;
  return (text: text, subject: subject is String ? subject : '');
}

/// Called when a share arrives while the app is already open: images to
/// [handler], words or a link to [onText], a screen a long press read to
/// [onScan].
void onSharedShot(
  void Function(SharedShots shots) handler, {
  void Function(SharedText shared)? onText,
  void Function(String scan)? onScan,
  void Function(String uri)? onPdf,
  void Function(String uri)? onFile,
}) {
  _channel.setMethodCallHandler((MethodCall call) async {
    final SharedShots? shots = call.method == 'shared'
        ? shotsOf(call.arguments)
        : null;
    if (shots != null) {
      handler(shots);
    } else if (call.method == 'sharedText') {
      final SharedText? shared = _textOf(call.arguments);
      if (shared != null) onText?.call(shared);
    } else if (call.method == 'sharedScan' && call.arguments is String) {
      onScan?.call(call.arguments as String);
    } else if (call.method == 'sharedPdf' && call.arguments is String) {
      onPdf?.call(call.arguments as String);
    } else if (call.method == 'sharedFile' && call.arguments is String) {
      onFile?.call(call.arguments as String);
    }
    return null;
  });
}
