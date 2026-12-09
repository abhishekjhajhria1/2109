/// Words to listen for, and where they are (ADR-0104).
///
/// The one sentence: **where did the words I care about come up?**
///
/// The reader writes the words — *exam*, *assignment*, *due date* — and the
/// core finds every line holding one, across everything they kept: a lecture
/// recorded in the room, a note typed in class. Whole words, any case, any
/// accent: *exam* does not find *example*. Each line found is one tap from
/// being a line to come back to.
library;

import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import 'come_back.dart';

/// Opens the words, grown out of [origin].
void showWords(BuildContext origin) {
  showFormSheet(
    origin,
    title: 'Words to listen for',
    form: (BuildContext c) => const WordsSheet(),
  );
}

/// The words, as a form whose *Keep* stays: what is kept is looked for at
/// once, and the lines holding them are listed under it.
class WordsSheet extends StatefulWidget {
  const WordsSheet({super.key, this.keywords, this.found, this.write});

  /// The words the core keeps; read from the host when not given.
  final List<String>? keywords;

  /// Where they are; asked of the core when not given.
  final List<NoteHits>? found;

  /// The op, in place of the core, in a test.
  final ValueChanged<List<String>>? write;

  @override
  State<WordsSheet> createState() => _WordsSheetState();
}

class _WordsSheetState extends State<WordsSheet> {
  final TextEditingController _words = TextEditingController();
  bool _filled = false;
  String? _refused;

  List<String> get _held =>
      widget.keywords ??
      CoreHost.maybeOf(context)?.keywords ??
      const <String>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Filled once from the log, then the reader's own: a reread while they
    // type must not put back what they just deleted.
    if (_filled) return;
    _words.text = _held.join(', ');
    _filled = true;
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  /// Commas or new lines between words, so a phrase keeps its spaces.
  List<String> get _typed => <String>[
    for (final String word in _words.text.split(RegExp(r'[,\n]')))
      if (word.trim().isNotEmpty) word.trim(),
  ];

  void _keep() {
    final ValueChanged<List<String>>? write = widget.write;
    if (write != null) {
      write(_typed);
    } else {
      final CoreHostState? core = CoreHost.maybeActOn(context);
      if (core == null) return;
      try {
        core.act((Brain brain) => brain.setKeywords(_typed, DateTime.now()));
      } on BrainError catch (refused) {
        Feel.refused();
        setState(() => _refused = refused.message);
        return;
      }
    }
    Feel.done();
    setState(() => _refused = null);
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final List<String> held = _held;
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    // Asked of the core as the sheet draws, never kept here: the notes change
    // and the core reads them again.
    final List<NoteHits> found =
        widget.found ??
        (held.isEmpty || brain == null
            ? const <NoteHits>[]
            : NoteHits.parseAll(brain.keywordsInNotes()));
    final bool changed = _typed.join('\n') != held.join('\n');
    final String? refused = _refused;

    return FormSheet(
      lead:
          'Found in what you record and keep — whole words, any case. Commas '
          'between them; a short phrase is one.',
      foot: FormFoot(
        save: _typed.isEmpty && held.isNotEmpty
            ? 'Stop listening'
            : 'Keep these words',
        onSave: changed ? _keep : null,
      ),
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PaperField(
              controller: _words,
              hint: 'exam, assignment, due date',
              rows: 2,
              capitalization: TextCapitalization.none,
              onChanged: (String _) => setState(() => _refused = null),
            ),
            if (refused != null) ...<Widget>[
              const SizedBox(height: PaperSpace.s2),
              Text(refused, style: PaperType.small.copyWith(color: p.ink)),
            ],
          ],
        ),
        if (found.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const PaperLabel('Where they are', gutter: 0),
              for (final NoteHits n in found)
                for (final KeywordHit hit in n.hits)
                  PaperRow(
                    title: hit.text,
                    sub: '${n.title ?? 'Untitled'} · ${hit.words.join(', ')}',
                    chevron: true,
                    onTap: (BuildContext row) => showComeBack(
                      row,
                      note: n.note,
                      line: hit.text,
                      words: hit.words,
                    ),
                  ),
            ],
          )
        else if (held.isNotEmpty && !changed)
          const PaperEmpty('None of them is in anything you have kept yet.'),
      ],
    );
  }
}
