/// The Desk: what the reader kept, on You (ADR-0117).
///
/// **Not a screen.** It is the lower half of You, under the short sky, and it
/// answers the half of You's question that is *what have I kept?* - in three
/// ideas, no more (`taste`: count the ideas):
///
/// - **Coming up:** the dates found in what was kept (ADR-0111), soonest
///   first, and the way to the task list.
/// - **Notes:** the label filter, pinned first, the grid and the archive
///   (ADR-0110).
/// - **Saved:** what was kept to read, by its queue (ADR-0115).
///
/// Above them, **the one search** (ADR-0115); below them, the names the reader
/// linked to and never wrote, and their own topics. The capture key in You's
/// foot is the way to write.
///
/// It replaces the notes sheet and the library sheet, which were two of the
/// four doors to the same place. A door that used to open either now opens You
/// at the right section ([openDesk]).
///
/// ## The search is at the top, not in the foot
///
/// ADR-0117 recorded the fallback: a field in the foot sits under the keyboard
/// on a phone where the insets misbehave, and nothing here has been run on a
/// device. At the top, it is where every search on this phone already is.
library;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/when.dart';
import '../core/view.dart';
import '../design/kit.dart' show Pip, drawScale, heatToken;
import '../design/motion.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/tokens.dart' show Temperature;
import '../shell/navbar.dart' show Dest;
import '../shell/shell.dart';
import '../shell/target.dart';
import '../sheets/ask.dart';
import '../sheets/concept.dart';
import '../sheets/folder.dart';
import '../sheets/note.dart';
import '../sheets/notes.dart';
import '../sheets/page.dart';
import '../sheets/shelf_note.dart';
import '../sheets/tasks.dart';
import '../sheets/week.dart';
import '../sheets/yours.dart';

/// Opens You at [part] of the Desk.
///
/// **Through the shell, never a sheet**: there is one place for what was kept,
/// and every door goes there. Does nothing where there is no shell, rather
/// than throwing - a screen being photographed has nowhere to go.
void openDesk(BuildContext context, DeskPart part) {
  final ShellScope? shell = ShellScope.maybeOf(context);
  if (shell == null) return;
  DeskTarget.aim(context, part);
  shell.go(Dest.you);
}

/// What the reader kept: one search, then *Coming up*, *Notes* and *Saved*.
///
/// **Every note's place and every count is the core's** (`note_shelf`), asked
/// again whenever the reader picks a label or a shelf, so the grid and Today's
/// band can never disagree about which note leads.
class Desk extends StatefulWidget {
  const Desk({
    super.key,
    required this.view,
    this.shelf,
    this.dates,
    this.coming,
    this.search,
    this.ask,
  });

  /// Everything the core currently says. Passed in rather than read from the
  /// scope, so the camera can photograph this standing alone and a test can
  /// mount it without a live log.
  final CoreView view;

  /// The shelf, for a test or the camera with no live core: given which shelf
  /// and which label, the core's answer. Null in the app, which asks the core.
  final NoteShelf Function(bool archived, String label)? shelf;

  /// The dates coming up, likewise: null in the app, which asks the core.
  final FoundDates Function()? dates;

  /// Dates and timed tasks in one order, likewise: null in the app, which asks
  /// the core.
  final ComingUp Function()? coming;

  /// What a search finds, likewise: null in the app, which asks the core.
  final Found Function(String query)? search;

  /// What a question is answered with, likewise (ADR-0129).
  final Asked Function(String query)? ask;

  @override
  State<Desk> createState() => _DeskState();
}

class _DeskState extends State<Desk> {
  /// Whether the notes shown are the archive rather than the reader's shelf.
  bool _archived = false;

  /// The label in force, or empty for every note.
  String _label = '';

  /// Whether every date coming up is shown, rather than the first few.
  bool _allDates = false;

  /// How many dates are shown before *more*.
  static const int _fewDates = 3;

  /// What is being searched for. Owned here so it outlives a rebuild - and,
  /// because You is kept alive while hidden, a trip to Review.
  final TextEditingController _query = TextEditingController();

  /// Where each section starts, for a door that opens at one.
  final Map<DeskPart, GlobalKey> _at = <DeskPart, GlobalKey>{
    for (final DeskPart part in DeskPart.values) part: GlobalKey(),
  };

  ValueNotifier<DeskPart?>? _target;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ValueNotifier<DeskPart?>? target = DeskTarget.of(context);
    if (!identical(target, _target)) {
      _target?.removeListener(_aim);
      _target = target?..addListener(_aim);
      _aim();
    }
  }

  @override
  void dispose() {
    _target?.removeListener(_aim);
    _query.dispose();
    super.dispose();
  }

  /// Consumes a door's target: clears what is typed and filtered so the
  /// section can be seen, then brings it into view. **Consumed, not read** -
  /// left set, every later visit to You would scroll to a section the reader
  /// dealt with days ago.
  void _aim() {
    final ValueNotifier<DeskPart?>? target = _target;
    final DeskPart? part = target?.value;
    if (target == null || part == null) return;
    target.value = null;
    if (_query.text.isNotEmpty || _archived) {
      _query.clear();
      setState(() => _archived = false);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? at = _at[part]?.currentContext;
      if (!mounted || at == null) return;
      Scrollable.ensureVisible(
        at,
        duration: reduced(context) ? Duration.zero : D.sheet,
        curve: ease,
      );
    });
  }

  Found _find(String query) {
    final Found Function(String)? given = widget.search;
    if (given != null) return given(query);
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return Found.none;
    return Found.parse(brain.search(query));
  }

  Asked _question(String query) {
    final Asked Function(String)? given = widget.ask;
    if (given != null) return given(query);
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return Asked.none;
    return Asked.parse(brain.ask(query, DateTime.now()));
  }

  ComingUp _coming() {
    final ComingUp Function()? given = widget.coming;
    if (given != null) return given();
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    // Absent a core (a test giving dates alone), every date comes first, in
    // the order it was given.
    if (brain == null) return ComingUp.none;
    return ComingUp.parse(brain.comingUp());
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
    final Paper p = Paper.of(context);
    final CoreView view = widget.view;
    final NoteShelf shelf = _ask();
    final FoundDates coming = _archived ? FoundDates.none : _dates();
    final LibraryView library = view.library;
    // **Offered once there is something to find**: a field over nothing is a
    // promise of an empty answer.
    final bool searchable =
        shelf.notes.isNotEmpty ||
        shelf.archived > 0 ||
        _label.isNotEmpty ||
        _archived ||
        !library.isEmpty;
    final String query = searchable ? _query.text.trim() : '';
    final bool nothingKept =
        !searchable && coming.dates.isEmpty && view.wanted.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (nothingKept)
          // **Day one says what gathers here and nothing else** - no zeros,
          // no "No notes yet" (`mobile-ux`). The key in the foot is the way
          // to start, and the row below is the same thing as a verb.
          Text(
            'What you write, save and say you will do gathers here. All of '
            'it stays on this phone.',
            style: PaperType.body.copyWith(color: p.inkSoft),
          ),
        if (searchable)
          PaperField(
            controller: _query,
            hint: 'Search or ask what you kept',
            action: TextInputAction.search,
            capitalization: TextCapitalization.none,
            onChanged: (_) => setState(() {}),
          ),
        // **A question is answered first, from what was kept** (ADR-0129):
        // the reader's own passages, cited - then the search as ever.
        if (query.isNotEmpty)
          KeptAnswer(asked: _question(query), question: query),
        if (query.isNotEmpty) FoundList(found: _find(query)),
        if (query.isEmpty) ...<Widget>[
          _comingUp(coming),
          // **One of the reader's own, back when it matters** (ADR-0130):
          // absent on most days, never a digest.
          if (view.resurfaced != null && !_archived) ...<Widget>[
            const SizedBox(height: PaperSpace.s5),
            const PaperLabel('Back to this', gutter: 0),
            PaperRow(
              title: view.resurfaced!.title,
              sub: view.resurfaced!.why,
              subLines: 2,
              chevron: true,
              rule: false,
              onTap: (BuildContext row) =>
                  openResurfaced(row, view.resurfaced!),
            ),
          ],
          // The week, on its day (ADR-0131).
          if (view.week.due) ...<Widget>[
            const SizedBox(height: PaperSpace.s5),
            const PaperLabel('Look back', gutter: 0),
            PaperRow(
              title: 'Look back at your week',
              sub: view.week.said,
              subLines: 2,
              chevron: true,
              rule: false,
              onTap: (BuildContext row) => showWeek(row),
            ),
          ],
          _notes(context, shelf),
          // New pictures in the linked folder (ADR-0126), absent otherwise.
          const FolderTray(),
          KeyedSubtree(
            key: _at[DeskPart.saved],
            child: _Saved(library: library),
          ),
          ..._further(context),
        ],
      ],
    );
  }

  /// The dates found in what was kept, soonest first, and the way to the task
  /// list. Absent until there is a date.
  Widget _comingUp(FoundDates coming) {
    // **The core's order** (`brain_coming_up`): found dates and the tasks the
    // reader gave a time, soonest first, a reminder made from a date shown
    // once. Each date row is the found date itself, so hiding or reminding
    // works from here as it does in the note.
    final ComingUp merged = _archived ? ComingUp.none : _coming();
    final List<Object> all = merged.isEmpty
        ? <Object>[...coming.dates]
        : <Object>[
            for (final ComingItem item in merged.items)
              if (item.kind == 'date')
                ...coming.dates.where(
                  (FoundDate d) =>
                      d.note == item.note &&
                      d.block == item.block &&
                      d.said == item.said,
                )
              else
                item,
          ];
    final int total = merged.isEmpty ? coming.total : merged.total;
    final List<Object> shown = _allDates ? all : all.take(_fewDates).toList();
    final DateTime now = DateTime.now();
    return KeyedSubtree(
      key: _at[DeskPart.comingUp],
      child: all.isEmpty
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: PaperSpace.s5),
                PaperLabel('Coming up · $total', gutter: 0),
                for (final Object row in shown)
                  if (row is FoundDate)
                    FoundDateRow(
                      date: row,
                      // The toast's Undo can come after You is hidden.
                      after: () {
                        if (mounted) setState(() {});
                      },
                    )
                  else if (row is ComingItem)
                    PaperRow(
                      title: row.title,
                      sub:
                          'To do · ${daySaid(row.start, now)}, '
                          '${clockSaid(row.start)}',
                      chevron: true,
                      onTap: (BuildContext at) => showTask(at, row.task ?? ''),
                    ),
                if (all.length > shown.length)
                  PaperRow(
                    title: '${all.length - shown.length} more',
                    sub: 'Every date and time in what you kept',
                    onTap: (_) => setState(() => _allDates = true),
                  ),
                PaperRow(
                  title: 'To do',
                  sub: 'Your tasks, and what your notes say to do',
                  chevron: true,
                  rule: false,
                  onTap: (BuildContext row) => showTasks(row),
                ),
              ],
            ),
    );
  }

  /// The labels, pinned first, the grid and the archive.
  Widget _notes(BuildContext context, NoteShelf shelf) {
    final List<ShelfNote> pinned = <ShelfNote>[
      for (final ShelfNote note in shelf.notes)
        if (note.pinned && !_archived) note,
    ];
    final List<ShelfNote> rest = <ShelfNote>[
      for (final ShelfNote note in shelf.notes)
        if (!note.pinned || _archived) note,
    ];
    return KeyedSubtree(
      key: _at[DeskPart.notes],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: PaperSpace.s5),
          PaperLabel(_archived ? 'Archive' : 'Notes', gutter: 0),
          const SizedBox(height: PaperSpace.s3),
          if (_archived)
            Padding(
              padding: const EdgeInsets.only(bottom: PaperSpace.s3),
              child: Text(
                'Put away, never lost. Still searched and linked, and their '
                'cards are still asked.',
                style: PaperType.body.copyWith(
                  color: Paper.of(context).inkSoft,
                ),
              ),
            ),
          if (shelf.labels.isNotEmpty) ...<Widget>[
            Wrap(
              spacing: PaperSpace.s2,
              runSpacing: PaperSpace.s2,
              children: <Widget>[
                _Choice(
                  chosen: _label.isEmpty,
                  onTap: () => _choose(''),
                  child: LabelChip(
                    label: '',
                    words: 'All',
                    chosen: _label.isEmpty,
                  ),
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
            const SizedBox(height: PaperSpace.s3),
          ],
          if (pinned.isNotEmpty) ...<Widget>[
            _Small('Pinned · ${pinned.length}'),
            NoteGrid(notes: pinned),
            const SizedBox(height: PaperSpace.s4),
          ],
          if (rest.isNotEmpty) ...<Widget>[
            if (pinned.isNotEmpty) _Small('Others · ${rest.length}'),
            NoteGrid(notes: rest),
            const SizedBox(height: PaperSpace.s2),
          ],
          if (!_archived && shelf.notes.isEmpty && _label.isEmpty)
            // A place, stated once, never a nag: it says the same thing on
            // the day after a long silence as after an evening of writing.
            PaperRow(
              title: 'Write a note',
              // Short enough to fit one line at every width (ADR-0164): the
              // longer hint about links and labels was cut off mid-word
              // here, and belongs in the editor.
              sub: 'Anything worth keeping, in your own words',
              chevron: true,
              onTap: (BuildContext row) => writeNote(row),
            ),
          if (!_archived && shelf.archived > 0)
            PaperRow(
              title: 'Archive',
              sub: '${shelf.archived} put away',
              chevron: true,
              onTap: (_) => _shelve(true),
            ),
          if (_archived)
            PaperRow(
              title: 'Back to your notes',
              chevron: true,
              onTap: (_) => _shelve(false),
            ),
        ],
      ),
    );
  }

  /// What sits below the three ideas: the names reached for and never
  /// written, and the reader's own topics.
  List<Widget> _further(BuildContext context) {
    final Paper p = Paper.of(context);
    final CoreView view = widget.view;
    return <Widget>[
      if (!_archived && view.wanted.isNotEmpty) ...<Widget>[
        const SizedBox(height: PaperSpace.s5),
        const PaperLabel('Reached for, never written', gutter: 0),
        const SizedBox(height: PaperSpace.s2),
        Text(
          'Names you linked to. Each one is a note you already think should '
          'exist.',
          style: PaperType.small.copyWith(color: p.inkFaint),
        ),
        for (final String wanted in view.wanted)
          _WantedRow(title: wanted, view: view),
      ],
      // **What no syllabus here holds** (ADR-0090): the reader's own topics,
      // each holding the cards they wrote about it. Straight on from the
      // notes (ADR-0164), under the rule the row above drew.
      PaperRow(
        title: view.yours.isEmpty ? 'A topic of your own' : 'Your own topics',
        titleLines: 2,
        sub: view.yours.isEmpty
            ? 'For anything your roadmaps do not cover'
            : '${view.yours.length} '
                  '${view.yours.length == 1 ? "topic" : "topics"}',
        chevron: true,
        rule: false,
        onTap: (BuildContext row) => showYours(row),
      ),
    ];
  }
}

/// What was kept to read, by its queue, or nothing when nothing was kept.
///
/// **Absent, not empty.** A heading over an empty queue is a hole advertised;
/// saving happens in the browser and from any app's Share, and the first thing
/// kept makes this appear.
class _Saved extends StatelessWidget {
  const _Saved({required this.library});

  final LibraryView library;

  @override
  Widget build(BuildContext context) {
    if (library.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Shelf(
          title: 'To read',
          count: library.inboxCount,
          items: library.inbox,
        ),
        _Shelf(title: 'Later', count: library.laterCount, items: library.later),
        _Shelf(
          title: 'Archived',
          count: library.archivedCount,
          items: library.archived,
        ),
      ],
    );
  }
}

/// One triage state, or nothing when it holds nothing.
///
/// A heading with no rows under it is a promise the screen did not keep, so an
/// empty shelf is absent rather than shown empty.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.title, required this.count, required this.items});

  final String title;
  final int count;
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: PaperSpace.s5),
        // **The count is the core's**, never `items.length` — the list may be
        // capped and the number never is.
        PaperLabel('$title · $count', gutter: 0),
        for (int i = 0; i < items.length; i++)
          _ItemRow(item: items[i], rule: i < items.length - 1),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, this.rule = true});

  final Item item;

  /// The hairline under the row; off for the last of its shelf.
  final bool rule;

  @override
  Widget build(BuildContext context) {
    // The subline is a temperature only when there is nothing more specific to
    // say about the capture, so the pip appears exactly when the word it
    // qualifies is there to be qualified.
    final String sub = _subtitle();
    final Temperature t = heatToken(item.heat);
    final String title = item.title.isEmpty ? item.url : item.title;
    return PaperRow(
      title: title,
      sub: sub,
      // The pip only beside its word (I-35).
      mark: sub == t.word ? Pip(t, size: 6 * drawScale(context)) : null,
      chevron: true,
      rule: rule,
      // The page itself (ADR-0115): open it, be brought back to it, and see
      // what else is about the same thing.
      onTap: (BuildContext row) => showKeptPage(
        row,
        capture: item.id,
        title: item.title,
        url: item.url.isEmpty ? null : item.url,
        remindAt: item.remindAt,
      ),
    );
  }

  /// How long it is, and how much of it has been worked.
  ///
  /// **No reading time is invented for an image.** A screenshot has no word
  /// count and never will, so the core reports none and this says nothing rather
  /// than guessing a couple of minutes.
  String _subtitle() {
    final List<String> parts = <String>[];
    // First, because it is the one thing on the row the reader chose.
    final DateTime? back = item.remindAt;
    if (back != null) parts.add(backWhen(back, DateTime.now()));
    final int? minutes = item.minutes;
    if (minutes != null && minutes > 0) parts.add('$minutes min');
    if (item.highlights > 0) {
      parts.add(
        item.highlights == 1 ? '1 highlight' : '${item.highlights} highlights',
      );
    }
    if (parts.isEmpty) return heatToken(item.heat).word;
    return parts.join(' · ');
  }
}

/// The answer to a question, from what the reader kept (ADR-0129). Absent
/// when the query is not a question. Shared with Ask (ADR-0150).
class KeptAnswer extends StatelessWidget {
  const KeptAnswer({super.key, required this.asked, required this.question});

  final Asked asked;

  /// What was asked, as typed.
  final String question;

  @override
  Widget build(BuildContext context) {
    if (!asked.asking) return const SizedBox.shrink();
    final Paper p = Paper.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: PaperSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const PaperLabel('From what you kept', gutter: 0),
          const SizedBox(height: PaperSpace.s3),
          Text(asked.said, style: PaperType.body.copyWith(color: p.inkSoft)),
          if (asked.cited.isNotEmpty) ...<Widget>[
            // **Worded by the reader's own AI, on a tap** (ADR-0143): only
            // with their grant, and only from the passages below.
            if (asked.lend) ...<Widget>[
              const SizedBox(height: 10),
              AiSaid(
                key: ValueKey<String>('ask:$question'),
                about: Asking.question,
                subject: question,
                offer: 'Word this with your AI',
              ),
            ],
            const SizedBox(height: PaperSpace.s2),
            for (int i = 0; i < asked.cited.length; i++)
              PaperRow(
                title: asked.cited[i].kind == 'note'
                    ? 'Your note “${asked.cited[i].title}”'
                    : asked.cited[i].title,
                sub: asked.cited[i].passage,
                subLines: 4,
                chevron: true,
                rule: i < asked.cited.length - 1,
                onTap: (BuildContext at) => asked.cited[i].kind == 'note'
                    ? showNote(at, asked.cited[i].id)
                    : showKeptPage(
                        at,
                        capture: asked.cited[i].id,
                        title: asked.cited[i].title,
                      ),
              ),
          ],
        ],
      ),
    );
  }
}

/// What a search found, in the core's order, or one line saying nothing was.
/// Shared with Ask (ADR-0150).
class FoundList extends StatelessWidget {
  const FoundList({super.key, required this.found});

  final Found found;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    if (found.hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: PaperSpace.s4),
        child: Text(
          'Nothing you wrote or kept says “${found.query}”.',
          style: PaperType.body.copyWith(color: p.inkSoft),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: PaperSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaperLabel('Found · ${found.hits.length}', gutter: 0),
          for (int i = 0; i < found.hits.length; i++)
            FoundRow(hit: found.hits[i], rule: i < found.hits.length - 1),
        ],
      ),
    );
  }
}

/// One thing found: what it is, and the passage that matched.
///
/// **The passage is the content, so it may take two lines** - it is what the
/// reader recognises the right one by, as a roadmap's blurb is. Also what a
/// watch rule brings to Today (ADR-0183).
class FoundRow extends StatelessWidget {
  const FoundRow({super.key, required this.hit, this.rule = true});

  final FoundHit hit;

  /// The hairline under the row; off for the last of a list.
  final bool rule;

  @override
  Widget build(BuildContext context) => PaperRow(
    title: hit.title.isEmpty ? 'Untitled' : hit.title,
    sub: foundSaid(hit),
    subLines: 2,
    chevron: true,
    rule: rule,
    onTap: (BuildContext row) => openFound(row, hit),
  );
}

/// What a found thing is, and the words that matched: the line under its
/// title wherever it is listed.
String foundSaid(FoundHit hit) {
  final String what = switch (hit.kind) {
    FoundKind.note => 'Note',
    FoundKind.highlight => 'Marked passage',
    FoundKind.capture when hit.inPage => 'In a kept page',
    FoundKind.capture => 'Kept page',
  };
  return <String>[
    hit.guessed ? '$what, near what you typed' : what,
    if (hit.excerpt.isNotEmpty) hit.excerpt,
  ].join(' · ');
}

/// Opens what was found: its note, or the kept page it is in.
void openFound(BuildContext context, FoundHit hit) {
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
    child: PaperPress(
      squish: true,
      button: false,
      onTap: onTap,
      child: ConstrainedBox(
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

    return PaperRow(
      title: title,
      sub: concept == null ? 'Not written yet' : 'Also a concept on your map',
      chevron: true,
      onTap: (BuildContext row) => concept == null
          ? writeNote(row, titled: title)
          : showConcept(row, concept),
    );
  }
}

/// Opens what the core brought back: the note, or the kept page.
void openResurfaced(BuildContext context, Resurfaced back) {
  if (back.kind == 'note') {
    showNote(context, back.id);
  } else {
    showKeptPage(context, capture: back.id, title: back.title);
  }
}

/// A small heading inside a section - *Pinned*, *Others* - under the
/// section's own label, so it never competes with it.
class _Small extends StatelessWidget {
  const _Small(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: PaperSpace.s2),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: PaperType.small.copyWith(color: Paper.of(context).inkFaint),
      ),
    ),
  );
}
