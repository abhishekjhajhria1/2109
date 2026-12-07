/// The + Ask sheet (ADR-0191): add anything, or ask. Grown out of the + Ask
/// key on the bar, over whatever screen the reader is on.
///
/// Top to bottom, as drawn and approved on 6 Dec 2026:
///
/// - **the field** - "Add anything or ask", sunk, the one place to type;
/// - **one quiet example** under it, not a list of prompts;
/// - **Or bring something in** - Photo, Scan, Record, PDF and *+ A glass*,
///   each the way the app already brings that thing in;
/// - **the reading**, once the typing pauses: what the core read the words
///   as - a title, a line, and, when it changes the day, the one ink button
///   that does it, with *Nothing changes until you tap* under it. An answer
///   that changes nothing says *Answered on this phone* instead.
///
/// **Enter never writes.** It is Go: the whole of Ask's cascade - a job, a
/// search, what was kept, the phone's own model - answered as a thread
/// under the field, with each answer's offers waiting for their own tap, as
/// on the old Ask screen ([AskingThread], the same code). Only the reading's
/// ink button and an offer's tap write anything, so the sentence under the
/// reading is literally true (rule 4).
///
/// Every word the reading shows is the core's ([readingOf]). The sheet's
/// own lines are interface: the placeholder, the section label, the five
/// ways in, the two sentences under a reading.
library;

import 'dart:async';

import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/services.dart'
    show TextCapitalization, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/asking.dart';
import '../core/brain.dart';
import '../core/shot.dart' as edge;
import '../core/view.dart';
import '../design/feel.dart';
import '../design/motion.dart' show reduced;
import '../design/paper/kit.dart';
import '../design/paper/pict.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../screens/chat.dart' show AskingThread, SaidCard, placeOf;
import '../shell/bar.dart' show AskFace;
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'document.dart';
import 'doors.dart';
import 'listen.dart';
import 'shot.dart';

/// What the core reads the words as while they are typed; [readingOf] by
/// default, literal readings in a test.
typedef Reader = Reading? Function(String said, DateTime at);

/// The sheet's body. [origin] is the key's own context, which outlives the
/// sheet: what the sheet opens after it closes (a photo's review, the
/// recorder) opens from there.
class PlusSheet extends StatefulWidget {
  const PlusSheet({
    super.key,
    required this.origin,
    this.read,
    this.answer,
    this.add,
    this.doDeed,
    this.understand,
    this.record,
    this.doors,
    this.autofocus = true,
  });

  final BuildContext origin;

  /// The Atlas and Review, which only the app's root can open. With them,
  /// the sheet offers the places in the app the words name (ADR-0155), as
  /// the Ask screen did; without them, none.
  final RootDoors? doors;

  /// The reading as the words are typed; the core by default.
  final Reader? read;

  /// Go's answers; the core by default.
  final Answerer? answer;

  /// Puts what was said on the list and answers the task's id.
  final String? Function(String said, DateTime at)? add;

  /// Writes an offered change.
  final void Function(Deed deed)? doDeed;

  /// The phone's own model, for words the rules found nothing in.
  final Future<Understood?> Function(String said)? understand;

  /// Writes a life op - *+ A glass* - in place of the core, in a test.
  final void Function(String kind, Map<String, Object?> fields)? record;

  /// Whether the keyboard comes up with the sheet: the key was the reader
  /// saying they want to type. Off in the camera.
  final bool autofocus;

  @override
  State<PlusSheet> createState() => _PlusSheetState();
}

class _PlusSheetState extends State<PlusSheet> with AskingThread<PlusSheet> {
  /// The one quiet example: a reminder, the thing most often said first.
  static const String _try = 'Remind me to email Prof. Mehta at 6';

  final TextEditingController _words = TextEditingController();
  final FocusNode _focus = FocusNode();

  /// Waits for the typing to pause before reading: about 150 ms, so a
  /// reading does not flicker through every half-typed word.
  Timer? _pause;

  /// What the words read as now, or null.
  Reading? _reading;

  @override
  Answerer? get givenAnswer => widget.answer;
  @override
  String? Function(String said, DateTime at)? get givenAdd => widget.add;
  @override
  void Function(Deed deed)? get givenDeed => widget.doDeed;
  @override
  Future<Understood?> Function(String said)? get givenUnderstand =>
      widget.understand;

  @override
  void initState() {
    super.initState();
    _words.addListener(_typed);
  }

  @override
  void dispose() {
    _pause?.cancel();
    _words.removeListener(_typed);
    _words.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _typed() {
    _pause?.cancel();
    if (_words.text.trim().isEmpty) {
      if (_reading != null) setState(() => _reading = null);
      setState(() {});
      return;
    }
    _pause = Timer(const Duration(milliseconds: 150), _readNow);
    setState(() {});
  }

  void _readNow() {
    if (!mounted) return;
    final String said = _words.text;
    final DateTime at = DateTime.now();
    final Reader? given = widget.read;
    final Reading? r = given != null
        ? given(said.trim(), at)
        : readingOf(context, said, at);
    setState(() => _reading = r);
  }

  /// Go: the whole cascade, answered under the field. Writes nothing.
  void _go() {
    _pause?.cancel();
    if (!ask(_words.text.trim())) return;
    _words.clear();
    setState(() => _reading = null);
  }

  /// The reading's ink button: the one thing on the sheet that writes.
  void _keep(Reading r) {
    // The words the reading on screen was read from: typing on within the
    // pause leaves the old reading showing, and the button keeps what it
    // says, never the newer words under the older title and time.
    final String said = r.words ?? _words.text.trim();
    final ShellScope? shell = ShellScope.maybeOf(context);
    final Deed? deed = r.deed;
    if (deed != null) {
      if (!writeDeed(deed)) return;
      Grown.close(context, then: () => shell?.say?.call(deed.done));
      return;
    }
    if (r.intention != null) {
      final String? task = addSaid(said);
      if (task == null) return;
      // The sheet goes home into the key; the row is on Today when it
      // gets there, and the toast follows.
      Grown.close(context, then: sayingAdded(task));
    }
  }

  /// Closes the sheet, then opens what comes next from the key, which is
  /// still there.
  void _thenOpen(void Function(BuildContext origin) open) {
    final BuildContext origin = widget.origin;
    Grown.close(
      context,
      then: () {
        if (origin.mounted) open(origin);
      },
    );
  }

  Future<void> _photos() async {
    final edge.SharedShots? chosen = await edge.pickPhotos();
    if (!mounted || chosen == null) return;
    _thenOpen((BuildContext o) => showShots(o, chosen.uris));
  }

  Future<void> _scan() async {
    final edge.Scanned scanned = await edge.scanPages();
    if (!mounted) return;
    final String? pdf = scanned.pdf;
    if (pdf == null) {
      if (scanned.noScanner) {
        ShellScope.maybeOf(
          context,
        )?.say?.call('This phone has no scanner. Choose Photo instead.');
      }
      return;
    }
    _thenOpen((BuildContext o) => showDocument(o, pdf));
  }

  Future<void> _pdf() async {
    final String? uri = await edge.pickPdf();
    if (!mounted || uri == null) return;
    _thenOpen((BuildContext o) => showDocument(o, uri));
  }

  /// *+ A glass*: logged at once, as the water sheet's own button is, with
  /// Undo that takes it back.
  void _glass() {
    void write(int glasses) {
      final void Function(String, Map<String, Object?>)? given = widget.record;
      final Map<String, Object?> f = <String, Object?>{'glasses': glasses};
      if (given != null) {
        given('water', f);
      } else {
        CoreHost.maybeActOn(context)?.act((Brain b) => b.lifeOp('water', f));
      }
    }

    write(1);
    Feel.done();
    final ShellScope? shell = ShellScope.maybeOf(context);
    final void Function(String, Map<String, Object?>)? given = widget.record;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    shell?.say?.call(
      'A glass of water logged',
      action: 'Undo',
      onAction: () {
        final Map<String, Object?> back = <String, Object?>{'glasses': -1};
        if (given != null) {
          given('water', back);
        } else {
          host?.act((Brain b) => b.lifeOp('water', back));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool typing = _words.text.trim().isNotEmpty;
    final Reading? r = typing ? _reading : null;

    final Widget stage;
    if (r != null) {
      stage = _ReadingView(
        key: ValueKey<String>('${r.title}\u0000${r.line}'),
        reading: r,
        onKeep: () => _keep(r),
      );
    } else if (thread.isNotEmpty && !typing) {
      // Newest first, under the field where the eye is.
      stage = Column(
        key: const ValueKey<String>('thread'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = thread.length - 1; i >= 0; i--)
            SaidCard(
              exchange: thread[i],
              added: added.contains(i),
              onAdd: () => addAt(i),
              // An answer about the day links to where it is seen whole.
              place: placeOf(thread[i].told, widget.doors),
              onPlace: _thenOpen,
              did: did.contains(i),
              onDo: () => doAt(i),
            ),
        ],
      );
    } else if (!typing) {
      stage = Column(
        key: const ValueKey<String>('idle'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Try(
            words: _try,
            onTap: () {
              _words.text = _try;
              _words.selection = const TextSelection.collapsed(
                offset: _try.length,
              );
              _readNow();
            },
          ),
          const SizedBox(height: PaperSpace.s2),
          const PaperLabel('Or bring something in', gutter: 0),
          const SizedBox(height: PaperSpace.s2),
          _Bring(
            onPhoto: _photos,
            onScan: _scan,
            onRecord: () => _thenOpen(showListen),
            onPdf: _pdf,
            onGlass: _glass,
          ),
        ],
      );
    } else {
      // Typed, and not read yet - or read as nothing the core does on its
      // own: Go answers it.
      stage = const SizedBox(key: ValueKey<String>('none'), height: 0);
    }

    final RootDoors? doors = widget.doors;
    final List<Door> places = doors == null || !typing
        ? const <Door>[]
        : doorsFound(CoreHost.maybeOf(context), doors, _words.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Field(
          controller: _words,
          focus: _focus,
          autofocus: widget.autofocus,
          onGo: _go,
          onClear: () {
            _words.clear();
            _focus.requestFocus();
          },
        ),
        AnimatedSwitcher(
          duration: PaperMs.of(PaperMs.fade),
          reverseDuration: PaperMs.of(PaperMs.fade),
          layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
            alignment: Alignment.topCenter,
            children: <Widget>[
              // The old stage fades without holding the sheet's height.
              for (final Widget w in previous)
                Positioned(left: 0, right: 0, top: 0, child: w),
              // The sheet's width, so a narrow stage - a reading - starts
              // at the left edge rather than centring under the field.
              if (current != null)
                SizedBox(width: double.infinity, child: current),
            ],
          ),
          transitionBuilder: (Widget child, Animation<double> a) =>
              _Rise(animation: a, still: reduced(context), child: child),
          child: stage,
        ),
        if (places.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s5),
          const PaperLabel('Go to', gutter: 0),
          for (final Door d in places)
            _Place(name: d.name, room: d.room, onTap: () => _thenOpen(d.open)),
        ],
      ],
    );
  }
}

/// A place in the app the words named: its name, for a row of Settings the
/// room it is in under it (ADR-0197), and a chevron.
class _Place extends StatelessWidget {
  const _Place({required this.name, required this.onTap, this.room});

  final String name;
  final String? room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return PaperPress(
      onTap: onTap,
      label: room == null ? 'Go to $name' : 'Go to $name, in $room',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PaperType.body.copyWith(color: p.ink),
                  ),
                  if (room != null)
                    Text(
                      room!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PaperType.small.copyWith(color: p.inkSoft),
                    ),
                ],
              ),
            ),
            PenView(PenMarks.chevron, size: 20, color: p.inkFaint),
          ],
        ),
      ),
    );
  }
}

/// The field: sunk, the field size, one to four lines, Clear once there is
/// something to clear. Its action key is Go.
class _Field extends StatefulWidget {
  const _Field({
    required this.controller,
    required this.focus,
    required this.autofocus,
    required this.onGo,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool autofocus;
  final VoidCallback onGo;
  final VoidCallback onClear;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_redraw);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final bool empty = widget.controller.text.isEmpty;
    final TextStyle style = PaperType.field.copyWith(color: p.ink);
    final bool overlaid = Overlay.maybeOf(context) != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.focus.requestFocus,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.sunk,
          borderRadius: BorderRadius.circular(PaperRadius.field),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 8, 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2, right: 8),
                  child: Stack(
                    children: <Widget>[
                      if (empty)
                        IgnorePointer(
                          child: Text(
                            'Add anything or ask',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style.copyWith(color: p.inkFaint),
                          ),
                        ),
                      Semantics(
                        label: 'Add anything or ask',
                        textField: true,
                        child: EditableText(
                          controller: widget.controller,
                          focusNode: widget.focus,
                          style: style,
                          cursorColor: p.ink,
                          backgroundCursorColor: p.inkFaint,
                          selectionColor: p.press,
                          // Text, not multiline: the action key is Go, and
                          // the words still wrap to four lines.
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.go,
                          textCapitalization: TextCapitalization.sentences,
                          minLines: 1,
                          maxLines: 4,
                          autofocus: widget.autofocus,
                          onSubmitted: (_) => widget.onGo(),
                          selectionControls: overlaid
                              ? cupertinoTextSelectionHandleControls
                              : null,
                          showSelectionHandles: overlaid,
                          enableInteractiveSelection: true,
                          rendererIgnoresPointer: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!empty) WordButton(label: 'Clear', onTap: widget.onClear),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one quiet example, in faint words; a tap types it.
class _Try extends StatelessWidget {
  const _Try({required this.words, required this.onTap});

  final String words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return PaperPress(
      onTap: onTap,
      label: 'Try: $words',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                const TextSpan(text: 'Try '),
                TextSpan(
                  text: '“$words”',
                  style: TextStyle(color: p.inkSoft),
                ),
              ],
            ),
            style: PaperType.small.copyWith(color: p.inkFaint),
          ),
        ),
      ),
    );
  }
}

/// The five ways in, each a drawn disc and its word.
class _Bring extends StatelessWidget {
  const _Bring({
    required this.onPhoto,
    required this.onScan,
    required this.onRecord,
    required this.onPdf,
    required this.onGlass,
  });

  final VoidCallback onPhoto;
  final VoidCallback onScan;
  final VoidCallback onRecord;
  final VoidCallback onPdf;
  final VoidCallback onGlass;

  @override
  Widget build(BuildContext context) {
    final List<(String, Pict, VoidCallback)> ways =
        <(String, Pict, VoidCallback)>[
          ('Photo', Picts.photo, onPhoto),
          ('Scan', Picts.scan, onScan),
          ('Record', Picts.mic, onRecord),
          ('PDF', Picts.pdf, onPdf),
          ('+ A glass', Picts.glass, onGlass),
        ];
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runSpacing: PaperSpace.s3,
      children: <Widget>[
        for (final (String word, Pict pict, VoidCallback tap) in ways)
          _Way(word: word, pict: pict, onTap: tap),
      ],
    );
  }
}

class _Way extends StatelessWidget {
  const _Way({required this.word, required this.pict, required this.onTap});

  final String word;
  final Pict pict;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double k = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return PaperPress(
      squish: true,
      onTap: onTap,
      label: word,
      child: SizedBox(
        width: 62 * k,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 46 * k,
                height: 46 * k,
                decoration: BoxDecoration(
                  color: p.sunk,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PictView(pict, size: 24 * k, color: p.ink),
              ),
              const SizedBox(height: 7),
              Text(
                word,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: PaperType.small.copyWith(
                  color: p.ink,
                  fontWeight: FontWeight.w500,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 500),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the words read as: the core's title and line, its one button when
/// the reading changes the day, and the sentence that says whether it does.
class _ReadingView extends StatelessWidget {
  const _ReadingView({super.key, required this.reading, required this.onKeep});

  final Reading reading;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? go = reading.go;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              reading.title,
              style: PaperType.sheet.copyWith(color: p.ink),
            ),
          ),
          if (reading.line != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              reading.line!,
              style: PaperType.body.copyWith(color: p.inkSoft),
            ),
          ],
          if (go != null) ...<Widget>[
            const SizedBox(height: 20),
            InkButton(label: go, onTap: onKeep),
          ],
          const SizedBox(height: 12),
          Text(
            reading.changes
                ? 'Nothing changes until you tap.'
                : 'Answered on this phone.',
            style: PaperType.small.copyWith(color: p.inkFaint),
          ),
        ],
      ),
    );
  }
}

/// A stage arriving: it rises 14 points and fades in, on the settle
/// spring's time; under Reduce Motion it only fades.
class _Rise extends StatelessWidget {
  const _Rise({
    required this.animation,
    required this.still,
    required this.child,
  });

  final Animation<double> animation;
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (BuildContext context, Widget? child) {
      final double t = Curves.easeOut.transform(animation.value);
      return Opacity(
        opacity: t,
        child: still
            ? child
            : Transform.translate(
                offset: Offset(0, (1 - t) * 14),
                child: child,
              ),
      );
    },
    child: child,
  );
}

/// Opens the + Ask sheet grown out of the key whose context is [key]; with
/// [rise], [key] is only somewhere under the shell and the sheet rises from
/// the window's foot, as nothing on screen was tapped (ADR-0198).
void showPlus(BuildContext key, {RootDoors? doors, bool rise = false}) {
  final Paper p = Paper.of(key);
  showGrown(
    key,
    title: 'Ask',
    inked: !rise,
    rise: rise,
    radius: PaperRadius.action,
    face: rise ? null : AskFace(color: p.onInk),
    body: (BuildContext _) => PlusSheet(origin: key, doors: doors),
  );
}
