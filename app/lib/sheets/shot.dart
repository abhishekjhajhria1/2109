/// What arrived, when a screenshot is shared into the app.
///
/// **The reader sees what the core understood before deciding to keep it.** The
/// alternative — save silently and sort later — is how an inbox becomes a place
/// things go to be forgotten, and it also hides the one thing worth showing:
/// that the app read the page and recognised what it was about.
///
/// Nothing on this sheet was worked out here. The platform produced lines and
/// boxes (ADR-0027, perception at the edge); `brain_read_shot` decided what it
/// is about, what it touches, what is missing to understand it, and which lines
/// were the app's own chrome. This screen only arranges the answer.
///
/// **Reading is not keeping.** No op is written until *Keep* is pressed, which
/// is rule 4 in `AGENTS.md`: a share is permission to look, not to store.
///
/// **And until 26 Sep 2026 there was no Keep.** The sheet read the page, named
/// what it was about and what was missing under it, and offered no way to hold
/// on to any of it - a shared screenshot was read and then gone. It is kept now
/// the way a caught clipboard is: as a note holding the text, quoted because
/// the words were read rather than written, and opened so the reader can make
/// cards from it at once (ADR-0090). The image itself is not kept, and the row
/// says so.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/shot.dart' as edge;
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'concept.dart';
import 'facts.dart';
import 'note.dart';

/// Opens the sheet for a shared image.
void showShot(BuildContext context, String uri) {
  showSheet(context, (BuildContext _) => ShotSheet(uri: uri));
}

/// Opens the first of several shared images (ADR-0142). Each has its own
/// review, read only when it shows, and *Keep* or *Not this one* moves on to
/// the next. [left] is how many past ten the share held, said once.
void showShots(BuildContext context, List<String> uris, {int left = 0}) {
  if (uris.isEmpty) return;
  if (uris.length == 1 && left == 0) return showShot(context, uris.single);
  final ShotQueue queue = ShotQueue(uris: uris, left: left);
  showSheet(
    context,
    (BuildContext _) => ShotSheet(uri: uris.first, queue: queue),
  );
}

/// Where one share of several images has got to.
class ShotQueue {
  ShotQueue({required this.uris, required this.left});

  /// Every image of the share, in the order sent.
  final List<String> uris;

  /// How many past ten were left out.
  final int left;

  /// Which image is showing, from zero.
  int at = 0;

  /// How many were kept as notes so far.
  int kept = 0;

  /// `Image 2 of 4`.
  String get position => 'Image ${at + 1} of ${uris.length}';

  /// Whether another image follows this one.
  bool get more => at + 1 < uris.length;
}

/// Opens the sheet for a screen a long press read (ADR-0114). The lines are
/// already lines, so nothing is recognised: the core reads them as it reads
/// OCR's.
void showScreen(BuildContext context, String scan) {
  showSheet(context, (BuildContext _) => ShotSheet(scan: scan));
}

/// The sheet.
class ShotSheet extends StatefulWidget {
  const ShotSheet({super.key, this.uri, this.scan, this.queue})
    : assert(uri != null || scan != null, 'an image or its lines');

  /// The rest of a share of several images (ADR-0142), or null for one.
  final ShotQueue? queue;

  /// The `content://` uri Android handed over, for a shared or kept image.
  final String? uri;

  /// The screen's lines and boxes, when the assistant read them (ADR-0114).
  final String? scan;

  @override
  State<ShotSheet> createState() => _ShotSheetState();
}

class _ShotSheetState extends State<ShotSheet> {
  /// What arrived, in the reader's words: a screen the assistant read, or an
  /// image.
  String get _what => widget.scan == null ? 'image' : 'screen';

  ShotReading? _read;

  /// What the page holds that the reader may act on (ADR-0151).
  Facts _facts = Facts.none;
  String? _failed;
  bool _working = true;

  @override
  void initState() {
    super.initState();
    _look();
  }

  /// Recognise, then ask the core what it means.
  ///
  /// Two steps and only the first is asynchronous: OCR is a platform call that
  /// takes a moment, and `brain_read_shot` is a synchronous FFI read once the
  /// lines exist.
  Future<void> _look() async {
    try {
      final String? uri = widget.uri;
      final String? scan =
          widget.scan ?? (uri == null ? null : await edge.readShot(uri));
      if (!mounted) return;
      if (scan == null) {
        setState(() {
          _failed = 'The text could not be read from that $_what.';
          _working = false;
        });
        return;
      }
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      final DateTime now = DateTime.now();
      final String? json = brain?.readShot(scan, now);
      final ShotReading? read = json == null ? null : ShotReading.parse(json);
      // The page's own words, the app taken off them, read for what can be
      // acted on. Nothing is written.
      final String? facts = (read == null || read.isBlank)
          ? null
          : brain?.facts(read.text, now);
      if (!mounted) return;
      setState(() {
        _read = read;
        if (facts != null) _facts = Facts.parse(facts);
        _working = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = '$e';
        _working = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ShotQueue? queue = widget.queue;
    if (queue == null) return _body(context);
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(queue.position, style: Typo.caption.copyWith(color: p.inkSoft)),
        if (queue.at == 0 && queue.left > 0)
          Text(
            queue.left == 1
                ? 'One more was in the share. Ten at a time - share it again.'
                : '${queue.left} more were in the share. Ten at a time - share '
                      'them again.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        const SizedBox(height: 10),
        _body(context),
        // A page with nothing to keep still has to let the reader on.
        if (!_working && (_read == null || _read!.isBlank) && queue.more)
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                chevron: false,
                title: 'Next image',
                onTap: () => _next(context),
              ),
            ],
          ),
      ],
    );
  }

  /// The next image of the share, or the end of it (ADR-0142): kept ones are
  /// in the notes, said once, and nothing opens on top of the reader.
  void _next(BuildContext context) {
    final ShotQueue? queue = widget.queue;
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    if (queue == null) return;
    if (queue.more) {
      queue.at += 1;
      final String uri = queue.uris[queue.at];
      showSheet(context, (BuildContext _) => ShotSheet(uri: uri, queue: queue));
    } else if (queue.kept > 0) {
      shell.say?.call(queue.kept == 1 ? 'Kept as a note.' : 'Kept as notes.');
    }
  }

  Widget _body(BuildContext context) {
    final Palette p = Skin.of(context);

    if (_working) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Text('Reading…', style: Typo.body.copyWith(color: p.inkSoft)),
      );
    }

    final ShotReading? r = _read;
    if (r == null || r.isBlank) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _failed ?? 'There was no readable text on that $_what.',
              style: Typo.body.copyWith(color: p.ink),
            ),
            const SizedBox(height: 8),
            Text(
              // Absence said plainly. A screenshot of a photograph is a
              // perfectly ordinary thing to share and not a failure - and this
              // app keeps words, not images, so there is nothing to offer.
              'This app keeps what ${widget.scan == null ? 'an image' : 'a screen'} '
              'says, and this one says nothing it '
              'could read.',
              style: Typo.caption.copyWith(color: p.inkFaint),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The core's own sentence about the page, in the core's words.
        Text(
          r.note.isEmpty ? _fallbackNote(r) : r.note,
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 6),
        Text(_shape(r), style: Typo.caption.copyWith(color: p.inkFaint)),
        // **What can be done with it, first** (ADR-0151): a deadline, a form,
        // a number to call - the things a screenshot of a class group holds.
        FactsBlock(facts: _facts),
        if (r.about != null) ...[
          const SizedBox(height: 22),
          const _Label('About'),
          Ledger(
            children: [
              AppRow(
                flat: true,
                title: r.about!.title,
                subtitle: _standing(r),
                // A place to go: its page explains it, and offers the reader's
                // own AI on it (ADR-0070).
                onTap: () => showConcept(context, r.about!.concept),
              ),
            ],
          ),
        ],
        if (r.missing.isNotEmpty) ...[
          const SizedBox(height: 22),
          // **Named, never a gate.** This is a page they are already looking
          // at; the app's job is to say what would make it easier, not to
          // decide they may not read it.
          const _Label('You may want these first'),
          // **Rows, because each is somewhere to go.** A question somebody is
          // stuck on, and the foundation under it they never learned, one tap
          // apart - with that foundation's own explanation on the other side.
          Ledger(
            children: [
              for (final Touched t in r.missing)
                AppRow(
                  flat: true,
                  title: t.title,
                  subtitle: 'Not ready yet',
                  onTap: () => showConcept(context, t.concept),
                ),
            ],
          ),
        ],
        if (r.touched.length > 1) ...[
          const SizedBox(height: 22),
          _Label('Also mentions · ${r.touched.length}'),
          _Names(
            names: [
              for (final Touched t in r.touched)
                if (t.concept != r.about?.concept) t.title,
            ],
          ),
        ],
        if (r.suggestions.isNotEmpty) ...[
          const SizedBox(height: 22),
          // A suggestion, never a match (ADR-0031).
          const _Label('Did it mean'),
          _Names(
            names: [
              for (final NearMiss n in r.suggestions) '${n.said} → ${n.title}',
            ],
          ),
        ],
        if (r.furniture.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            // Worth saying out loud: it tells the reader the app knew what was
            // the page and what was the phone.
            r.furniture.length == 1
                ? '1 line was the app it was taken in, and was ignored.'
                : '${r.furniture.length} lines were the app it was taken in, '
                      'and were ignored.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ],
        const SizedBox(height: 22),
        Ledger(
          children: [
            AppRow(
              flat: true,
              chevron: false,
              title: 'Keep it as a note',
              subtitle: widget.scan == null
                  ? 'The text, in your notes · the image is not kept'
                  : 'The text, in your notes · nothing else is kept',
              onTap: () => _keep(r),
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Not this one',
              subtitle: 'Forgotten. Nothing is written down',
              onTap: () => widget.queue == null
                  ? ShellScope.of(context).dismissTop()
                  : _next(context),
            ),
          ],
        ),
      ],
    );
  }

  /// Keeps the page's words as a note, and opens it.
  ///
  /// **The same path a caught clipboard takes** - a note, then the text through
  /// `saveNote`, so the core does the parsing - with each paragraph quoted,
  /// because a note is where the reader's own writing lives and these words
  /// were the page's. Everything a note can do then works on it: it is
  /// searchable, it is read against the syllabus, and cards can be made from
  /// it the moment it opens.
  void _keep(ShotReading r) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    final List<String> paragraphs = r.paragraphs.isNotEmpty
        ? r.paragraphs
        : <String>[r.text];
    final String text = paragraphs
        .where((String para) => para.trim().isNotEmpty)
        .map((String para) => '> ${para.trim().replaceAll('\n', ' ')}')
        .join('\n\n');
    if (text.isEmpty) return;

    String? made;
    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.saveNote(noteId: note, text: text, at: now);
      made = note;
    });

    final ShotQueue? queue = widget.queue;
    if (queue != null) {
      // Several in one share: the next review, not a note on top of it.
      if (made != null) queue.kept += 1;
      _next(context);
      return;
    }
    ShellScope.of(context).dismissTop();
    final String? id = made;
    if (id != null) showNote(context, id);
  }

  /// When the core had no sentence, say the shape rather than inventing one.
  String _fallbackNote(ShotReading r) => switch (r.sort) {
    'question' => 'A question.',
    'passage' => 'A passage.',
    _ => 'Not much text.',
  };

  String _shape(ShotReading r) {
    final String words = r.words == 1 ? '1 word' : '${r.words} words';
    return '${r.sort} · $words';
  }

  /// Where the reader stands with the thing this page is about.
  String _standing(ShotReading r) {
    if (!r.inScope) return 'Not in your syllabus';
    final String? warmth = r.temperature;
    final double? recall = r.recall;
    if (warmth == null) return 'In your syllabus';
    if (recall == null) return warmth;
    return '$warmth · ${(recall * 100).round()}% recall';
  }
}

/// A plain list of names. Not rows: none of these is somewhere to go from here,
/// and a chevron would promise that it was.
class _Names extends StatelessWidget {
  const _Names({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Text(names.join(' · '), style: Typo.body.copyWith(color: p.inkSoft));
  }
}

/// A light section label — a caption, not another headline.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Typo.caption.copyWith(color: p.inkFaint, letterSpacing: 0.4),
      ),
    );
  }
}
