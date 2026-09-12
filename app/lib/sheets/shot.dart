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
/// **Reading is not keeping.** No op is written until *Save* is pressed, which
/// is rule 4 in `AGENTS.md`: a share is permission to look, not to store.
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

/// Opens the sheet for a shared image.
void showShot(BuildContext context, String uri) {
  showSheet(context, (BuildContext _) => ShotSheet(uri: uri));
}

/// The sheet.
class ShotSheet extends StatefulWidget {
  const ShotSheet({super.key, required this.uri});

  /// The `content://` uri Android handed over.
  final String uri;

  @override
  State<ShotSheet> createState() => _ShotSheetState();
}

class _ShotSheetState extends State<ShotSheet> {
  ShotReading? _read;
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
      final String? scan = await edge.readShot(widget.uri);
      if (!mounted) return;
      if (scan == null) {
        setState(() {
          _failed = 'The text could not be read from that image.';
          _working = false;
        });
        return;
      }
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      final String? json = brain?.readShot(scan, DateTime.now());
      if (!mounted) return;
      setState(() {
        if (json != null) _read = ShotReading.parse(json);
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
              _failed ?? 'There was no readable text in that image.',
              style: Typo.body.copyWith(color: p.ink),
            ),
            const SizedBox(height: 8),
            Text(
              // Absence said plainly. A screenshot of a photograph is a
              // perfectly ordinary thing to share and not a failure.
              'It can still be kept — it just will not be sorted by what it '
              'says.',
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
        if (r.about != null) ...[
          const SizedBox(height: 22),
          const _Label('About'),
          Ledger(
            children: [
              AppRow(
                flat: true,
                title: r.about!.title,
                subtitle: _standing(r),
                chevron: false,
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
          _Names(names: r.missing.map((Touched t) => t.title).toList()),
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
      ],
    );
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
