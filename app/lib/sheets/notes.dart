/// Everything the reader has written.
///
/// ## Why this screen exists at all
///
/// Four op kinds — `NoteCreated`, `NoteTitled`, `BlockUpserted`, `BlockRemoved`
/// — have been in the schema since v1. A projection folded them, a markdown
/// parser split documents into blocks, and a reconciler kept a block's id
/// stable across edits to its neighbours so that a card anchored to the third
/// paragraph survives somebody rewriting the first. All of it worked. **None of
/// it was reachable**: `Session` had no accessor for `Notes`, so no wire
/// function could exist and no surface could show a note. See ADR-0048.
///
/// ## What it is, and what it deliberately is not
///
/// It is a place to write, and the two things a notes app is actually for:
///
/// - **`[[Links]]` and backlinks.** Writing `[[Bayes]]` in one note shows up on
///   Bayes without anybody editing Bayes. That is Obsidian's headline feature
///   and it was already built.
/// - **Names nobody has written yet.** A link to a note that does not exist is
///   not an error; it is somebody saying, while typing a sentence, that a note
///   by that name should exist. Those names are the best writing prompts this
///   app can offer, because the reader wrote them.
///
/// It is **not** a folder tree, a tag browser or a graph view. A folder tree is
/// a filing decision made before you know what you are filing; the graph here
/// is the Atlas, and it is about what somebody knows rather than about what
/// they have typed.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'concept.dart';
import 'note.dart';
import 'speak.dart';

/// Opens the list of notes.
void showNotes(BuildContext context) {
  showSheet(context, (BuildContext c) => NotesSheet(view: CoreHost.of(c)));
}

/// Starts a note, names it if a name was reached for, and opens it.
///
/// **Two ops, and the title is separate on purpose.** A note exists before it
/// is named, which is what lets somebody start typing and decide what it is
/// afterwards — and what lets a wanted link become a note that is already
/// called the right thing, so the backlink is live before a word is written.
void writeNote(BuildContext context, {String? titled}) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  if (host == null) return;
  final String named = titled?.trim() ?? '';
  String? made;
  host.act((Brain brain) {
    final DateTime now = DateTime.now();
    final String note = brain.createNote(now);
    if (named.isNotEmpty) {
      brain.titleNote(noteId: note, title: named, at: now);
    }
    made = note;
  });
  final String? id = made;
  if (id != null) showNote(context, id);
}

/// The list.
class NotesSheet extends StatelessWidget {
  const NotesSheet({super.key, required this.view});

  /// Everything the core currently says. Passed in rather than read from the
  /// scope, like every other sheet, so the camera can photograph this standing
  /// alone and a test can mount it without a live log.
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<NoteRow> notes = view.notes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Notes', style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 4),
        Text(
          notes.isEmpty
              ? 'Write anything. Put a name in double brackets to link it to '
                    'another note, and the link works both ways.'
              : 'Links are typed as [[a name in double brackets]], and they '
                    'work both ways.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        Panel(
          children: <Widget>[
            AppRow(
              title: 'Write something',
              subtitle: 'A blank page',
              leading: Tile(
                spec: Glyphs.note,
                color: p.of(Temperature.encoded),
              ),
              onTap: () => writeNote(context),
            ),
            RowRule(inset: RowRule.forRow(context, hasTile: true)),
            AppRow(
              title: 'Say it instead',
              subtitle: 'Hold, talk, read it back',
              leading: Tile(spec: Glyphs.voice, color: p.of(Temperature.seen)),
              onTap: () => showSpeak(context),
            ),
          ],
        ),
        if (notes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 26),
          Heading('Written · ${notes.length}'),
          Panel(
            children: <Widget>[
              for (int i = 0; i < notes.length; i++) ...<Widget>[
                if (i > 0)
                  RowRule(inset: RowRule.forRow(context, hasTile: false)),
                AppRow(
                  title: notes[i].name,
                  subtitle: _about(notes[i]),
                  onTap: () => showNote(context, notes[i].id),
                ),
              ],
            ],
          ),
        ],
        if (view.wanted.isNotEmpty) ...<Widget>[
          const SizedBox(height: 26),
          const Heading('Reached for, never written'),
          Text(
            'Names you linked to. Each one is a note you already think should '
            'exist.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
          const SizedBox(height: 10),
          Panel(
            children: <Widget>[
              for (int i = 0; i < view.wanted.length; i++) ...<Widget>[
                if (i > 0)
                  RowRule(inset: RowRule.forRow(context, hasTile: true)),
                _WantedRow(title: view.wanted[i], view: view),
              ],
            ],
          ),
        ],
      ],
    );
  }

  /// How long it is and what it is joined to. **Counts, never a percentage.**
  ///
  /// A blank note says so rather than saying "0 words", which reads as a
  /// failure to write rather than as a page waiting.
  static String _about(NoteRow note) {
    if (note.isBlank) return 'Empty';
    final List<String> parts = <String>[
      '${note.words} ${note.words == 1 ? "word" : "words"}',
    ];
    if (note.links.isNotEmpty) {
      parts.add(
        '${note.links.length} ${note.links.length == 1 ? "link" : "links"}',
      );
    }
    if (note.backlinks.isNotEmpty) {
      parts.add('${note.backlinks.length} in');
    }
    return parts.join(' · ');
  }
}

/// A name somebody linked to and never wrote.
///
/// **And, when the name is also a concept, a door into the graph.** That join
/// is a lookup rather than a decision — the lexicon either has a concept by
/// that name or it does not — and it is the one place where the half of the app
/// that is a second brain touches the half that is a map. Somebody who links to
/// a theorem from a note about medical testing should be able to find out that
/// it is already on their path.
class _WantedRow extends StatelessWidget {
  const _WantedRow({required this.title, required this.view});

  final String title;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? concept = conceptNamed(view, title);

    return AppRow(
      title: title,
      subtitle: concept == null
          ? 'Not written yet'
          : 'Also a concept on your map',
      leading: Tile(
        spec: concept == null ? Glyphs.note : Glyphs.map,
        color: p.of(Temperature.unlit),
      ),
      onTap: () => concept == null
          ? writeNote(context, titled: title)
          : showConcept(context, concept),
    );
  }
}

/// The concept the lexicon calls [title], if there is one.
///
/// Case-folded, because somebody typing a link is typing a name rather than an
/// identifier. Nothing else is normalised: matching on a fuzzier rule would
/// start claiming links the reader did not mean.
String? conceptNamed(CoreView view, String title) {
  final String wanted = title.toLowerCase();
  for (final MapEntry<String, String> named in view.titles.entries) {
    if (named.value.toLowerCase() == wanted) return named.key;
  }
  return null;
}
