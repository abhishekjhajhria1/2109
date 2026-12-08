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
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'concept.dart';
import 'facts.dart';
import 'note.dart';

/// Opens the sheet for a shared image, grown out of [origin] - or, with
/// [rise], from the window's foot, when it arrived by a share and nothing
/// on screen was tapped.
void showShot(BuildContext origin, String uri, {bool rise = false}) {
  showGrown(
    origin,
    title: 'Shared image',
    rise: rise,
    body: (BuildContext _) => ShotSheet(uri: uri),
  );
}

/// Opens the first of several shared images (ADR-0142). Each has its own
/// review, read only when it shows, and *Keep* or *Not this one* moves on to
/// the next in the same sheet. [left] is how many past ten the share held,
/// said once.
void showShots(
  BuildContext origin,
  List<String> uris, {
  int left = 0,
  bool rise = false,
}) {
  if (uris.isEmpty) return;
  if (uris.length == 1 && left == 0) {
    return showShot(origin, uris.single, rise: rise);
  }
  final ShotQueue queue = ShotQueue(uris: uris, left: left);
  showGrown(
    origin,
    title: 'Shared images',
    rise: rise,
    body: (BuildContext _) => ShotSheet(uri: uris.first, queue: queue),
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
/// OCR's. Nothing on screen was tapped, so it rises.
void showScreen(BuildContext origin, String scan) {
  showGrown(
    origin,
    title: 'Your screen',
    rise: true,
    body: (BuildContext _) => ShotSheet(scan: scan),
  );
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

  /// The image showing: the share's next one replaces it in place.
  late String? _uri = widget.uri;

  /// Which reading is current, so one that finishes after the reader has
  /// moved on to the next image is dropped.
  int _reading = 0;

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
    final int reading = ++_reading;
    try {
      final String? uri = _uri;
      final String? scan =
          widget.scan ?? (uri == null ? null : await edge.readShot(uri));
      if (!mounted || reading != _reading) return;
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
      if (!mounted || reading != _reading) return;
      setState(() {
        _read = read;
        if (facts != null) _facts = Facts.parse(facts);
        _working = false;
      });
    } on Object catch (e) {
      if (!mounted || reading != _reading) return;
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
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(queue.position, style: PaperType.small.copyWith(color: p.inkSoft)),
        if (queue.at == 0 && queue.left > 0)
          Text(
            queue.left == 1
                ? 'One more was in the share. Ten at a time - share it again.'
                : '${queue.left} more were in the share. Ten at a time - share '
                      'them again.',
            style: PaperType.small.copyWith(color: p.inkFaint),
          ),
        const SizedBox(height: PaperSpace.s4),
        _body(context),
      ],
    );
  }

  /// The next image of the share, read in this same sheet, or the end of it
  /// (ADR-0142): kept ones are in the notes, said once, and nothing opens on
  /// top of the reader.
  void _next() {
    final ShotQueue? queue = widget.queue;
    if (queue == null) {
      Grown.close(context);
      return;
    }
    if (queue.more) {
      setState(() {
        queue.at += 1;
        _uri = queue.uris[queue.at];
        _read = null;
        _facts = Facts.none;
        _failed = null;
        _working = true;
      });
      _look();
      return;
    }
    final ShellScope? shell = ShellScope.maybeOf(context);
    final int kept = queue.kept;
    Grown.close(
      context,
      then: kept == 0
          ? null
          : () => shell?.say?.call(
              kept == 1 ? 'Kept as a note.' : 'Kept as notes.',
            ),
    );
  }

  Widget _body(BuildContext context) {
    final Paper p = Paper.of(context);
    final ShotQueue? queue = widget.queue;

    if (_working) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Text(
          'Reading…',
          style: PaperType.body.copyWith(color: p.inkSoft),
        ),
      );
    }

    final ShotReading? r = _read;
    if (r == null || r.isBlank) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            _failed ?? 'There was no readable text on that $_what.',
            style: PaperType.body.copyWith(color: p.ink),
          ),
          const SizedBox(height: PaperSpace.s2),
          Text(
            // Absence said plainly. A screenshot of a photograph is a
            // perfectly ordinary thing to share and not a failure - and this
            // app keeps words, not images, so there is nothing to offer.
            'This app keeps what ${widget.scan == null ? 'an image' : 'a screen'} '
            'says, and this one says nothing it could read.',
            style: PaperType.small.copyWith(color: p.inkFaint),
          ),
          // A page with nothing to keep still has to let the reader on.
          if (queue != null && queue.more) ...<Widget>[
            const SizedBox(height: PaperSpace.s5),
            InkButton(label: 'Next image', onTap: _next, wide: true),
          ],
        ],
      );
    }

    final String? furniture = r.furniture.isEmpty
        ? null
        // Worth saying out loud: it tells the reader the app knew what was
        // the page and what was the phone.
        : r.furniture.length == 1
        ? '1 line was the app it was taken in, and was ignored. '
        : '${r.furniture.length} lines were the app it was taken in, and '
              'were ignored. ';
    final List<String> also = <String>[
      for (final Touched t in r.touched)
        if (t.concept != r.about?.concept) t.title,
    ];
    final Touched? about = r.about;
    return ListSheet(
      head: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // The core's own sentence about the page, in the core's words.
          Text(
            r.note.isEmpty ? _fallbackNote(r) : r.note,
            style: PaperType.body.copyWith(color: p.ink),
          ),
          Text(_shape(r), style: PaperType.small.copyWith(color: p.inkFaint)),
          // **What can be done with it, first** (ADR-0151): a deadline, a
          // form, a number to call - the things a screenshot of a class group
          // holds.
          FactsBlock(facts: _facts),
        ],
      ),
      sections: <SheetSection>[
        if (about != null)
          SheetSection(
            label: 'About',
            rows: <Widget>[
              PaperRow(
                title: about.title,
                sub: _standing(r),
                chevron: true,
                // A place to go: its page explains it, and offers the
                // reader's own AI on it (ADR-0070).
                onTap: (BuildContext row) => showConcept(row, about.concept),
              ),
            ],
          ),
        // **Named, never a gate.** This is a page they are already looking
        // at; the app's job is to say what would make it easier, not to
        // decide they may not read it. **Rows, because each is somewhere to
        // go**: the foundation under a question, one tap away.
        SheetSection(
          label: 'You may want these first',
          rows: <Widget>[
            for (final Touched t in r.missing)
              PaperRow(
                title: t.title,
                sub: 'Not ready yet',
                chevron: true,
                onTap: (BuildContext row) => showConcept(row, t.concept),
              ),
          ],
        ),
        if (also.isNotEmpty)
          SheetSection(
            label: 'Also mentions · ${r.touched.length}',
            rows: <Widget>[_Names(names: also)],
          ),
        // A suggestion, never a match (ADR-0031).
        SheetSection(
          label: 'Did it mean',
          rows: <Widget>[
            if (r.suggestions.isNotEmpty)
              _Names(
                names: <String>[
                  for (final NearMiss n in r.suggestions)
                    '${n.said} → ${n.title}',
                ],
              ),
          ],
        ),
      ],
      end: <Widget>[
        InkButton(label: 'Keep it as a note', onTap: () => _keep(r)),
        QuietButton(label: 'Not this one', onTap: _next),
      ],
      note:
          '${furniture ?? ''}Keep puts the text in your notes; '
          '${widget.scan == null ? 'the image is not kept' : 'nothing else is kept'}. '
          'Not this one forgets it.',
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
    final List<String> paragraphs = r.paragraphs.isNotEmpty
        ? r.paragraphs
        : <String>[r.text];
    final String text = paragraphs
        .where((String para) => para.trim().isNotEmpty)
        .map((String para) => '> ${para.trim().replaceAll('\n', ' ')}')
        .join('\n\n');
    if (text.isEmpty) return;

    String? made;
    if (!sheetWrite(CoreHost.maybeActOn(context), (Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.saveNote(noteId: note, text: text, at: now);
      made = note;
    })) {
      return;
    }

    final ShotQueue? queue = widget.queue;
    if (queue != null) {
      // Several in one share: the next review, not a note on top of it.
      if (made != null) queue.kept += 1;
      _next();
      return;
    }
    final String? id = made;
    if (id == null) return;
    Grown.handOff(context, (BuildContext from) => showNote(from, id));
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: PaperSpace.s3),
    child: Text(
      names.join(' · '),
      style: PaperType.body.copyWith(color: Paper.of(context).inkSoft),
    ),
  );
}
