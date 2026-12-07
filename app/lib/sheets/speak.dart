/// A thought caught on the way past.
///
/// ## Why a phone needs this and a browser extension does not
///
/// The extension captures what you are **reading**. A phone has to capture what
/// you are **thinking**, and the reason no second-brain product has ever done
/// that well is that typing on a phone is bad enough to lose the thought on the
/// way to the keyboard.
///
/// ## Three states, and the middle one is the point
///
/// Hold to talk, release to read it back, tap to keep. **Release is not
/// commit.** A recogniser deciding what you said is not an explicit user action,
/// and nothing here is captured without one — so stopping shows the transcript
/// and lets it be fixed, and the note is written when the reader sends it.
///
/// ## What the app does while somebody is still speaking
///
/// It matches. Every partial transcript goes to `brain_heard`, which answers
/// which concepts the sentence has named and which of them are **new** — so a
/// star lights up before the sentence is finished. That is the moment this
/// product explains itself, and it is the whole difference between this and a
/// voice memo: a memo gives you a file, this gives you a thought that has
/// already landed somewhere in your own syllabus.
///
/// The audio is never kept. The transcript is the capture.
library;

import 'dart:async';

import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/speech.dart';
import '../screens/chat.dart' show JobCard;
import '../core/view.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'concept.dart';
import 'note.dart';
import 'tasks.dart';

/// Opens the microphone.
void showSpeak(BuildContext context) {
  showSheet(context, (BuildContext c) => const SpeakSheet());
}

/// Hold, speak, read it back, keep it.
class SpeakSheet extends StatefulWidget {
  const SpeakSheet({super.key});

  @override
  State<SpeakSheet> createState() => _SpeakSheetState();
}

class _SpeakSheetState extends State<SpeakSheet> {
  final Dictation _voice = Dictation();
  final TextEditingController _fixed = TextEditingController();

  /// Every concept the transcript has named so far.
  ///
  /// Held here rather than recomputed, because the core is told what it has
  /// already reported and answers what is **new** — which is what the screen
  /// animates. Recomputing would make the surface diff two lists, and it would
  /// get it wrong on the first revision.
  List<Touched> _named = const <Touched>[];

  /// Whether this phone can listen at all. Null until asked.
  bool? _canHear;

  /// The transcript the matcher has already been given, so a rebuild does not
  /// re-ask for the same sentence.
  String _matched = '';

  /// Set once the polished transcript has been put in the field, so that
  /// fixing it by hand is not overwritten by a late final result.
  bool _readBack = false;

  @override
  void initState() {
    super.initState();
    _voice.addListener(_moved);
    Dictation.available().then((bool yes) {
      if (mounted) setState(() => _canHear = yes);
    });
  }

  @override
  void dispose() {
    _voice.removeListener(_moved);
    _voice.dispose();
    _fixed.dispose();
    super.dispose();
  }

  void _moved() {
    if (!mounted) return;
    // Match every partial, and only when it has actually changed. `brain_heard`
    // takes the **whole** transcript every time rather than the tail, because a
    // recogniser revises: `bays` becomes `Bayes` two words later, and a matcher
    // given only the new words would have missed it and would never look again.
    if (_voice.said != _matched && _voice.said.isNotEmpty) {
      _matched = _voice.said;
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      if (brain != null) {
        final Heard heard = Heard.parse(
          brain.heard(
            _voice.said,
            _named.map((Touched t) => t.concept).toList(growable: false),
          ),
        );
        _named = heard.named;
      }
    }

    if (_voice.state == Dictating.heard && !_readBack) {
      _readBack = true;
      // **Polished by the core, and only just.** Fillers out, a repeated word
      // collapsed, a name's real spelling restored where the difference is
      // spelling alone. It lands in a field rather than in a note, because the
      // reader has not agreed to any of it yet.
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      _fixed.text = brain == null
          ? _voice.said
          : parsePolished(brain.polish(_voice.said));
    }
    setState(() {});
  }

  /// Writes the thought down as a note, and opens it.
  ///
  /// **A note rather than a capture.** A capture is something you read — it has
  /// a url, a title and a hash of the page. A thought does not; it is writing,
  /// and it belongs where the rest of the reader's writing is, linked and
  /// searchable and countable in the same place.
  void _keep() {
    final String text = _fixed.text.trim();
    if (text.isEmpty) return;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;

    String? made;
    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.saveNote(noteId: note, text: text, at: now);
      made = note;
    });

    ShellScope.of(context).dismissTop();
    final String? id = made;
    if (id != null) showNote(context, id);
  }

  /// What was said, read as something to do (ADR-0186): a job, shown as Ask
  /// shows it, or a change to the day, offered for one tap. Nothing when the
  /// words are a thought, which is kept as the note it is.
  Widget _doing(String text) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null || text.trim().isEmpty) return const SizedBox.shrink();
    final Job? job = host.job(text);
    if (job != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: JobCard(job: job, at: DateTime.now()),
      );
    }
    final Deed? deed = host.rule(text) ?? host.deed(text);
    if (deed == null) return const SizedBox.shrink();
    return Ledger(
      children: <Widget>[
        AppRow(
          flat: true,
          title: deed.go,
          subtitle: deed.said,
          onTap: () => _doDeed(deed),
          chevron: false,
        ),
      ],
    );
  }

  /// The tap on an offered change: the op is written now, and only now.
  void _doDeed(Deed deed) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    try {
      host.act((Brain brain) => brain.append(deed.op));
    } on BrainError {
      Feel.refused();
      return;
    }
    Feel.done();
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    shell.say?.call(deed.done);
  }

  /// What was said, read as something to do - but only when it opened with
  /// *remind me*, *remember to* and the like (ADR-0116). A thought that does
  /// not ask to be a reminder is kept as the note it is.
  IntentionRead? _asked(String text) {
    if (text.trim().isEmpty) return null;
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return null;
    final IntentionRead? read = IntentionRead.parse(brain.intentionRead(text));
    return read != null && read.marked ? read : null;
  }

  /// Puts what was said on the list, titled and timed by the core, and says
  /// when it will remind.
  void _remind(IntentionRead read) {
    final String text = _fixed.text.trim();
    if (text.isEmpty) return;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    final DateTime now = DateTime.now();
    try {
      host.act((Brain brain) => brain.addIntention(text, now));
    } on BrainError {
      Feel.refused();
      return;
    }
    Feel.done();
    unawaited(host.nudges.ask());
    final ShellScope shell = ShellScope.of(context);
    shell.dismissTop();
    shell.say?.call(
      read.timed ? intentionSaid(read, now) : 'Added to To do: ${read.title}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Say it', style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 4),
        Text(
          _canHear == false
              ? 'This phone has no speech recogniser the app is allowed to use.'
              : 'Hold the button and talk. The words stay on the phone, and '
                    'nothing is kept until you say so.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 22),

        if (_canHear != false) ...<Widget>[
          Center(child: _Button(voice: _voice)),
          const SizedBox(height: 18),
        ],

        // What has been said so far, or what the recogniser could not do.
        if (_voice.state == Dictating.failed)
          Text(
            // The platform's own wording. It knows which of eleven things went
            // wrong and "something went wrong" for all of them would be the app
            // refusing to say which.
            _voice.failure ?? 'the recogniser stopped',
            style: Typo.body.copyWith(color: p.cooling),
          )
        else if (_voice.state == Dictating.allowed)
          Text(
            'Allowed. Hold the button and talk.',
            style: Typo.body.copyWith(color: p.inkSoft),
          )
        else if (_voice.state == Dictating.live)
          Text(
            _voice.said.isEmpty ? 'Listening…' : _voice.said,
            style: Typo.body.copyWith(
              color: _voice.said.isEmpty ? p.inkFaint : p.ink,
            ),
          )
        else if (_voice.state == Dictating.heard) ...<Widget>[
          // **The middle state.** Editable, because a recogniser is wrong often
          // enough that a product which wrote its guess straight into your
          // notes would be a product you stopped trusting.
          Writing(
            controller: _fixed,
            hint: 'What you said',
            rows: 4,
            capitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 14),
          // Read again as it is corrected: the row says what the tap will do.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _fixed,
            builder: (BuildContext context, TextEditingValue value, _) {
              // **Said, and done** (ADR-0186): an alarm, a timer, directions,
              // a call, a message, an event, or a change to the day, offered
              // as Ask offers it. Nothing happens until its button is tapped.
              final Widget doing = _doing(value.text);
              final IntentionRead? asked = _asked(value.text);
              if (asked == null) return doing;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  doing,
                  Ledger(
                    children: <Widget>[
                      AppRow(
                        flat: true,
                        title: 'Make it a reminder',
                        subtitle: asked.timed
                            ? '${asked.title} · ${intentionSaid(asked, DateTime.now())}'
                            : '${asked.title} · no time said',
                        onTap: () => _remind(asked),
                        chevron: false,
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                title: 'Keep it',
                subtitle: 'Saved as a note you can link to',
                onTap: _keep,
                chevron: false,
              ),
              AppRow(
                flat: true,
                title: 'Throw it away',
                onTap: () {
                  _readBack = false;
                  _matched = '';
                  _named = const <Touched>[];
                  _fixed.clear();
                  _voice.cancel();
                },
                chevron: false,
              ),
            ],
          ),
        ],

        // **The concepts, arriving as they are named.** The reason this is not a
        // dictaphone: the thought has already landed somewhere in the reader's
        // own syllabus before they have finished the sentence.
        if (_named.isNotEmpty) ...<Widget>[
          const SizedBox(height: 26),
          const Heading('You mentioned'),
          Ledger(
            children: <Widget>[
              for (final Touched named in _named)
                AppRow(
                  flat: true,
                  title: named.title,
                  onTap: () => showConcept(context, named.concept),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The button you hold.
///
/// **Hold, not toggle.** A toggle leaves a microphone open when somebody puts
/// the phone down mid-thought, and there is no honest way to draw that. A finger
/// on the glass is a state a person can see.
class _Button extends StatelessWidget {
  const _Button({required this.voice});

  final Dictation voice;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool live = voice.state == Dictating.live;
    final double k = drawScale(context);
    // The ring breathes with the room. Loudness is the platform's, roughly
    // 0..10, and it is the one thing on this screen that says the microphone is
    // genuinely hearing something rather than merely open.
    final double loud = live ? (voice.level.clamp(0, 10) / 10) : 0;

    return Listener(
      onPointerDown: (_) => voice.start(expect: _expect(context)),
      onPointerUp: (_) => voice.stop(),
      onPointerCancel: (_) => voice.cancel(),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 132 * k,
        height: 132 * k,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            AnimatedContainer(
              duration: D.pressOut,
              curve: ease,
              width: (92 + loud * 34) * k,
              height: (92 + loud * 34) * k,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.of(Temperature.encoded).withValues(alpha: 0.16),
              ),
            ),
            Container(
              width: 92 * k,
              height: 92 * k,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: live ? p.of(Temperature.encoded) : p.surface,
                border: Border.all(
                  color: live ? p.of(Temperature.encoded) : p.rule,
                  width: M.hair,
                ),
              ),
              child: Center(
                child: Text(
                  live ? 'Listening' : 'Hold',
                  style: Typo.label.copyWith(
                    color: live ? p.ground : p.inkSoft,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The words to expect: this reader's own syllabus.
///
/// **A hundred of them.** A bias list is a hint, and a long one dilutes itself
/// — every term added makes every other term matter less. These are the first
/// hundred the core lists, which is stable across launches; choosing the
/// *right* hundred would need a signal for what somebody is about to talk
/// about, and there is no such signal, so an arbitrary stable hundred beats a
/// guessed one.
List<String> _expect(BuildContext context) =>
    biasWords(CoreHost.of(context).titles.values);

/// The pure half, so the rule can be tested without a core open.
List<String> biasWords(Iterable<String> titles, {int hint = 100}) =>
    titles.where((String t) => t.trim().isNotEmpty).take(hint).toList();
