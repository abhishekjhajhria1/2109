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
/// - **A job** - *email my professor that I'll miss class tomorrow*,
///   *schedule coffee with Max on Friday at 4*, *plan my week* - is done as
///   far as this phone can do it (ADR-0157): the draft written, the event
///   worked out, the day planned, with the steps it took listed after the
///   fact. Nothing leaves the phone from here: *Open in email* and *Send*
///   hand the words to the reader's own apps, *Add to calendar* to the
///   calendar's own new-event screen.
/// - **Anything else** is searched in what they wrote and kept.
///
/// No model off the phone is asked anything without a tap. **The phone's own
/// small model** (ADR-0180), once the reader chose to download it, reads a
/// sentence nothing above answered and names one action; the core finds what
/// it names and offers exactly what the rules would, and *Read as "..."*
/// says whose reading it was. Which hosted model answers - Saekhi Horizon or
/// the reader's key - is the owner's open question (`q-horizon-model`), and
/// this screen does not change with the answer.
///
/// ## What it does not keep
///
/// The conversation lives while the app does, and is not written anywhere:
/// what was asked is not a fact about what the reader knows, and keeping it
/// would need its own op and its own consent. What *Add* puts on the list is
/// kept, as every task is.
library;

import 'dart:async';

import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/messages.dart';
import '../core/calendar.dart';
import '../core/asking.dart';
import '../core/view.dart';
import '../core/speech.dart';
import '../core/understanding.dart';
import '../core/when.dart';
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
import '../sheets/life.dart' show Act;
import '../sheets/doors.dart';
import '../sheets/tasks.dart' show intentionSaid;
import 'desk.dart' show FoundList, KeptAnswer;

export '../core/asking.dart' show Answerer, Exchange;

/// The destination.
class AskScreen extends StatefulWidget {
  const AskScreen({
    super.key,
    required this.view,
    this.answer,
    this.add,
    this.doDeed,
    this.understand,
    this.doors,
    this.autofocus = false,
    this.focusWhen,
  });

  final CoreView view;

  /// The core, by default; a test gives literal answers.
  final Answerer? answer;

  /// Puts a line on the list and answers the task's id; the core by default.
  final String? Function(String said, DateTime at)? add;

  /// Makes an offered change (ADR-0165); the core by default, which appends
  /// the offer's op. A test records the tap instead.
  final void Function(Deed deed)? doDeed;

  /// The phone's own model and the core's answer to its reading (ADR-0180),
  /// for words the rules found nothing in; the phone's model and the core by
  /// default, when the model is on the phone. A test gives literal answers.
  final Future<Understood?> Function(String said)? understand;

  /// The Atlas and Review, which only the app's root can open. With them,
  /// Ask offers the places in the app the words name (ADR-0155); without
  /// them (a test that does not ask for it), it offers none.
  final RootDoors? doors;

  /// Whether the keyboard comes up at once: true when Ask is opened from
  /// Today's box, where the tap was the reader saying they want to type.
  final bool autofocus;

  /// The box takes focus each time this notifies: Ask is a tab, built once
  /// and kept, so [autofocus] covers only the first visit. Today's box fires
  /// it after switching here (R0).
  final Listenable? focusWhen;

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> with AskingThread<AskScreen> {
  final TextEditingController _words = TextEditingController();
  final ScrollController _scroll = ScrollController();

  @override
  Answerer? get givenAnswer => widget.answer;
  @override
  String? Function(String said, DateTime at)? get givenAdd => widget.add;
  @override
  void Function(Deed deed)? get givenDeed => widget.doDeed;
  @override
  Future<Understood?> Function(String said)? get givenUnderstand =>
      widget.understand;

  /// The microphone in the box (ADR-0186): hold, speak, let go, and what was
  /// said is asked. Ask writes nothing on its own - every answer is an offer
  /// for a tap - so a spoken question is sent the moment it is heard.
  final Dictation _voice = Dictation();

  /// Whether this phone can listen. False until it says so, and in a test.
  bool _canHear = false;

  /// Set once a heard sentence has been asked, so a late final result does
  /// not ask it twice.
  bool _askedHeard = false;

  @override
  void initState() {
    super.initState();
    // The places the words name follow the typing.
    _words.addListener(_typed);
    _voice.addListener(_heard);
    Dictation.available().then((bool yes) {
      if (mounted && yes) setState(() => _canHear = true);
    });
  }

  void _heard() {
    if (!mounted) return;
    switch (_voice.state) {
      case Dictating.live:
        if (_voice.said.isNotEmpty) _words.text = _voice.said;
      case Dictating.heard when !_askedHeard:
        _askedHeard = true;
        // Polished by the core: fillers out, "at 4, actually 3" taken as 3.
        final Brain? brain = CoreHost.maybeActOn(context)?.brain;
        final String said = brain == null
            ? _voice.said
            : parsePolished(brain.polish(_voice.said));
        _send(said.isEmpty ? _voice.said : said);
      case Dictating.failed:
        ShellScope.maybeOf(context)?.say?.call(
          "Couldn't hear that: ${_voice.failure ?? 'the recogniser stopped'}.",
        );
      default:
        break;
    }
    setState(() {});
  }

  void _listen() {
    _askedHeard = false;
    _words.clear();
    Feel.voice();
    unawaited(_voice.start());
  }

  void _typed() {
    if (mounted) setState(() {});
  }

  (String, Door)? _placeOf(Told? told) =>
      placeOf(told, widget.view, widget.doors);

  /// Opens a place the words named, and leaves Ask ready for the next thing.
  void _go(Door door) {
    _words.clear();
    door.open(context);
  }

  @override
  void dispose() {
    _voice.removeListener(_heard);
    _voice.dispose();
    _words.removeListener(_typed);
    _words.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send([String? typed]) {
    if (!ask((typed ?? _words.text).trim())) return;
    setState(_words.clear);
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
                          'About your day, your list and what you kept - or '
                          'give it a job. Answered on this phone.',
                          style: Typo.body.copyWith(color: p.inkSoft),
                        ),
                        if (thread.isEmpty) _Tries(onTry: _send),
                        for (int i = 0; i < thread.length; i++)
                          SaidCard(
                            exchange: thread[i],
                            added: added.contains(i),
                            onAdd: () => addAt(i),
                            place: _placeOf(thread[i].told),
                            did: did.contains(i),
                            onDo: () => doAt(i),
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
                    focusWhen: widget.focusWhen,
                    voice: _canHear ? _voice : null,
                    onListen: _listen,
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

/// The thread of things asked and answered, and the taps on its offers -
/// Ask's, and the + Ask sheet's after Go (ADR-0191), so the two ask, add and
/// do one way. Nothing is written but on a tap.
mixin AskingThread<T extends StatefulWidget> on State<T> {
  /// Everything asked here, oldest first. Lives as long as the screen or
  /// the sheet does, and is written nowhere.
  final List<Exchange> thread = <Exchange>[];

  /// Which exchanges' lines are on the list now, by position in [thread].
  final Set<int> added = <int>{};

  /// Which exchanges' offered changes were made (ADR-0165), by position.
  final Set<int> did = <int>{};

  /// The core's answers by default; a test gives literal ones.
  Answerer? get givenAnswer => null;

  /// Puts a line on the list and answers the task's id; the core by default.
  String? Function(String said, DateTime at)? get givenAdd => null;

  /// Makes an offered change; the core by default.
  void Function(Deed deed)? get givenDeed => null;

  /// The phone's own model and the core's answer to its reading (ADR-0180);
  /// both by default, when the model is on the phone.
  Future<Understood?> Function(String said)? get givenUnderstand => null;

  /// Asks [said] and puts the answer at the end of [thread]. False when
  /// there was nothing to ask.
  bool ask(String said) {
    if (said.isEmpty) return false;
    final DateTime at = DateTime.now();
    final Answerer? given = givenAnswer;
    final Exchange answered = given != null
        ? given(said, at)
        : answerSaid(context, said, at);
    final bool asking =
        !answered.acted &&
        (givenUnderstand != null || (_model?.ready ?? false));
    setState(() {
      thread.add(
        asking
            ? Exchange(
                said: answered.said,
                at: answered.at,
                asked: answered.asked,
                found: answered.found,
                concepts: answered.concepts,
                reading: true,
              )
            : answered,
      );
    });
    if (asking) unawaited(_understand(thread.length - 1, answered));
    return true;
  }

  /// The phone's own model, when this runs under the core.
  Understanding? get _model => CoreHost.maybeActOn(context)?.understanding;

  /// Asks the phone's own model about words the rules found nothing in
  /// (ADR-0180), and puts the core's answer to its reading in place. The
  /// model only names; the core finds, words and builds - and nothing is
  /// written until the reader taps. No reading, or one that names nothing
  /// the log holds, leaves the rules' answer as it was.
  Future<void> _understand(int index, Exchange answered) async {
    final Future<Understood?> Function(String)? given = givenUnderstand;
    final Understood? by = given != null
        ? await given(answered.said)
        : await _byModel(answered.said);
    if (!mounted || index >= thread.length) return;
    setState(() => thread[index] = answered.understood(by));
  }

  /// The phone's model reads [said] under the core's prompt, and the core
  /// answers what it wrote.
  Future<Understood?> _byModel(String said) async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final String? prompt = host?.understoodPrompt(said);
    if (host == null || prompt == null) return null;
    final String? written = await host.understanding.read(prompt);
    if (!mounted || written == null) return null;
    return CoreHost.maybeActOn(context)?.understood(said, written);
  }

  /// The tap on an offered change (ADR-0165): the op is written now, and
  /// only now.
  void doAt(int index) {
    final Deed? deed = thread[index].deed;
    if (deed == null || did.contains(index)) return;
    if (!writeDeed(deed)) return;
    setState(() => did.add(index));
  }

  /// Appends [deed]'s op - the one way an offer is written. False if it was
  /// not.
  bool writeDeed(Deed deed) {
    final void Function(Deed)? given = givenDeed;
    if (given != null) {
      given(deed);
    } else {
      final CoreHostState? host = CoreHost.maybeActOn(context);
      if (host == null) return false;
      try {
        host.act((Brain brain) => brain.append(deed.op));
      } on BrainError {
        return false;
      }
    }
    Feel.done();
    return true;
  }

  void addAt(int index) {
    final String? task = addSaid(thread[index].said);
    if (task == null) return;
    setState(() => added.add(index));
    sayingAdded(
      task,
      undone: () {
        if (mounted) setState(() => added.remove(index));
      },
    )();
  }

  /// Puts what was said on the list, as the core reads it - the one way a
  /// line is added from Ask. Answers the task's id, or null.
  String? addSaid(String said) {
    final DateTime now = DateTime.now();
    String? made;
    final String? Function(String, DateTime)? given = givenAdd;
    if (given != null) {
      made = given(said, now);
    } else {
      final CoreHostState? host = CoreHost.maybeActOn(context);
      if (host == null) return null;
      try {
        host.act((Brain brain) => made = brain.addIntention(said, now));
      } on BrainError {
        return null;
      }
    }
    if (made != null) Feel.captured();
    return made;
  }

  /// *On your list*, with Undo that drops the task again - the shell and
  /// the core found now, said when the returned function runs, which may be
  /// after a sheet holding this has closed.
  VoidCallback sayingAdded(String task, {VoidCallback? undone}) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final ShellScope? shell = ShellScope.maybeOf(context);
    return () => shell?.say?.call(
      'On your list',
      action: host == null ? null : 'Undo',
      onAction: host == null
          ? null
          : () {
              host.act((Brain b) => b.dropTask(task, DateTime.now()));
              undone?.call();
            },
    );
  }
}

/// A few things to try, on a first visit: one of each kind of answer - the
/// day itself first (ADR-0163), a commitment weighed last (ADR-0173).
class _Tries extends StatelessWidget {
  const _Tries({required this.onTry});

  final ValueChanged<String> onTry;

  static const List<String> _tries = <String>[
    "What's next?",
    'Remind me to revise for an hour at 7 pm',
    "Email my professor that I'll miss class tomorrow",
    'What did I keep about interviews?',
    'What if I take an internship, weekdays 10 to 6?',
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

/// The place an answer about the day points at (ADR-0163), as a door
/// already known how to open, with the words for its link. Null where there
/// are no doors (a test) or the core named none. Ask and the + Ask sheet
/// (ADR-0191) both link an answer this way.
(String, Door)? placeOf(Told? told, CoreView? view, RootDoors? doors) {
  if (told == null || view == null || doors == null) return null;
  final (String name, String label)? to = switch (told.door) {
    'today' => ('Today', 'Open Today'),
    'week' => ('Today', 'See it on Today'),
    'list' => ('Your list', 'Open your list'),
    'courses' => ('Classes and gym', 'Open classes and attendance'),
    'practice' => ('Path', 'Open your skills on Path'),
    'review' => ('Review', 'Begin review'),
    'money' => ('Money', 'Open your money'),
    'letter' => ('Your letter', 'Read the whole letter'),
    'health' => ('Food and water', 'Open food and water'),
    _ => null,
  };
  if (to == null) return null;
  for (final Folder f in allDoors(view, doors)) {
    for (final Door d in f.doors) {
      if (d.name == to.$1) return (to.$2, d);
    }
  }
  return null;
}

/// One thing asked, and everything the core said to it. Public since
/// ADR-0191: the + Ask sheet's thread after Go shows the same card, in the
/// old look until R3 redraws it.
class SaidCard extends StatelessWidget {
  const SaidCard({
    super.key,
    required this.exchange,
    required this.added,
    required this.onAdd,
    this.place,
    this.onPlace,
    this.did = false,
    this.onDo,
  });

  final Exchange exchange;
  final bool added;
  final VoidCallback onAdd;

  /// Where an answer about the day can be seen whole: the link's words and
  /// the door it opens.
  final (String, Door)? place;

  /// Opens [place]'s door in place of opening it from this card - the + Ask
  /// sheet closes into its key first, then opens it from there.
  final void Function(Door door)? onPlace;

  /// Whether the offered change was made, and the tap that makes it.
  final bool did;
  final VoidCallback? onDo;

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
          if (e.reading)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Reading it another way, on this phone…',
                style: Typo.sub.copyWith(color: p.inkSoft),
              ),
            ),
          if (e.job != null) JobCard(job: e.job!, at: e.at),
          if (e.deed != null) DeedOffer(deed: e.deed!, did: did, onDo: onDo),
          if (e.told != null)
            ToldAnswer(
              told: e.told!,
              link: place?.$1,
              onOpen: place == null
                  ? null
                  : () => onPlace != null
                        ? onPlace!(place!.$2)
                        : place!.$2.open(context),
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
          // Whose reading this was, said plainly (ADR-0180): the model only
          // read the words; every word above is the core's.
          if (e.readAs != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Read as \u201c${e.readAs}\u201d by the model on this phone.',
                style: Typo.sub.copyWith(color: p.inkSoft),
              ),
            ),
          if (!e.answered && !e.reading) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              'Nothing on this phone answers that yet. Ask about your day, '
              'your list, something you kept, or a topic in your roadmaps.',
              style: Typo.body.copyWith(color: p.inkSoft),
            ),
            const _ModelOffer(),
          ],
        ],
      ),
    );
  }
}

/// Ask's one offer of the phone's own model (ADR-0180), under words nothing
/// answered: what it would do, how big it is, and *Not now*, which is
/// final here - Settings still has it. Absent when this build names no model,
/// when it is already here or on its way, and once declined.
class _ModelOffer extends StatelessWidget {
  const _ModelOffer();

  @override
  Widget build(BuildContext context) {
    final Understanding? model = CoreHost.maybeActOn(context)?.understanding;
    if (model == null || !model.offered) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: model,
      builder: (BuildContext context, _) {
        final Palette p = Skin.of(context);
        if (model.declined || model.state == ModelState.ready) {
          return const SizedBox.shrink();
        }
        if (model.state != ModelState.none &&
            model.state != ModelState.failed) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(model.line, style: Typo.sub.copyWith(color: p.inkSoft)),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Saekhi can learn to understand sentences said many more '
                'ways, in English and Hinglish, with a small model kept on '
                'this phone. About $modelMegabytes MB, on Wi-Fi only.',
                style: Typo.body.copyWith(color: p.inkSoft),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Act(label: 'Download', soft: true, onTap: model.fetch),
                  const SizedBox(width: 10),
                  Act(label: 'Not now', onTap: model.decline),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A change the reader said, offered for one tap (ADR-0165): the core's
/// question, and one button that makes it so. Once made, the button is gone
/// and the core's own words say it is done.
class DeedOffer extends StatelessWidget {
  const DeedOffer({super.key, required this.deed, this.did = false, this.onDo});

  final Deed deed;
  final bool did;
  final VoidCallback? onDo;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              did ? deed.done : deed.said,
              style: Typo.title(context).copyWith(color: p.ink),
            ),
          ),
          if (!did) ...<Widget>[
            const SizedBox(height: 12),
            Act(label: deed.go, main: true, onTap: onDo ?? () {}),
            const SizedBox(height: 6),
            Text(
              'Nothing changes until you tap.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

/// An answer about the reader's own day (ADR-0163): the core's sentence, a
/// few lines under it, and a way to the place that shows the whole of it.
/// Every word but the link's is the core's.
class ToldAnswer extends StatelessWidget {
  const ToldAnswer({super.key, required this.told, this.link, this.onOpen});

  final Told told;

  /// The link's words, with [onOpen], when there is a place to open.
  final String? link;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? words = link;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              told.said,
              style: Typo.title(context).copyWith(color: p.ink),
            ),
          ),
          if (told.lines.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Ledger(
              children: <Widget>[
                for (final String line in told.lines)
                  AppRow(flat: true, title: line),
              ],
            ),
          ],
          if (words != null && onOpen != null)
            Ledger(
              children: <Widget>[
                AppRow(flat: true, title: words, onTap: onOpen),
              ],
            ),
        ],
      ),
    );
  }
}

/// A job, done as far as this phone can do it (ADR-0157): what came of it
/// - the draft, the event, the plan - with the one button that hands it on,
/// and under it the steps it took, after the fact. Public for the tests.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job, required this.at});

  final Job job;

  /// When it was asked, so *tomorrow* is said from then.
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Job j = job;
    final DateTime? starts = j.starts;
    final String heading = switch (j.kind) {
      'draft' => j.channel == 'email' ? 'Your email' : 'Your message',
      'event' => 'Your event',
      'alarm' => 'Your alarm',
      'timer' => 'Your timer',
      'directions' => 'Directions',
      'call' => 'A call',
      _ => 'Your plan',
    };
    // The phone's own things (ADR-0186): one row saying what will be set.
    final ({String title, String? sub})? thing = switch (j.kind) {
      'alarm' when j.hour != null && j.minute != null => (
        title: _clock(j.hour!, j.minute!),
        sub: (j.label ?? '').isEmpty ? null : j.label,
      ),
      'timer' when j.seconds != null => (
        title: _length(j.seconds!),
        sub: (j.label ?? '').isEmpty ? null : j.label,
      ),
      'directions' when j.place != null => (title: j.place!, sub: null),
      'call' when j.who != null => (
        title: _callee(context, j)?.name ?? j.who!,
        sub:
            _dialled(context, j) ??
            'Say the number, or pick ${j.who} under Messages while '
                "you're busy, and Saekhi can call.",
      ),
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Signed by its helper, as an offer on Today is (ADR-0157).
          if (j.helper.isNotEmpty)
            Text(j.helper, style: Typo.instrument.copyWith(color: p.inkFaint)),
          Heading(heading),
          if (j.kind == 'draft')
            Frost(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (j.to != null)
                    Text(
                      'To ${j.to}',
                      style: Typo.sub.copyWith(color: p.inkSoft),
                    ),
                  if (j.subject != null && j.channel == 'email') ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      j.subject!,
                      style: weighted(Typo.row, 600).copyWith(color: p.ink),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    j.body ?? '',
                    style: Typo.body.copyWith(color: p.ink, height: 1.5),
                  ),
                ],
              ),
            )
          else if (thing != null)
            Ledger(
              children: <Widget>[
                AppRow(flat: true, title: thing.title, subtitle: thing.sub),
              ],
            )
          else if (j.kind == 'event' && starts != null)
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: j.title ?? '',
                  subtitle:
                      '${capitalised(daySaid(starts, at))} · '
                      '${j.minutes ?? 60} min',
                ),
              ],
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            // Sized to their words, side by side until the type is large.
            children: <Widget>[
              for (final Widget hand in _hands(context, j))
                IntrinsicWidth(child: hand),
            ],
          ),
          if (j.steps.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              'What Saekhi did',
              style: Typo.section.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 6),
            for (final String step in j.steps)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Glyph(
                        Glyphs.ticked,
                        size: 14 * drawScale(context),
                        color: p.inkFaint,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        step,
                        style: Typo.sub.copyWith(
                          color: p.inkSoft,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// The buttons that hand the job on: to the email app, the share sheet,
  /// the calendar, or back to Today. Each one's failure is said, never
  /// swallowed.
  List<Widget> _hands(BuildContext context, Job j) {
    final ShellScope? shell = ShellScope.maybeOf(context);
    void said(bool ok, String failed) {
      if (!ok) shell?.say?.call(failed);
    }

    switch (j.kind) {
      case 'draft':
        final String words = j.body ?? '';
        return <Widget>[
          if (j.channel == 'email')
            Act(
              label: 'Open in email',
              main: true,
              onTap: () async => said(
                await openDraft(j.subject ?? '', words),
                'No email app took it.',
              ),
            )
          // **To someone on the reader's list, with a number** (ADR-0182):
          // a text Saekhi sends itself when they allowed it as the phone's
          // assistant - a few seconds to undo - else their chat, written.
          else if (_person(context, j) case final Picked person) ...<Widget>[
            if (_texting(context))
              Act(
                label: 'Text ${person.name}',
                main: true,
                onTap: () => _textWithUndo(context, person, words),
              ),
            Act(
              label: 'Open in WhatsApp',
              main: !_texting(context),
              onTap: () async => said(
                await CoreHost.maybeActOn(
                  context,
                )!.openChat(person.number, words),
                'No messaging app took it.',
              ),
            ),
          ] else
            Act(
              label: 'Send',
              main: true,
              onTap: () async =>
                  said(await shareText(words), 'Nothing took it.'),
            ),
          Act(
            label: 'Copy',
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: words));
              Feel.done();
              shell?.say?.call('Copied.');
            },
          ),
        ];
      case 'event':
        final DateTime? starts = j.starts;
        if (starts == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Add to calendar',
            main: true,
            onTap: () async => said(
              await addEvent(j.title ?? '', starts, j.minutes ?? 60),
              'No calendar app took it.',
            ),
          ),
        ];
      case 'alarm':
        final int? hour = j.hour, minute = j.minute;
        if (hour == null || minute == null || !canAddToCalendar) {
          return const <Widget>[];
        }
        return <Widget>[
          Act(
            label: 'Set alarm',
            main: true,
            onTap: () async => said(
              await setAlarm(hour, minute, j.label ?? ''),
              'No clock app took it.',
            ),
          ),
        ];
      case 'timer':
        final int? seconds = j.seconds;
        if (seconds == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Start timer',
            main: true,
            onTap: () async => said(
              await startTimer(seconds, j.label ?? ''),
              'No clock app took it.',
            ),
          ),
        ];
      case 'directions':
        final String? place = j.place;
        if (place == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Open in Maps',
            main: true,
            onTap: () async =>
                said(await openPlace(place), 'No maps app took it.'),
          ),
        ];
      case 'call':
        final String? dial = _dialled(context, j);
        if (dial == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Call ${_callee(context, j)?.name ?? j.who ?? ''}'.trim(),
            main: true,
            onTap: () async =>
                said(await openDial(dial), 'No phone app took it.'),
          ),
        ];
      default:
        return <Widget>[
          Act(label: 'See Today', main: true, onTap: () => shell?.dismissTop()),
        ];
    }
  }
}

/// The person on the reader's list a message is to, with a number, or null.
/// `06:30`, as the phone's clock shows a time.
String _clock(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// `1 h 30 min`, `25 min`, `90 s`.
String _length(int seconds) {
  final int h = seconds ~/ 3600, m = seconds ~/ 60 % 60, s = seconds % 60;
  return <String>[
    if (h > 0) '$h h',
    if (m > 0) '$m min',
    if (s > 0) '$s s',
  ].join(' ');
}

/// Who a call is for, when they are among the people the reader picked
/// (ADR-0182) and have a number. Nobody else's number is ever looked up.
Picked? _callee(BuildContext context, Job j) {
  final String? who = j.who;
  if (who == null || j.number != null) return null;
  final Picked? person = CoreHost.maybeActOn(context)?.messaging.named(who);
  return person != null && person.number.isNotEmpty ? person : null;
}

/// The digits the dialler gets: the number said, else a picked person's.
String? _dialled(BuildContext context, Job j) {
  final String? raw = j.number ?? _callee(context, j)?.number;
  if (raw == null) return null;
  final String digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  return RegExp(r'^\+?[0-9]{6,15}$').hasMatch(digits) ? digits : null;
}

Picked? _person(BuildContext context, Job j) {
  final String? to = j.to;
  if (to == null) return null;
  final Picked? person = CoreHost.maybeActOn(context)?.messaging.named(to);
  return person != null && person.number.isNotEmpty ? person : null;
}

/// Whether a text may go without the messaging app: the reader's
/// `ActingAllowed { send_sms }`, and Saekhi the assistant with the permission.
bool _texting(BuildContext context) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  return (host?.view?.signals['send_sms'] ?? false) &&
      (host?.messaging.smsReady ?? false);
}

/// Sends [words] to [person] by SMS after five seconds, unless the reader
/// taps *Undo* first: a text cannot be taken back once it goes.
void _textWithUndo(BuildContext context, Picked person, String words) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  final ShellScope? shell = ShellScope.maybeOf(context);
  if (host == null) return;
  bool undone = false;
  shell?.say?.call(
    'Texting ${person.name} in 5 seconds',
    action: 'Undo',
    onAction: () => undone = true,
  );
  unawaited(
    Future<void>.delayed(const Duration(seconds: 5), () async {
      if (undone) return;
      final bool sent = await host.messaging.sms(person.number, words);
      shell?.say?.call(
        sent ? 'Sent to ${person.name}' : 'The text did not go.',
      );
      if (sent) Feel.captured();
    }),
  );
}

/// `today at 4 pm` as the first words of a line.
String capitalised(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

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
    this.focusWhen,
    this.voice,
    this.onListen,
  });

  final TextEditingController words;
  final VoidCallback onSend;
  final bool autofocus;
  final Listenable? focusWhen;

  /// The microphone, where the phone can listen: held, not toggled, so it is
  /// never left open on a phone put down mid-sentence.
  final Dictation? voice;
  final VoidCallback? onListen;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    // The box floats above the bar on the light, so it is a pane of frost
    // (ADR-0159) - what scrolls behind it is dimmed, never cut off by a
    // band of solid ground.
    return Frost(
      strong: true,
      padding: const EdgeInsets.all(4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Writing(
              controller: words,
              hint: 'Ask, or name a place to go',
              autofocus: autofocus,
              focusWhen: focusWhen,
              action: TextInputAction.send,
              capitalization: TextCapitalization.sentences,
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          // Empty, the box offers the microphone; with words, the arrow.
          if (voice case final Dictation v
              when words.text.isEmpty || v.state == Dictating.live)
            Semantics(
              button: true,
              label: v.state == Dictating.live
                  ? 'Listening. Let go to ask'
                  : 'Hold to speak',
              excludeSemantics: true,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => onListen?.call(),
                onPointerUp: (_) => v.stop(),
                onPointerCancel: (_) => v.cancel(),
                child: SizedBox(
                  width: M.touch * k,
                  height: M.touch * k,
                  child: Center(
                    child: AnimatedContainer(
                      duration: D.pressOut,
                      curve: ease,
                      width: (v.state == Dictating.live ? 40 : 30) * k,
                      height: (v.state == Dictating.live ? 40 : 30) * k,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: v.state == Dictating.live
                            ? p.accent.withValues(alpha: 0.18)
                            : const Color(0x00000000),
                      ),
                      child: Center(
                        child: Glyph(
                          Glyphs.voice,
                          size: 22 * k,
                          color: p.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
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
