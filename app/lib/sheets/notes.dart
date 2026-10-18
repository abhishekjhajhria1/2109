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
/// It is **not** a folder tree or a graph view. A folder tree is a filing
/// decision made before you know what you are filing; the graph here is the
/// Atlas, and it is about what somebody knows rather than about what they have
/// typed.
///
/// ## Kept like Keep (ADR-0110)
///
/// Since 17 Oct 2026 it is a grid: pinned notes first, a row of labels to
/// filter by - a label is a `#tag`, typed in the note, so filing still happens
/// while writing and never before it - and the archive one row below. Keep's
/// colours became those labels, because a colour here says how well somebody
/// knows something.
///
/// ## What is coming, read out of what was kept (ADR-0111)
///
/// Above the labels, *Coming up*: the dates the core found in the reader's
/// notes - a poster kept as a screenshot, a message, a line typed in class -
/// soonest first, each one tap from the calendar or a reminder. Absent until
/// there is one.
///
/// ## One search, over everything kept (ADR-0115)
///
/// At the top, a field that filters as it is typed: notes, kept pages - their
/// titles and, since a shared link keeps its words, what they say - and marked
/// passages, ranked by the core. The archive was always *still searched*; now
/// there is a search to say it of.
library;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'concept.dart';
import 'found_date.dart';
import 'note.dart';
import 'page.dart';
import 'shelf_note.dart';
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

/// The grid (ADR-0110): your notes, pinned first, filtered by a label, and the
/// archive one row below them.
///
/// **Every note's place and every count is the core's** (`note_shelf`), asked again
/// whenever the reader picks a label or a shelf, so the grid and Today's band
/// can never disagree about which note leads.
class NotesSheet extends StatefulWidget {
  const NotesSheet({
    super.key,
    required this.view,
    this.shelf,
    this.dates,
    this.search,
  });

  /// Everything the core currently says. Passed in rather than read from the
  /// scope, like every other sheet, so the camera can photograph this standing
  /// alone and a test can mount it without a live log.
  final CoreView view;

  /// The shelf, for a test or the camera with no live core: given which shelf
  /// and which label, the core's answer. Null in the app, which asks the core.
  final NoteShelf Function(bool archived, String label)? shelf;

  /// The dates coming up, likewise: null in the app, which asks the core.
  final FoundDates Function()? dates;

  /// What a search finds, likewise: null in the app, which asks the core.
  final Found Function(String query)? search;

  @override
  State<NotesSheet> createState() => _NotesSheetState();
}

class _NotesSheetState extends State<NotesSheet> {
  /// Whether this is the archive rather than the reader's own shelf.
  bool _archived = false;

  /// The label in force, or empty for every note.
  String _label = '';

  /// Whether every date coming up is shown, rather than the first few.
  bool _allDates = false;

  /// How many dates are shown before *more*.
  static const int _fewDates = 3;

  /// What is being searched for. Owned here so it outlives a rebuild.
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Found _find(String query) {
    final Found Function(String)? given = widget.search;
    if (given != null) return given(query);
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return Found.none;
    return Found.parse(brain.search(query));
  }

  FoundDates _dates() {
    final FoundDates Function()? given = widget.dates;
    if (given != null) return given();
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return FoundDates.none;
    return FoundDates.parse(brain.foundDates());
  }

  NoteShelf _ask() {
    final NoteShelf Function(bool, String)? given = widget.shelf;
    if (given != null) return given(_archived, _label);
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return NoteShelf.none;
    return NoteShelf.parse(
      brain.noteShelf(archived: _archived, label: _label, lines: 6),
    );
  }

  void _choose(String label) => setState(() => _label = label);

  void _shelve(bool archived) => setState(() {
    _archived = archived;
    _label = '';
  });

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView view = widget.view;
    final NoteShelf shelf = _ask();
    final FoundDates coming = _archived ? FoundDates.none : _dates();
    final List<FoundDate> shownDates = _allDates
        ? coming.dates
        : coming.dates.take(_fewDates).toList();
    final List<ShelfNote> pinned = <ShelfNote>[
      for (final ShelfNote note in shelf.notes)
        if (note.pinned && !_archived) note,
    ];
    final List<ShelfNote> rest = <ShelfNote>[
      for (final ShelfNote note in shelf.notes)
        if (!note.pinned || _archived) note,
    ];
    // **Offered once there is something to find**: a field over nothing is
    // a promise of an empty answer.
    final bool searchable =
        !_archived &&
        (shelf.notes.isNotEmpty ||
            shelf.archived > 0 ||
            _label.isNotEmpty ||
            !view.library.isEmpty);
    final String query = searchable ? _query.text.trim() : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _archived ? 'Archive' : 'Notes',
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(
          _archived
              ? 'Put away, never lost. Still searched and linked, and their '
                    'cards are still asked.'
              : shelf.notes.isEmpty && _label.isEmpty
              ? 'Write anything. Put a name in double brackets to link it to '
                    'another note, and #tag it to give it a label.'
              : 'Pin a note to keep it first, here and on Today. A #tag is a '
                    'label.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        if (searchable) ...<Widget>[
          const SizedBox(height: 16),
          Writing(
            controller: _query,
            hint: 'Search notes and what you kept',
            action: TextInputAction.search,
            capitalization: TextCapitalization.none,
            onChanged: (_) => setState(() {}),
          ),
        ],
        if (query.isNotEmpty) _Found(found: _find(query)),
        if (query.isEmpty)
          ..._shelf(
            context,
            shelf: shelf,
            coming: coming,
            shownDates: shownDates,
            pinned: pinned,
            rest: rest,
          ),
      ],
    );
  }

  /// Everything below the search when nothing is being searched for: the ways
  /// to write, what is coming up, the labels, the grid and the archive.
  List<Widget> _shelf(
    BuildContext context, {
    required NoteShelf shelf,
    required FoundDates coming,
    required List<FoundDate> shownDates,
    required List<ShelfNote> pinned,
    required List<ShelfNote> rest,
  }) {
    final Palette p = Skin.of(context);
    final CoreView view = widget.view;
    return <Widget>[
      const SizedBox(height: 16),
      if (!_archived)
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: 'Write a note',
              subtitle: 'A blank page',
              onTap: () => writeNote(context),
            ),
            AppRow(
              flat: true,
              title: 'Say it instead',
              subtitle: 'Hold, talk, read it back',
              onTap: () => showSpeak(context),
            ),
          ],
        ),
      if (coming.dates.isNotEmpty) ...<Widget>[
        const SizedBox(height: 22),
        Heading('Coming up · ${coming.total}'),
        Ledger(
          children: <Widget>[
            for (final FoundDate date in shownDates)
              FoundDateRow(
                date: date,
                // The toast's Undo can come after this sheet has closed.
                after: () {
                  if (mounted) setState(() {});
                },
              ),
            if (coming.dates.length > shownDates.length)
              AppRow(
                flat: true,
                title: '${coming.dates.length - shownDates.length} more',
                subtitle: 'Every date in what you kept',
                onTap: () => setState(() => _allDates = true),
              ),
          ],
        ),
      ],
      if (shelf.labels.isNotEmpty) ...<Widget>[
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _Choice(
              chosen: _label.isEmpty,
              onTap: () => _choose(''),
              child: LabelChip(label: '', words: 'All', chosen: _label.isEmpty),
            ),
            for (final NoteLabel label in shelf.labels)
              _Choice(
                chosen: _label == label.label,
                onTap: () => _choose(label.label),
                child: LabelChip(
                  label: label.label,
                  count: label.notes,
                  chosen: _label == label.label,
                ),
              ),
          ],
        ),
      ],
      if (pinned.isNotEmpty) ...<Widget>[
        const SizedBox(height: 22),
        Heading('Pinned · ${pinned.length}'),
        NoteGrid(notes: pinned),
      ],
      if (rest.isNotEmpty) ...<Widget>[
        const SizedBox(height: 22),
        Heading(
          pinned.isEmpty
              ? (_archived
                    ? 'Put away · ${rest.length}'
                    : 'Written · ${rest.length}')
              : 'Others · ${rest.length}',
        ),
        NoteGrid(notes: rest),
      ],
      if (!_archived && shelf.archived > 0) ...<Widget>[
        const SizedBox(height: 22),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: 'Archive',
              subtitle: '${shelf.archived} put away',
              onTap: () => _shelve(true),
            ),
          ],
        ),
      ],
      if (_archived) ...<Widget>[
        const SizedBox(height: 22),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              title: 'Back to your notes',
              onTap: () => _shelve(false),
            ),
          ],
        ),
      ],
      if (!_archived && view.wanted.isNotEmpty) ...<Widget>[
        const SizedBox(height: 26),
        const Heading('Reached for, never written'),
        Text(
          'Names you linked to. Each one is a note you already think should '
          'exist.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        const SizedBox(height: 10),
        Ledger(
          children: <Widget>[
            for (final String wanted in view.wanted)
              _WantedRow(title: wanted, view: view),
          ],
        ),
      ],
    ];
  }
}

/// What a search found, in the core's order, or one line saying nothing was.
class _Found extends StatelessWidget {
  const _Found({required this.found});

  final Found found;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    if (found.hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Text(
          'Nothing you wrote or kept says “${found.query}”.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Heading('Found · ${found.hits.length}'),
          Ledger(
            children: <Widget>[
              for (final FoundHit hit in found.hits) _HitRow(hit: hit),
            ],
          ),
        ],
      ),
    );
  }
}

/// One thing found: what it is, and the passage that matched.
///
/// **The passage is the content, so it may take two lines** - it is what the
/// reader recognises the right one by, as a roadmap's blurb is.
class _HitRow extends StatelessWidget {
  const _HitRow({required this.hit});

  final FoundHit hit;

  @override
  Widget build(BuildContext context) {
    final String what = switch (hit.kind) {
      FoundKind.note => 'Note',
      FoundKind.highlight => 'Marked passage',
      FoundKind.capture when hit.inPage => 'In a kept page',
      FoundKind.capture => 'Kept page',
    };
    final String said = <String>[
      hit.guessed ? '$what, near what you typed' : what,
      if (hit.excerpt.isNotEmpty) hit.excerpt,
    ].join(' · ');
    return AppRow(
      flat: true,
      title: hit.title.isEmpty ? 'Untitled' : hit.title,
      subtitle: said,
      subtitleLines: 2,
      onTap: () => _open(context),
    );
  }

  void _open(BuildContext context) {
    final String? note = hit.note;
    final String? capture = hit.capture;
    if (hit.kind == FoundKind.note && note != null) {
      showNote(context, note);
    } else if (capture != null) {
      showKeptPage(
        context,
        capture: capture,
        title: hit.title,
        url: hit.url,
        passage: hit.excerpt,
      );
    }
  }
}

/// A chip that filters the shelf. **The whole chip is the target**, padded to
/// 44pt tall however small the chip draws, and it says which filter is in force
/// in words a screen reader hears.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.chosen,
    required this.onTap,
    required this.child,
  });

  final bool chosen;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: chosen,
    child: Pressable(
      onTap: onTap,
      builder: (BuildContext context, bool down, Duration follow) =>
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Align(widthFactor: 1, child: child),
          ),
    ),
  );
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
    final String? concept = conceptNamed(view, title);

    return AppRow(
      flat: true,
      title: title,
      subtitle: concept == null
          ? 'Not written yet'
          : 'Also a concept on your map',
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
