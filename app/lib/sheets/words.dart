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
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'come_back.dart';

/// Opens the words.
void showWords(BuildContext context) {
  showSheet(context, (BuildContext c) => const WordsSheet());
}

class WordsSheet extends StatefulWidget {
  const WordsSheet({super.key});

  @override
  State<WordsSheet> createState() => _WordsSheetState();
}

class _WordsSheetState extends State<WordsSheet> {
  final TextEditingController _words = TextEditingController();
  bool _filled = false;
  String? _refused;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Filled once from the log, then the reader's own: a reread while they
    // type must not put back what they just deleted.
    if (_filled) return;
    final List<String> held =
        CoreHost.maybeOf(context)?.keywords ?? const <String>[];
    _words.text = held.join(', ');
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
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    try {
      core.act((Brain brain) => brain.setKeywords(_typed, DateTime.now()));
    } on BrainError catch (refused) {
      Feel.refused();
      setState(() => _refused = refused.message);
      return;
    }
    setState(() => _refused = null);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<String> held =
        CoreHost.maybeOf(context)?.keywords ?? const <String>[];
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    // Asked of the core as the sheet draws, never kept here: the notes change
    // and the core reads them again.
    final List<NoteHits> found = held.isEmpty || brain == null
        ? const <NoteHits>[]
        : NoteHits.parseAll(brain.keywordsInNotes());
    final bool changed = _typed.join('\n') != held.join('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Words to listen for'),
        Text(
          'Found in what you record and keep — whole words, any case. Commas '
          'between them; a short phrase is one.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        Writing(
          controller: _words,
          hint: 'exam, assignment, due date',
          rows: 2,
          capitalization: TextCapitalization.none,
          onChanged: (String _) => setState(() => _refused = null),
        ),
        if (_refused != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(_refused!, style: Typo.sub.copyWith(color: p.ink)),
        ],
        if (changed) ...<Widget>[
          const SizedBox(height: 8),
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                chevron: false,
                title: _typed.isEmpty ? 'Stop listening' : 'Keep these words',
                subtitle: _typed.isEmpty
                    ? 'No words, and nothing is looked for'
                    : 'Looked for in every note, and in what you record next',
                onTap: _keep,
              ),
            ],
          ),
        ],
        if (found.isNotEmpty) ...<Widget>[
          const SizedBox(height: M.blockGap),
          const SectionLabel('Where they are'),
          Ledger(
            children: <Widget>[
              for (final NoteHits n in found)
                for (final KeywordHit hit in n.hits)
                  AppRow(
                    flat: true,
                    title: hit.text,
                    subtitle:
                        '${n.title ?? 'Untitled'} · ${hit.words.join(', ')}',
                    onTap: () => showComeBack(
                      context,
                      note: n.note,
                      line: hit.text,
                      words: hit.words,
                    ),
                  ),
            ],
          ),
        ] else if (held.isNotEmpty && !changed)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'None of them is in anything you have kept yet.',
              style: Typo.sub.copyWith(color: p.inkFaint),
            ),
          ),
      ],
    );
  }
}
