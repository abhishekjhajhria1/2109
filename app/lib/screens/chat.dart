/// Ask: what do you want to know, or get done?
///
/// The third destination since 5 Nov 2026, in the place the Atlas had
/// (ADR-0150; the Atlas is a button on Path now). The owner: *"keep the chat
/// window / option wherever it should be and one in place of atlas"*.
///
/// ## The core answers, on this phone
///
/// Every answer here is one the core already gives somewhere else, put in one
/// place a reader can type into. Nothing is decided on this screen; it shows
/// what the core said and leaves out what it did not:
///
/// - **Something to do** - *remind me to call Asha at 6* - is read by the
///   core (`intentionRead`, ADR-0116) and offered as a line for the list,
///   written only on *Add* (rule 4: nothing recorded without a tap).
/// - **A question** is answered from what the reader kept (`ask`, ADR-0129),
///   cited, with *Word this with your AI* when they allowed it (ADR-0143).
/// - **Words that name a concept** open that concept, where its own AI row
///   explains it another way (ADR-0070, ADR-0147).
/// - **Anything else** is searched in what they wrote and kept.
///
/// No model is asked anything without a tap, and none is asked here at all
/// unless the reader chose one. Which model answers - the phone's own Gemini
/// Nano, Saekhi Horizon, or the reader's key - is the owner's open question
/// (`q-horizon-model`), and this screen does not change with the answer.
///
/// ## What it does not keep
///
/// The conversation lives while the app does, and is not written anywhere:
/// what was asked is not a fact about what the reader knows, and keeping it
/// would need its own op and its own consent. What *Add* puts on the list is
/// kept, as every task is.
library;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../shell/shell.dart';
import '../sheets/concept.dart';
import '../sheets/doors.dart';
import '../sheets/tasks.dart' show intentionSaid;
import 'desk.dart' show FoundList, KeptAnswer;

/// What the core said to one thing the reader typed, read once when it was
/// sent: an answer is about the moment it was asked.
class Exchange {
  const Exchange({
    required this.said,
    required this.at,
    this.intention,
    this.asked = Asked.none,
    this.found = Found.none,
    this.concepts = const <Touched>[],
  });

  /// What the reader typed.
  final String said;

  /// When they sent it, so *at 6* means the six after this.
  final DateTime at;

  /// Something to put on the list, as the core read it, or null.
  final IntentionRead? intention;

  /// The answer from what was kept, when the core read a question.
  final Asked asked;

  /// What a search of the reader's own words found.
  final Found found;

  /// Concepts the words named.
  final List<Touched> concepts;

  /// Whether the core had anything at all to say.
  bool get answered =>
      intention != null ||
      asked.asking ||
      found.hits.isNotEmpty ||
      concepts.isNotEmpty;
}

/// The core's answers to [said], or what a test hands in.
typedef Answerer = Exchange Function(String said, DateTime at);

/// The destination.
class AskScreen extends StatefulWidget {
  const AskScreen({
    super.key,
    required this.view,
    this.answer,
    this.add,
    this.doors,
    this.autofocus = false,
  });

  final CoreView view;

  /// The core, by default; a test gives literal answers.
  final Answerer? answer;

  /// Puts a line on the list and answers the task's id; the core by default.
  final String? Function(String said, DateTime at)? add;

  /// The Atlas and Review, which only the app's root can open. With them,
  /// Ask offers the places in the app the words name (ADR-0155); without
  /// them (a test that does not ask for it), it offers none.
  final RootDoors? doors;

  /// Whether the keyboard comes up at once: true when Ask is opened from
  /// Today's box, where the tap was the reader saying they want to type.
  final bool autofocus;

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final TextEditingController _words = TextEditingController();
  final ScrollController _scroll = ScrollController();

  /// Everything asked since the app opened, oldest first.
  final List<Exchange> _thread = <Exchange>[];

  /// Which exchanges' lines are on the list now, by position in [_thread].
  final Set<int> _added = <int>{};

  @override
  void initState() {
    super.initState();
    // The places the words name follow the typing.
    _words.addListener(_typed);
  }

  void _typed() {
    if (mounted) setState(() {});
  }

  /// Opens a place the words named, and leaves Ask ready for the next thing.
  void _go(Door door) {
    _words.clear();
    door.open(context);
  }

  @override
  void dispose() {
    _words.removeListener(_typed);
    _words.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Exchange _answer(String said, DateTime at) {
    final Answerer? given = widget.answer;
    if (given != null) return given(said, at);
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return Exchange(said: said, at: at);
    final Asked asked = Asked.parse(brain.ask(said, at));
    final IntentionRead? read = IntentionRead.parse(
      brain.intentionRead(said, now: at),
    );
    return Exchange(
      said: said,
      at: at,
      // **Offered when the words asked for it** - *remind me*, *remember
      // to* - or say when and are not a question. "What is due today?" is
      // timed, and it is a question, not a task called "what is due".
      intention: read != null && (read.marked || (read.timed && !asked.asking))
          ? read
          : null,
      asked: asked,
      found: asked.asking ? Found.none : Found.parse(brain.search(said)),
      concepts: Heard.parse(brain.heard(said, const <String>[])).named,
    );
  }

  void _send([String? typed]) {
    final String said = (typed ?? _words.text).trim();
    if (said.isEmpty) return;
    final Exchange answered = _answer(said, DateTime.now());
    setState(() {
      _thread.add(answered);
      _words.clear();
    });
    // The newest answer is where the eye is going: bring it up, after the
    // frame that laid it out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final double end = _scroll.position.maxScrollExtent;
      if (reduced(context)) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(end, duration: D.destination, curve: ease);
      }
    });
  }

  void _add(int index) {
    final Exchange e = _thread[index];
    final DateTime now = DateTime.now();
    String? made;
    final String? Function(String, DateTime)? given = widget.add;
    if (given != null) {
      made = given(e.said, now);
    } else {
      final CoreHostState? host = CoreHost.maybeActOn(context);
      if (host == null) return;
      try {
        host.act((Brain brain) => made = brain.addIntention(e.said, now));
      } on BrainError {
        return;
      }
    }
    final String? task = made;
    if (task == null) return;
    Feel.captured();
    setState(() => _added.add(index));
    final CoreHostState? host = CoreHost.maybeActOn(context);
    ShellScope.maybeOf(context)?.say?.call(
      'On your list',
      action: host == null ? null : 'Undo',
      onAction: host == null
          ? null
          : () {
              host.act((Brain b) => b.dropTask(task, DateTime.now()));
              if (mounted) setState(() => _added.remove(index));
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final double top = MediaQuery.paddingOf(context).top;
    // Above the bar, and above the keyboard when it is up: the shell has
    // put the bar's height into the bottom padding already.
    final double floor =
        MediaQuery.viewInsetsOf(context).bottom >
            MediaQuery.paddingOf(context).bottom
        ? MediaQuery.viewInsetsOf(context).bottom
        : MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(),
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Measured(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: M.margin,
                      right: M.margin,
                      top: top + 18,
                      // Room for the box to type in, so the last answer is
                      // never under it.
                      bottom: floor + M.touch * k + 40,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Semantics(
                          header: true,
                          child: Text(
                            'Ask',
                            style: Typo.hero(context).copyWith(color: p.ink),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'About your day, your list and what you kept. '
                          'Answered on this phone.',
                          style: Typo.body.copyWith(color: p.inkSoft),
                        ),
                        if (_thread.isEmpty) _Tries(onTry: _send),
                        for (int i = 0; i < _thread.length; i++)
                          _Said(
                            exchange: _thread[i],
                            added: _added.contains(i),
                            onAdd: () => _add(i),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: floor + 8,
          child: Measured(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: M.margin),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (widget.doors != null)
                    _Places(
                      found: doorsFound(
                        widget.view,
                        widget.doors!,
                        _words.text,
                      ),
                      onGo: _go,
                    ),
                  _Box(
                    words: _words,
                    onSend: _send,
                    autofocus: widget.autofocus,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Three things to try, on a first visit: one of each kind of answer.
class _Tries extends StatelessWidget {
  const _Tries({required this.onTry});

  final ValueChanged<String> onTry;

  static const List<String> _tries = <String>[
    'Remind me to revise for an hour at 7 pm',
    'What did I keep about interviews?',
    'Explain compound interest',
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Heading('Try'),
          Ledger(
            children: <Widget>[
              for (final String t in _tries)
                _TryRow(words: t, onTap: () => onTry(t)),
            ],
          ),
        ],
      ),
    );
  }
}

/// One thing to try. **The words wrap**: they are what is tapped, so a try
/// cut to "Remind me to re..." at 200% would be a button nobody can read.
class _TryRow extends StatelessWidget {
  const _TryRow({required this.words, required this.onTap});

  final String words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Semantics(
      button: true,
      label: 'Ask: $words',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: M.rowMin * k),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(words, style: Typo.body.copyWith(color: p.ink)),
              ),
              const SizedBox(width: 12),
              Glyph(Glyphs.arrow, size: 16 * k, color: p.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

/// One thing asked, and everything the core said to it.
class _Said extends StatelessWidget {
  const _Said({
    required this.exchange,
    required this.added,
    required this.onAdd,
  });

  final Exchange exchange;
  final bool added;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Exchange e = exchange;
    final IntentionRead? read = e.intention;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // What the reader said, as they said it: theirs, so in full ink and
          // set apart by a rule rather than a bubble.
          Semantics(
            label: 'You asked: ${e.said}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: p.accent, width: M.hair * 3),
                ),
              ),
              child: Text(e.said, style: Typo.body.copyWith(color: p.ink)),
            ),
          ),
          if (read != null) ...<Widget>[
            const SizedBox(height: 18),
            const Heading('For your list'),
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: read.title,
                  subtitle: added
                      ? 'On your list'
                      : read.timed
                      ? intentionSaid(read, e.at)
                      : 'No time said',
                  trailing: added ? null : _AddButton(onTap: onAdd),
                ),
              ],
            ),
          ],
          if (e.asked.asking)
            KeptAnswer(asked: e.asked, question: e.said)
          else if (e.found.hits.isNotEmpty)
            FoundList(found: e.found),
          if (e.concepts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 22),
            const Heading('In your roadmaps'),
            Ledger(
              children: <Widget>[
                for (final Touched c in e.concepts)
                  AppRow(
                    flat: true,
                    title: c.title,
                    subtitle: 'Open it, or have it explained another way',
                    onTap: () => showConcept(context, c.concept),
                  ),
              ],
            ),
          ],
          if (!e.answered) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              'Nothing on this phone answers that yet. Ask about your list, '
              'something you kept, or a topic in your roadmaps.',
              style: Typo.body.copyWith(color: p.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: 'Add to your list',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: M.touch * drawScale(context),
            minWidth: M.touch,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            'Add',
            style: weighted(Typo.body, 600).copyWith(color: p.accent),
          ),
        ),
      ),
    );
  }
}

/// The box to type in, and the arrow that sends it. At the thumb.
/// The places in the app the words name, offered above the box as the
/// reader types (ADR-0155): *gym* offers Classes and gym, *map* the Atlas.
/// A row each, on one quiet pane; nothing when nothing matches, so a
/// question is never crowded by guesses.
class _Places extends StatelessWidget {
  const _Places({required this.found, required this.onGo});

  final List<Door> found;
  final ValueChanged<Door> onGo;

  @override
  Widget build(BuildContext context) {
    if (found.isEmpty) return const SizedBox.shrink();
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Frost(
        padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
        radius: R.button,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                'Go to',
                style: Typo.caption.copyWith(color: p.inkSoft),
              ),
            ),
            for (final Door d in found)
              AppRow(
                flat: true,
                leading: HueTile(hue: d.hue, glyph: d.glyph, size: 28),
                title: d.name,
                onTap: () => onGo(d),
              ),
          ],
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.words,
    required this.onSend,
    this.autofocus = false,
  });

  final TextEditingController words;
  final VoidCallback onSend;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return ColoredBox(
      color: p.ground,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Writing(
              controller: words,
              hint: 'Ask, or name a place to go',
              autofocus: autofocus,
              action: TextInputAction.send,
              capitalization: TextCapitalization.sentences,
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Send',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSend,
              child: SizedBox(
                width: M.touch * k,
                height: M.touch * k,
                child: Center(
                  child: Glyph(Glyphs.arrow, size: 22 * k, color: p.accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
