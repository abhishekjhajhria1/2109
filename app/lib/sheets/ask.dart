/// Asking the reader's own AI, in the one place every screen uses (ADR-0070).
///
/// Not a sheet, despite living beside them: it is the shared block the concept
/// sheet and the reminder sheet both draw. It is not in `design/` either,
/// because the design system holds no opinions about providers, keys or money.
///
/// ## Nothing is asked without a tap
///
/// Every call here spends the reader's own key, so nothing fetches on its own.
/// An answer already paid for is drawn the moment the screen opens — the cache
/// is checked first, every time — and anything new needs a finger. If there is
/// no key yet, the row opens the sheet that takes one rather than failing.
///
/// ## The model's words are labelled as the model's
///
/// A concept's own explanation comes from the syllabus and is reviewed like
/// code. What comes back from a provider is not, and the two sit inches apart,
/// so the second one says whose words they are.
library;

import 'package:flutter/widgets.dart';

import '../core/ai.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../core/horizon.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import 'assistant.dart';

/// What is being asked about.
enum Asking {
  /// Explain a concept, leaning only on what this reader already holds.
  concept,

  /// A sentence or two about something saved, for when it comes up as a task.
  capture,

  /// An answer to a question, worded from the passages it cited (ADR-0143).
  question,
}

/// A block that offers a question, and then holds the answer.
class AiSaid extends StatefulWidget {
  const AiSaid({
    super.key,
    required this.about,
    required this.subject,
    required this.offer,
  });

  /// Which of the two calls this is.
  final Asking about;

  /// The concept id, or the capture id.
  final String subject;

  /// What the row says before anything has been asked.
  final String offer;

  @override
  State<AiSaid> createState() => _AiSaidState();
}

class _AiSaidState extends State<AiSaid> {
  String? _said;
  String? _trouble;
  bool _asking = false;
  bool _looked = false;

  String get _purpose => switch (widget.about) {
    Asking.concept => 'explain_deeper',
    Asking.capture => 'summarise',
    Asking.question => 'ask',
  };

  /// The cache's subject: a question is remembered by its words.
  String get _subject => widget.about == Asking.question
      ? widget.subject.trim().toLowerCase()
      : widget.subject;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The cache, once. An answer the reader has already paid for is theirs to
    // see again without paying twice.
    if (_looked) return;
    _looked = true;
    _said = CoreHost.maybeActOn(
      context,
    )?.assistant?.remembered(_purpose, _subject);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? said = _said;

    if (said != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(said, style: Typo.body.copyWith(color: p.ink, height: 1.55)),
          const SizedBox(height: 6),
          Text(switch (widget.about) {
            Asking.concept =>
              '$_who, using the syllabus and what you already hold',
            Asking.capture =>
              '$_who, from its title — it has not read the page',
            Asking.question =>
              '$_who, from only the passages above — check them',
          }, style: Typo.caption.copyWith(color: p.inkFaint)),
          // Play's rule for generative AI (M06): a report from right here.
          if (horizonBuilt) ReportAnswer(answer: said, purpose: _purpose),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: _asking ? 'Asking…' : widget.offer,
              subtitle: _subtitle(context),
              onTap: _asking ? null : _ask,
            ),
          ],
        ),
        if (_trouble != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(_trouble!, style: Typo.sub.copyWith(color: p.inkSoft)),
        ],
      ],
    );
  }

  /// Who answered: Saekhi Horizon, or the reader's own AI.
  String get _who =>
      CoreHost.maybeActOn(context)?.assistant?.onHorizon == true
      ? 'Saekhi Horizon'
      : 'Your AI';

  /// Says what it will cost before it costs it.
  String _subtitle(BuildContext context) {
    final Assistant? assistant = CoreHost.maybeActOn(context)?.assistant;
    if (assistant?.setup == null) {
      return horizonBuilt
          ? 'Turn on Saekhi Horizon, or use a key of your own'
          : 'Needs a key of your own · one tap to add it';
    }
    if (assistant!.onHorizon) return 'One answer from Saekhi Horizon';
    return 'One call, on your own key';
  }


  Future<void> _ask() async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Brain? brain = host?.brain;
    final Assistant? assistant = host?.assistant;
    if (host == null || brain == null || assistant == null) return;

    // No key yet: offer the thing that fixes it rather than an error.
    if (assistant.setup == null) {
      showAssistant(context);
      return;
    }

    setState(() {
      _asking = true;
      _trouble = null;
    });

    void spent(String purpose, int tokensIn, int tokensOut) => host.act(
      (Brain b) => b.append(
        b.aiCallMadeOp(
          mintOpId(),
          DateTime.now(),
          purpose,
          tokensIn,
          tokensOut,
        ),
      ),
    );

    try {
      final AiAnswer answer = switch (widget.about) {
        Asking.concept => await assistant.explain(
          brain,
          widget.subject,
          spent: spent,
        ),
        Asking.capture => await assistant.noteOn(
          brain,
          widget.subject,
          spent: spent,
        ),
        Asking.question => await assistant.answerFrom(
          brain,
          widget.subject,
          spent: spent,
        ),
      };
      if (!mounted) return;
      setState(() {
        _said = answer.said;
        _asking = false;
      });
    } on AiTrouble catch (e) {
      if (!mounted) return;
      setState(() {
        _trouble = e.said;
        _asking = false;
      });
    }
  }
}

/// *Report this answer* (plan step M06, Play's policy for generative AI):
/// why it was wrong or harmful, sent to Saekhi from inside the app. One tap
/// opens the reasons; one more sends it.
class ReportAnswer extends StatefulWidget {
  const ReportAnswer({super.key, required this.answer, required this.purpose});

  /// The words the reader saw.
  final String answer;

  /// What the answer was for: `explain_deeper`, `summarise`, `ask`.
  final String purpose;

  @override
  State<ReportAnswer> createState() => _ReportAnswerState();
}

class _ReportAnswerState extends State<ReportAnswer> {
  bool _open = false;
  bool _sending = false;
  String? _said;

  Future<void> _send(ReportReason reason) async {
    final Assistant? assistant = CoreHost.maybeActOn(context)?.assistant;
    if (assistant == null) return;
    setState(() => _sending = true);
    final bool kept = await reportAnswer(
      install: await assistant.install(),
      reason: reason,
      answer: widget.answer,
      purpose: widget.purpose,
      provider: assistant.setup?.provider ?? '',
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _open = false;
      _said = kept
          ? 'Reported. Thank you: Saekhi reads every one.'
          : 'That report could not be sent. Check the network and try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? said = _said;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (said != null)
            Text(said, style: Typo.caption.copyWith(color: p.inkSoft))
          else if (!_open)
            Align(
              alignment: Alignment.centerLeft,
              child: Pressable(
                onTap: () => setState(() => _open = true),
                builder: (BuildContext context, bool down, Duration follow) =>
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Report this answer',
                        style: Typo.caption.copyWith(
                          color: p.inkSoft,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
              ),
            )
          else
            Ledger(
              children: <Widget>[
                for (final ReportReason reason in ReportReason.values)
                  AppRow(
                    flat: true,
                    chevron: false,
                    title: _sending ? 'Sending…' : reason.label,
                    onTap: _sending ? null : () => _send(reason),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
