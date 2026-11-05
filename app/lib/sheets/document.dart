/// A PDF the reader handed over (ADR-0127).
///
/// The one sentence: **are these the words you want to keep?**
///
/// The phone took the words out (Android's own PDF text, or the pages read
/// as pictures); the core made paragraphs of them and cut them at its limit.
/// This sheet shows how much there is and how it begins, and says the cut and
/// the picture-reading out loud. **Reading is not keeping**: nothing is
/// written until *Keep*, and then as a note, quoted - these were the
/// document's words, not the reader's - titled with the file's name.
library;

import 'dart:convert';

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
import 'facts.dart';
import 'note.dart';

/// Opens the review of a PDF, by uri.
void showDocument(BuildContext context, String uri) {
  showSheet(context, (BuildContext _) => DocumentSheet(uri: uri));
}

/// What the core made of a PDF's words.
class DocumentReading {
  const DocumentReading({
    required this.name,
    required this.pages,
    required this.pictures,
    required this.read,
    required this.note,
    required this.words,
    required this.cut,
  });

  /// Joins what the phone read with what the core made of it.
  factory DocumentReading.of(edge.PdfWords pdf, String coreJson) {
    final Object? m = jsonDecode(coreJson);
    final Map<String, dynamic> core = m is Map<String, dynamic>
        ? m
        : const <String, dynamic>{};
    return DocumentReading(
      name: pdf.name,
      pages: pdf.pages,
      pictures: pdf.pictures,
      read: pdf.read,
      note: core['note'] is String ? core['note'] as String : '',
      words: (core['words'] as num?)?.toInt() ?? 0,
      cut: core['cut'] == true,
    );
  }

  final String name;
  final int pages;
  final bool pictures;
  final int read;

  /// The words as a note, paragraphs quoted.
  final String note;
  final int words;
  final bool cut;

  /// The file's name without `.pdf`: what the note is called.
  String get title {
    final String bare = name.toLowerCase().endsWith('.pdf')
        ? name.substring(0, name.length - 4)
        : name;
    return bare.trim().isEmpty ? 'A PDF' : bare.trim();
  }

  /// The opening paragraph, unquoted.
  String get opening {
    final String first = note.split('\n\n').first;
    return first.startsWith('> ') ? first.substring(2) : first;
  }

  /// Every sentence the sheet owes the reader about what was not read.
  List<String> get caveats => <String>[
    if (pictures && read < pages)
      'Read from pictures of the pages: the first $read of $pages.'
    else if (pictures)
      'Read from pictures of the pages, so check the words.',
    if (cut) 'Only the beginning is kept: it is longer than a note holds.',
  ];
}

class DocumentSheet extends StatefulWidget {
  const DocumentSheet({super.key, required this.uri, this.reading, this.facts});

  final String uri;

  /// What to draw, for a test. Null in the app, which reads the file.
  final DocumentReading? reading;

  /// The facts to draw, for a test (ADR-0151).
  final Facts? facts;

  @override
  State<DocumentSheet> createState() => _DocumentSheetState();
}

class _DocumentSheetState extends State<DocumentSheet> {
  DocumentReading? _reading;
  Facts _facts = Facts.none;
  bool _working = true;

  @override
  void initState() {
    super.initState();
    if (widget.reading != null) {
      _reading = widget.reading;
      _facts = widget.facts ?? Facts.none;
      _working = false;
    } else {
      _look();
    }
  }

  Future<void> _look() async {
    final edge.PdfWords? pdf = await edge.readPdf(widget.uri);
    if (!mounted) return;
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    setState(() {
      if (pdf != null && brain != null) {
        _reading = DocumentReading.of(pdf, brain.documentNote(pdf.text));
        // What the PDF holds that the reader may act on (ADR-0151): a fee,
        // a last date, a link to apply at. Nothing is written.
        _facts = Facts.parse(brain.facts(pdf.text, DateTime.now()));
      }
      _working = false;
    });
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
    final DocumentReading? r = _reading;
    if (r == null || r.note.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          r == null
              ? 'That PDF could not be opened.'
              : 'There were no words this phone could read in that PDF.',
          style: Typo.body.copyWith(color: p.ink),
        ),
      );
    }
    final String pages = r.pages == 1 ? '1 page' : '${r.pages} pages';
    final String words = r.words == 1 ? '1 word' : 'about ${r.words} words';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(r.title, style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 6),
        Text(
          '$pages · $words',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        const SizedBox(height: 16),
        Text(
          r.opening,
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
          style: Typo.body.copyWith(color: p.inkSoft, height: 1.5),
        ),
        for (final String caveat in r.caveats) ...<Widget>[
          const SizedBox(height: 10),
          Text(caveat, style: Typo.caption.copyWith(color: p.inkFaint)),
        ],
        FactsBlock(facts: _facts),
        const SizedBox(height: 22),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Keep the words as a note',
              subtitle: 'The file itself is not kept',
              onTap: () => _keep(r),
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Not this one',
              subtitle: 'Forgotten. Nothing is written down',
              onTap: () => ShellScope.of(context).dismissTop(),
            ),
          ],
        ),
      ],
    );
  }

  void _keep(DocumentReading r) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    String? made;
    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.titleNote(noteId: note, title: r.title, at: now);
      brain.saveNote(noteId: note, text: r.note, at: now);
      made = note;
    });
    ShellScope.of(context).dismissTop();
    final String? id = made;
    if (id != null) showNote(context, id);
  }
}
