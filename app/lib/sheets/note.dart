/// One note, open and being written.
///
/// ## The one call this screen makes
///
/// It hands the core the text somebody typed and the core answers the ops. The
/// surface never decides what a block is, never diffs, and never writes a block
/// op of its own — and that is not tidiness. `blocks::reconcile` works out which
/// existing block each new line *is*, which is what keeps a block's id stable
/// when the paragraph above it is rewritten (invariant I-7). A surface diffing
/// for itself would break every highlight and card anchored below an inserted
/// paragraph, on the first insert, silently.
///
/// ## Saving
///
/// **A save that changes nothing writes nothing**, so an idle autosave costs one
/// call across the boundary and no ops at all. That is what makes it safe to
/// save on a pause, on the button, and once more on the way out.
///
/// The pause is five seconds rather than one. Every save is real history in an
/// append-only log that is replayed at every launch, so a keystroke-by-keystroke
/// autosave would be a thousand ops for one evening's writing and would make
/// "what did I edit last Tuesday" unanswerable — which is the question the log
/// exists to answer.
///
/// ## What is drawn under the text, and why it is drawn at all
///
/// Links out, links in, and tags. All three are the core's answers, none of them
/// is parsed here, and they update when a save lands rather than as the reader
/// types — because until a save lands they are not true.
library;

import 'dart:async';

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
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'card.dart';
import 'come_back.dart';
import 'concept.dart';
import 'found_date.dart';
import 'notes.dart';
import 'page.dart';
import 'tasks.dart';

/// How long a pause counts as having stopped typing.
const Duration _idleFor = Duration(seconds: 5);

/// What the note sheet is called, above it: its name is the first field
/// in it, written there rather than said twice.
const String noteTitle = 'Note';

/// Opens one note, grown out of [origin]: a form, with *Save* in
/// reach above the keyboard.
void showNote(BuildContext origin, String noteId) {
  showFormSheet(
    origin,
    title: noteTitle,
    form: (BuildContext c) => NoteSheet(noteId: noteId, view: CoreHost.of(c)),
  );
}

/// The editor.
class NoteSheet extends StatefulWidget {
  const NoteSheet({super.key, required this.noteId, required this.view});

  /// Which note. Its text is read from the core, never passed in — a note
  /// handed down as a string is a second copy that can disagree with the log.
  final String noteId;

  /// Everything the core currently says, for resolving what a link points at.
  /// Passed in like every other sheet, so the camera can photograph this
  /// standing alone.
  final CoreView view;

  @override
  State<NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<NoteSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();

  /// Fires once the reader has stopped typing for [_idleFor].
  Timer? _idle;

  /// The core's own answer for this note, refreshed after every save. Null
  /// until the first read, and for a note that does not exist.
  NotePage? _page;

  /// The concepts this note names, as last saved - the core reading the note
  /// against the syllabus and the reader's own topics (ADR-0090). Nothing is
  /// written to make it so; it is the note, read again.
  List<NamedConcept> _named = const <NamedConcept>[];

  /// The lines of this note holding the reader's words (ADR-0104), as the
  /// core found them in what was last saved.
  List<KeywordHit> _hits = const <KeywordHit>[];

  /// The lines of this note that say what the reader will do (ADR-0116), as
  /// last saved, each saying whether it is on the list.
  NoteIntentions _intentions = NoteIntentions.none;

  /// What else the reader kept about the same thing (ADR-0115), as last saved.
  /// Asked on a save rather than per build, which is per keystroke.
  List<RelatedRow> _related = const <RelatedRow>[];

  /// What was last written, so an unchanged save can be skipped before it costs
  /// a call rather than after.
  String _savedBody = '';
  String _savedTitle = '';

  /// Held rather than looked up on the way out: [dispose] has no context to ask
  /// with, and the last save is the one that matters most.
  CoreHostState? _host;

  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _host = CoreHost.maybeActOn(context);
    if (_loaded) return;
    _loaded = true;
    _read();
    final NotePage? page = _page;
    if (page != null) {
      _body.text = page.source;
      _title.text = page.title ?? '';
      _savedBody = page.source;
      _savedTitle = page.title ?? '';
    }
    _body.addListener(_touched);
    _title.addListener(_touched);
  }

  @override
  void dispose() {
    _idle?.cancel();
    _body.removeListener(_touched);
    _title.removeListener(_touched);

    // **The last save, and the reason it is deferred by a frame.** A sheet is
    // dismissed by a tap on the scrim or a flick of the handle, both of which
    // land mid-frame; writing an op there would call `setState` on the host
    // while the tree above is still building. A post-frame callback is after
    // everything, and the values it needs are captured before this object is
    // gone.
    final CoreHostState? host = _host;
    final String body = _body.text;
    final String title = _title.text.trim();
    final String wasBody = _savedBody;
    final String wasTitle = _savedTitle;
    final String note = widget.noteId;
    if (host != null && (body != wasBody || title != wasTitle)) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (!host.mounted) return;
        host.act((Brain brain) {
          final DateTime now = DateTime.now();
          if (title != wasTitle && title.isNotEmpty) {
            brain.titleNote(noteId: note, title: title, at: now);
          }
          if (body != wasBody) {
            brain.saveNote(noteId: note, text: body, at: now);
          }
        });
      });
    }

    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  /// Reads the core's answer for this note. Never touches the controllers.
  ///
  /// Reloading the text under somebody who is typing is the one thing an editor
  /// must never do, so the text is read exactly once — in
  /// [didChangeDependencies] — and everything after that only refreshes what is
  /// drawn *around* it.
  void _read() {
    final Brain? brain = _host?.brain;
    if (brain == null) return;
    _page = NotePage.parse(brain.notePage(widget.noteId));
    _named = NamedConcept.parseAll(brain.conceptsInNote(widget.noteId));
    _hits = <KeywordHit>[
      for (final NoteHits n in NoteHits.parseAll(brain.keywordsInNotes()))
        if (n.note == widget.noteId) ...n.hits,
    ];
    _related = RelatedRow.parse(brain.related(note: true, id: widget.noteId));
    _intentions = NoteIntentions.parse(
      brain.noteIntentions(note: widget.noteId),
    );
  }

  /// One line onto the list (ADR-0116): saved first, so the core reads the
  /// line as it is on the page, and undone from the toast.
  void _take(NoteIntention found) {
    _save();
    final CoreHostState? host = _host;
    if (host == null) return;
    String? made;
    host.act(
      (Brain brain) => made = brain.addNoteIntention(
        noteId: widget.noteId,
        blockId: found.block,
        line: found.line,
        at: DateTime.now(),
      ),
    );
    final String? task = made;
    if (task == null) return;
    Feel.done();
    unawaited(host.nudges.ask());
    _read();
    if (mounted) setState(() {});
    ShellScope.maybeOf(context)?.say?.call(
      'Added to To do',
      action: 'Undo',
      onAction: () {
        host.act((Brain b) => b.dropTask(task, DateTime.now()));
        _read();
        if (mounted) setState(() {});
      },
    );
  }

  /// Opens the card maker on this note, saving first so the drafts and the
  /// topics are drawn from what is on the page rather than what was.
  void _makeCards(BuildContext row) {
    _save();
    final String title = _title.text.trim();
    showCardMaker(
      row,
      note: widget.noteId,
      candidates: _named,
      suggested: title.isEmpty ? null : title,
    );
  }

  void _touched() {
    _idle?.cancel();
    _idle = Timer(_idleFor, _save);
    // The status line says "not saved" as soon as anything is typed, and it is
    // the only thing that redraws per keystroke.
    if (mounted) setState(() {});
  }

  /// Writes whatever has changed, and refreshes what is drawn around the text.
  void _save() {
    _idle?.cancel();
    final CoreHostState? host = _host;
    if (host == null) return;
    final String body = _body.text;
    final String title = _title.text.trim();
    if (body == _savedBody && title == _savedTitle) return;

    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      // A blank title is refused by the core rather than stored as an empty
      // string, so clearing a name leaves the last one standing. Renaming is a
      // rename; there is no "untitle".
      if (title != _savedTitle && title.isNotEmpty) {
        brain.titleNote(noteId: widget.noteId, title: title, at: now);
      }
      if (body != _savedBody) {
        brain.saveNote(noteId: widget.noteId, text: body, at: now);
      }
    });
    _savedBody = body;
    _savedTitle = title;
    _read();
    if (mounted) setState(() {});
  }

  /// Saves, then leaves.
  void _done() {
    _save();
    Grown.close(context);
  }

  /// Follows a link, saving first so the note being left is on disk.
  void _follow(void Function() go) {
    _save();
    go();
  }

  /// Ticks or unticks one box (ADR-0110).
  ///
  /// **Saved first, reloaded after**, and only then: whatever was typed is
  /// written before the core rewrites the box's line, and the text the editor
  /// holds is replaced with the core's own source only once the tick has
  /// landed - so a tick can never lose a word, and the editor never shows a
  /// box the log disagrees with.
  void _tick(NoteBox box) {
    _save();
    final CoreHostState? host = _host;
    if (host == null) return;
    host.act(
      (Brain brain) => brain.checkNote(
        noteId: widget.noteId,
        blockId: box.block,
        done: !box.done,
        at: DateTime.now(),
      ),
    );
    _read();
    final NotePage? page = _page;
    if (page != null) {
      _body.removeListener(_touched);
      _savedBody = page.source;
      _body.text = page.source;
      _body.addListener(_touched);
    }
    if (mounted) setState(() {});
  }

  /// Keeps it at the top of the shelf and of Today, or lets go of it.
  void _pin(bool pinned) {
    _save();
    _host?.act(
      (Brain brain) => brain.pinNote(widget.noteId, pinned, DateTime.now()),
    );
    _read();
    if (mounted) setState(() {});
  }

  /// Puts it away at once, and offers it back from the toast. **Undo beats
  /// confirm** (`mobile-ux`): nothing is lost by archiving, so nothing is asked.
  void _archive() {
    _save();
    final CoreHostState? host = _host;
    if (host == null) return;
    final String note = widget.noteId;
    if (!sheetWrite(
      host,
      (Brain brain) => brain.archiveNote(note, true, DateTime.now()),
    )) {
      return;
    }
    sheetDone(
      context,
      'Put away',
      action: 'Undo',
      onAction: () => sheetWrite(
        host,
        (Brain brain) => brain.archiveNote(note, false, DateTime.now()),
      ),
    );
  }

  /// Brings it back to the shelf, pinned again if it was.
  void _restore() {
    _host?.act(
      (Brain brain) => brain.archiveNote(widget.noteId, false, DateTime.now()),
    );
    _read();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final CoreView view = widget.view;
    final NotePage? page = _page;
    final bool dirty =
        _body.text != _savedBody || _title.text.trim() != _savedTitle;
    // Asked on every build rather than kept: the dates follow what was last
    // saved, and a date hidden from its own sheet above this one must go.
    final Brain? brain = _host?.brain;
    final FoundDates found = brain == null || page == null
        ? FoundDates.none
        : FoundDates.parse(brain.foundDates(note: widget.noteId));

    Widget section(String label, List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[PaperLabel(label, gutter: 0), ...rows],
    );

    final bool kept = page != null && (page.words > 0 || page.title != null);
    return FormSheet(
      // *Save* as every form has it: ready while something is not written
      // down, and closing once it is. Leaving without it saves too - the
      // title's *Close*, back, a flick - so it is never the only way out.
      foot: FormFoot(save: 'Save', onSave: dirty ? _done : null),
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            PaperField(
              controller: _title,
              hint: 'Untitled',
              style: PaperType.sheet,
              capitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: PaperSpace.s3),
            PaperField(
              controller: _body,
              hint: 'Write. [[Link]] to another note, #tag it, - list it.',
              rows: 9,
              autofocus: page == null || page.source.isEmpty,
            ),
            const SizedBox(height: PaperSpace.s2),
            Text(
              _standing(page: page, dirty: dirty),
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ],
        ),
        // **The dates in it** (ADR-0111): read out of what was saved, each one
        // tap from the calendar or a reminder. This is also what a screenshot
        // or a message offers the moment it is kept, because keeping one
        // opens this.
        if (found.dates.isNotEmpty)
          section(
            found.total == 1
                ? 'A date in this note'
                : 'Dates in this note · ${found.total}',
            <Widget>[
              for (final FoundDate date in found.dates)
                FoundDateRow(
                  date: date,
                  inNote: true,
                  after: () {
                    if (mounted) setState(() {});
                  },
                ),
            ],
          ),
        // **The note's boxes, to tick** (ADR-0110). The core found them and
        // says which line each one is; a tap rewrites that line and nothing
        // else, so a card made from it survives.
        if (page != null && page.boxes.isNotEmpty)
          section(
            'To tick · ${page.boxes.where((NoteBox b) => b.done).length} of '
            '${page.boxes.length} done',
            <Widget>[
              for (final NoteBox box in page.boxes)
                _BoxRow(box: box, onTap: () => _tick(box)),
            ],
          ),
        // **What the note says to do** (ADR-0116): its lines that open with
        // *remember to* and the like, and its boxes with a date - each one tap
        // from the list, and the phone's reminder.
        if (_intentions.intentions.isNotEmpty)
          section('To do in this note', <Widget>[
            for (final NoteIntention found in _intentions.intentions)
              _IntentionRow(
                found: found,
                onAdd: () => _take(found),
                onOpen: (BuildContext row, String task) =>
                    _follow(() => showTask(row, task)),
              ),
          ]),
        // **Kept like Keep** (ADR-0110): first on Today and in the grid, a
        // time to come back, and put away - each one tap, each undone the
        // same way. Offered once there is something to keep; and what turns
        // writing into practice (ADR-0090), once there is something written.
        if (kept)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!page.archived)
                PaperRow(
                  title: page.pinned ? 'Unpin' : 'Pin to the top',
                  sub: page.pinned
                      ? 'Back in its place by when you wrote it'
                      : 'First in your notes and on Today',
                  onTap: (BuildContext _) => _pin(!page.pinned),
                ),
              PaperRow(
                title: 'Remind me',
                sub: 'Come back to it at a time you pick',
                onTap: (BuildContext row) => _follow(
                  () => showComeBack(
                    row,
                    note: widget.noteId,
                    line: _title.text.trim().isNotEmpty
                        ? _title.text.trim()
                        : page.name,
                  ),
                ),
              ),
              PaperRow(
                title: page.archived ? 'Bring it back' : 'Archive',
                sub: page.archived
                    ? 'Back with your notes'
                    : 'Off Today and your notes. Still searched, still asked',
                subLines: 2,
                onTap: (BuildContext _) =>
                    page.archived ? _restore() : _archive(),
              ),
              if (page.words > 0)
                PaperRow(
                  title: 'Make cards from this',
                  sub: _named.isEmpty
                      ? 'About a topic of your own'
                      : 'About ${_named.first.title}'
                            '${_named.length > 1 ? ' or ${_named.length - 1} more' : ''}',
                  chevron: true,
                  onTap: (BuildContext row) => _makeCards(row),
                ),
            ],
          ),
        // **Where this note sits on the map**: every concept it names, each a
        // door to that concept's page. The core's reading, refreshed on save.
        if (_named.isNotEmpty)
          section('On your map', <Widget>[
            for (final NamedConcept c in _named)
              PaperRow(
                title: c.title,
                sub: isOwnConcept(c.concept)
                    ? 'Your own topic'
                    : 'Named in this note',
                chevron: true,
                onTap: (BuildContext row) =>
                    _follow(() => showConcept(row, c.concept)),
              ),
          ]),
        // **The lines that hold the reader's words** (ADR-0104) - in a
        // lecture recorded in the room, the three places that matter in forty
        // minutes. Each is a line to come back to, at a time the reader picks.
        if (_hits.isNotEmpty)
          section('Lines with your words', <Widget>[
            for (final KeywordHit hit in _hits)
              PaperRow(
                title: hit.text,
                titleLines: 2,
                sub: '${hit.words.join(', ')} · come back to it',
                onTap: (BuildContext row) => _follow(
                  () => showComeBack(
                    row,
                    note: widget.noteId,
                    line: hit.text,
                    words: hit.words,
                  ),
                ),
              ),
          ]),
        if (page != null && page.tags.isNotEmpty)
          section('Tags', <Widget>[
            const SizedBox(height: PaperSpace.s3),
            _Tags(tags: page.tags),
          ]),
        if (page != null && page.links.isNotEmpty)
          section('Links out', <Widget>[
            for (final String link in page.links)
              _LinkRow(title: link, view: view, onGo: _follow),
          ]),
        if (page != null && page.backlinks.isNotEmpty)
          section('Links in', <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: PaperSpace.s2),
              child: Text(
                'Notes that point here. Nobody edited this one to make that '
                'true.',
                style: PaperType.small.copyWith(color: p.inkFaint),
              ),
            ),
            for (final NoteRef back in page.backlinks)
              PaperRow(
                title: back.name,
                chevron: true,
                onTap: (BuildContext row) =>
                    _follow(() => showNote(row, back.id)),
              ),
          ]),
        // **What else is about this** (ADR-0115): notes and kept pages the core
        // finds by the words this one says most, each with why.
        RelatedSection(
          note: true,
          id: widget.noteId,
          given: () => _related,
          onGo: _follow,
        ),
      ],
    );
  }

  /// How long it is and whether it is written down yet.
  ///
  /// The word count is the core's — it counts the words rather than the
  /// markdown, which is why `**ratio**` is one word here and not three. It is
  /// the count *as last saved*, and says so, rather than a live number this
  /// screen worked out for itself.
  String _standing({required NotePage? page, required bool dirty}) {
    if (dirty) return 'Not saved yet';
    if (page == null || page.words == 0) return 'Nothing written yet';
    return '${page.words} ${page.words == 1 ? "word" : "words"} · saved';
  }
}

/// One line of the note that says what to do (ADR-0116): its task's title and
/// when, and either *Add* or that it is on the list already.
class _IntentionRow extends StatelessWidget {
  const _IntentionRow({
    required this.found,
    required this.onAdd,
    required this.onOpen,
  });

  final NoteIntention found;
  final VoidCallback onAdd;
  final void Function(BuildContext row, String task) onOpen;

  @override
  Widget build(BuildContext context) {
    final String? task = found.task;
    final DateTime now = DateTime.now();
    return PaperRow(
      title: found.read.title,
      sub: <String>[
        if (found.read.timed) intentionSaid(found.read, now),
        if (task != null) 'In To do',
        if (task == null && !found.read.timed) 'No date',
      ].join(' · '),
      value: task == null ? 'Add' : null,
      chevron: task != null,
      onTap: (BuildContext row) => task == null ? onAdd() : onOpen(row, task),
    );
  }
}

/// One box in the note, drawn as a box and tapped to tick (ADR-0110).
///
/// **Shape and words say ticked, never colour**: the pen ticks the box and
/// strikes the words through (I-35). A screen reader hears the state first.
class _BoxRow extends StatelessWidget {
  const _BoxRow({required this.box, required this.onTap});

  final NoteBox box;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      container: true,
      button: true,
      checked: box.done,
      label: box.text,
      onTap: onTap,
      excludeSemantics: true,
      child: PaperPress(
        fill: true,
        button: false,
        onTap: onTap,
        fillAt: const EdgeInsets.symmetric(vertical: PaperSpace.fillGap),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PaperSpace.rowMin),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: PaperSpace.s3),
            child: Row(
              children: <Widget>[
                PenTick(done: box.done, onTap: null, label: box.text),
                const SizedBox(width: PaperSpace.s3),
                Expanded(
                  child: StruckTitle(
                    text: box.text,
                    struck: box.done,
                    style: PaperType.body.copyWith(
                      color: box.done ? p.inkFaint : p.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One `[[link]]` out of this note.
///
/// Three destinations from one row, and the subtitle says which before it is
/// tapped: a note that exists, a concept the lexicon knows by that name, or a
/// name nobody has written — which becomes a new note already called that.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.title, required this.view, required this.onGo});

  final String title;
  final CoreView view;

  /// Saves this note before leaving it.
  final void Function(void Function()) onGo;

  @override
  Widget build(BuildContext context) {
    final NoteRow? note = _noteTitled(view, title);
    final String? concept = note == null ? conceptNamed(view, title) : null;

    return PaperRow(
      title: title,
      sub: switch ((note, concept)) {
        // A note that exists but holds nothing says so. "0 words" reads as a
        // failure to write; "Empty" is a page waiting, which is what it is.
        (final NoteRow found, _) =>
          found.isBlank
              ? 'Empty'
              : '${found.words} ${found.words == 1 ? "word" : "words"}',
        (_, final String _) => 'A concept on your map',
        _ => 'Not written yet · tap to start it',
      },
      chevron: true,
      onTap: (BuildContext row) => onGo(() {
        if (note != null) {
          showNote(row, note.id);
        } else if (concept != null) {
          showConcept(row, concept);
        } else {
          writeNote(row, titled: title);
        }
      }),
    );
  }
}

/// The note the reader called [title], if there is one.
///
/// **Titles are not unique and this takes the first**, which is the same rule
/// the core's own link resolution uses. Two notes with one name is a thing
/// people do, and refusing to follow the link would be worse than following it
/// to the older of the two.
NoteRow? _noteTitled(CoreView view, String title) {
  final String wanted = title.toLowerCase();
  for (final NoteRow note in view.notes) {
    if ((note.title ?? '').toLowerCase() == wanted) return note;
  }
  return null;
}

/// Every `#tag` in the note, as words.
///
/// **No colour.** Colour means a learning temperature in this app and a tag is
/// not one, so these are ink on a sunk surface like every other neutral thing.
class _Tags extends StatelessWidget {
  const _Tags({required this.tags});

  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Wrap(
      spacing: PaperSpace.s2,
      runSpacing: PaperSpace.s2,
      children: <Widget>[
        for (final String tag in tags)
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.sunk,
              borderRadius: BorderRadius.circular(PaperRadius.action),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Text(
                '#$tag',
                style: PaperType.small.copyWith(color: p.inkSoft),
              ),
            ),
          ),
      ],
    );
  }
}

/// What else the reader kept about the same thing as one note or one page,
/// each with the core's reason - or nothing at all, when nothing is.
///
/// **Absent beats empty.** Most things are related to nothing yet, and a
/// heading over nothing would be a promise the sheet did not keep.
class RelatedSection extends StatelessWidget {
  const RelatedSection({
    super.key,
    required this.note,
    required this.id,
    this.given,
    this.onGo,
  });

  /// Whether [id] is a note rather than a kept page.
  final bool note;

  final String id;

  /// The rows, for a test or the camera; null asks the core.
  final List<RelatedRow> Function()? given;

  /// Runs before a row opens what it names - the note editor saves first.
  final void Function(void Function() go)? onGo;

  @override
  Widget build(BuildContext context) {
    final List<RelatedRow> rows = relatedRows(
      context,
      note: note,
      id: id,
      given: given,
    );
    if (rows.isEmpty) return const SizedBox.shrink();
    final void Function(void Function()) go =
        onGo ?? (void Function() open) => open();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const PaperLabel('About the same thing', gutter: 0),
        for (final RelatedRow row in rows)
          PaperRow(
            title: row.title.isEmpty ? 'Untitled' : row.title,
            sub: row.why,
            chevron: true,
            onTap: (BuildContext at) => go(
              () => row.isNote
                  ? showNote(at, row.id)
                  : showKeptPage(
                      at,
                      capture: row.id,
                      title: row.title,
                      url: row.url,
                    ),
            ),
          ),
      ],
    );
  }
}

/// One date in a list: what it is, then when and where.
class FoundDateRow extends StatelessWidget {
  const FoundDateRow({
    super.key,
    required this.date,
    this.inNote = false,
    this.after,
  });

  final FoundDate date;
  final bool inNote;
  final VoidCallback? after;

  @override
  Widget build(BuildContext context) => PaperRow(
    title: date.title,
    sub: foundDateSaid(date, DateTime.now()),
    chevron: true,
    onTap: (BuildContext row) =>
        showFoundDate(row, date, inNote: inNote, after: after),
  );
}
