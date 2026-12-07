/// A card of the reader's own: a question, its answer, and what it is about.
///
/// The one sentence: **what do I want to be asked, later, about this?**
///
/// ## Why this exists
///
/// Until ADR-0090 the only cards anybody was asked were the 920 a curator
/// wrote. A reader who saved a page, wrote a note or kept a screenshot had
/// nowhere to turn any of it into something to practise — and the core, which
/// had been able to hold their cards since the schema was written, could not
/// even ask one: a card nobody had answered had no memory state, so the queue
/// never saw it. Both halves are fixed together.
///
/// ## What it is about
///
/// Every card hangs on a concept, because that is what the forgetting curve,
/// the map and the diagnosis all read. Opened from a concept's page it is that
/// concept. Opened from a note it is one of the concepts the note names — the
/// core's answer, not a guess here — or **a topic of the reader's own**, named
/// on the spot, for the coaching-class chapter no syllabus holds.
///
/// ## Drafts are not cards
///
/// With a key of their own, the reader can ask their AI for up to four. A
/// draft **fills the two fields and writes nothing**: the reader reads it,
/// fixes it or drops it, and keeps it with the same row as one they typed.
/// Rule 4 in `AGENTS.md` — a model deciding what to ask you is not you
/// deciding.
library;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/ai.dart';
import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import 'assistant.dart';

/// Opens the card maker.
///
/// [concept] fixes what the cards are about. [note] offers the concepts that
/// note names, plus a topic of the reader's own named after [suggested].
void showCardMaker(
  BuildContext context, {
  String? concept,
  String? note,
  List<NamedConcept> candidates = const <NamedConcept>[],
  String? suggested,
}) {
  showSheet(
    context,
    (BuildContext c) => CardSheet(
      concept: concept,
      note: note,
      candidates: candidates,
      suggested: suggested,
    ),
  );
}

class CardSheet extends StatefulWidget {
  const CardSheet({
    super.key,
    this.concept,
    this.note,
    this.candidates = const <NamedConcept>[],
    this.suggested,
    this.view,
  });

  /// The answers to draw from. Null reads the host's; with no host above it -
  /// the camera, a test - the sheet still draws, and a concept falls back to
  /// its id rather than to nothing.
  final CoreView? view;

  /// The concept, when the sheet was opened from one.
  final String? concept;

  /// The note, when it was opened from one - what drafts are drawn from.
  final String? note;

  /// What that note names.
  final List<NamedConcept> candidates;

  /// A name for a topic of the reader's own, when there is an obvious one.
  final String? suggested;

  @override
  State<CardSheet> createState() => _CardSheetState();
}

/// The choice the "your own" row stands for, as distinct from any concept id.
const String _ownTopic = '';

class _CardSheetState extends State<CardSheet> {
  final TextEditingController _prompt = TextEditingController();
  final TextEditingController _answer = TextEditingController();
  final TextEditingController _topic = TextEditingController();

  /// Which concept the card is about, [_ownTopic] for a new one of the
  /// reader's own, or null before anything is chosen.
  String? _about;

  /// The reader's own topic once it has been declared, so a second card in the
  /// same sitting joins it rather than declaring a twin.
  String? _declared;

  /// How many cards were kept while this sheet was open.
  int _kept = 0;

  List<Draft> _drafts = const <Draft>[];
  bool _drafting = false;
  String? _trouble;

  @override
  void initState() {
    super.initState();
    _about =
        widget.concept ??
        (widget.candidates.isNotEmpty
            ? widget.candidates.first.concept
            : _ownTopic);
    _topic.text = widget.suggested ?? '';
    _prompt.addListener(_changed);
    _answer.addListener(_changed);
    _topic.addListener(_changed);
  }

  @override
  void dispose() {
    _prompt.removeListener(_changed);
    _answer.removeListener(_changed);
    _topic.removeListener(_changed);
    _prompt.dispose();
    _answer.dispose();
    _topic.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// The concept a kept card would hang on, if one exists yet.
  String? get _concept => _about == _ownTopic ? _declared : _about;

  bool get _ownAndNew => _about == _ownTopic && _declared == null;

  /// What is still missing, in the order a reader would fill it in. Null when
  /// the card can be kept.
  String? get _missing {
    if (_prompt.text.trim().isEmpty) return 'Needs a question';
    if (_answer.text.trim().isEmpty) return 'Needs an answer';
    if (_ownAndNew && _topic.text.trim().isEmpty) {
      return 'Needs a name for your topic';
    }
    return null;
  }

  void _keep() {
    if (_missing != null) return;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    final String prompt = _prompt.text.trim();
    final String answer = _answer.text.trim();
    final String topic = _topic.text.trim();

    String? failed;
    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      try {
        final String concept =
            _concept ?? (_declared = brain.declareConcept(topic, now));
        brain.createCard(
          concept: concept,
          prompt: prompt,
          answer: answer,
          at: now,
          note: widget.note,
        );
      } on BrainError catch (e) {
        failed = e.message;
      }
    });

    if (failed != null) Feel.refused();
    setState(() {
      if (failed != null) {
        _trouble = failed;
        return;
      }
      _kept += 1;
      _trouble = null;
      _drafts = _drafts
          .where((Draft d) => d.prompt != prompt)
          .toList(growable: false);
      _prompt.clear();
      _answer.clear();
    });
  }

  Future<void> _draft() async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Brain? brain = host?.brain;
    final Assistant? assistant = host?.assistant;
    final String? concept = _concept;
    if (host == null || brain == null || assistant == null || concept == null) {
      return;
    }
    if (assistant.setup == null) {
      showAssistant(context);
      return;
    }

    setState(() {
      _drafting = true;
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
      final List<Draft> drafts = await assistant.draft(
        brain,
        concept,
        note: widget.note,
        spent: spent,
      );
      if (!mounted) return;
      setState(() {
        _drafts = drafts;
        _drafting = false;
      });
    } on AiTrouble catch (e) {
      if (!mounted) return;
      setState(() {
        _trouble = e.said;
        _drafting = false;
      });
    }
  }

  void _use(Draft draft) {
    _prompt.text = draft.prompt;
    _answer.text = draft.answer;
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView? core = widget.view ?? CoreHost.maybeOf(context);
    final String? missing = _missing;
    final String? concept = _concept;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'A card of your own',
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(
          // Said once, because it is the thing a reader would otherwise have to
          // take on trust: where a card they write actually goes.
          'It joins your reviews, ahead of anything new from the syllabus.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 18),
        Writing(
          controller: _prompt,
          hint: 'The question',
          rows: 2,
          action: TextInputAction.next,
          autofocus: true,
        ),
        const SizedBox(height: 10),
        Writing(
          controller: _answer,
          hint: 'What you want to be able to say back',
          rows: 3,
        ),
        const SizedBox(height: 22),
        ..._aboutSection(p, core),
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Keep this card',
              subtitle:
                  missing ??
                  (_kept == 0
                      ? 'Written to your own log'
                      : _kept == 1
                      ? '1 kept · write another, or close'
                      : '$_kept kept · write another, or close'),
              onTap: missing == null ? _keep : null,
            ),
            // Drafting needs a concept that exists: a brand-new topic of the
            // reader's own has nothing written about it yet, and the core
            // refuses to ask a model to invent a syllabus. Absent, not greyed.
            if (concept != null)
              AppRow(
                flat: true,
                chevron: false,
                title: _drafting
                    ? 'Asking your AI…'
                    : 'Draft some with your AI',
                subtitle: _draftSubtitle(),
                onTap: _drafting ? null : _draft,
              ),
          ],
        ),
        if (_trouble != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(_trouble!, style: Typo.body.copyWith(color: p.ink)),
        ],
        if (_drafts.isNotEmpty) ...<Widget>[
          const SizedBox(height: 26),
          const SectionLabel('Drafts · tap one to edit it'),
          Ledger(
            children: <Widget>[
              for (final Draft d in _drafts)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: d.prompt,
                  subtitle: d.answer,
                  subtitleLines: 3,
                  onTap: () => _use(d),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            // Whose words these are, as `AiSaid` says for an explanation.
            'Written by your AI, not by the syllabus. Nothing is kept until '
            'you keep it.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ],
    );
  }

  /// What the card is about: fixed when there is nothing to choose, a list
  /// when there is.
  List<Widget> _aboutSection(Palette p, CoreView? core) {
    final String? fixed = widget.concept;
    if (fixed != null) {
      return <Widget>[
        const SectionLabel('About'),
        Text(
          core?.nameOf(fixed) ?? fixed,
          style: Typo.row.copyWith(color: p.ink),
        ),
      ];
    }

    return <Widget>[
      const SectionLabel('About'),
      Ledger(
        children: <Widget>[
          for (final NamedConcept c in widget.candidates)
            AppRow(
              flat: true,
              chevron: false,
              title: c.title,
              subtitle: isOwnConcept(c.concept)
                  ? 'Your own topic'
                  : 'Named in this note',
              trailing: _about == c.concept ? _chosen(p) : null,
              onTap: () => setState(() => _about = c.concept),
            ),
          AppRow(
            flat: true,
            chevron: false,
            title: 'A topic of your own',
            subtitle: 'For something no syllabus here holds',
            trailing: _about == _ownTopic ? _chosen(p) : null,
            onTap: () => setState(() => _about = _ownTopic),
          ),
        ],
      ),
      if (_about == _ownTopic && _declared == null) ...<Widget>[
        const SizedBox(height: 10),
        Writing(
          controller: _topic,
          hint: 'What to call it',
          capitalization: TextCapitalization.sentences,
        ),
      ],
    ];
  }

  /// The chosen row, said in a word rather than by colour (I-35).
  Widget _chosen(Palette p) =>
      Text('Chosen', style: Typo.caption.copyWith(color: p.ink));

  /// Says what a draft costs, and what it is drawn from, before it is asked.
  String _draftSubtitle() {
    final Assistant? assistant = CoreHost.maybeActOn(context)?.assistant;
    if (assistant?.setup == null) {
      return 'Needs a key of your own · one tap to add it';
    }
    return widget.note != null
        ? 'Up to four, from this note · one call on your key'
        : 'Up to four, from the syllabus · one call on your key';
  }
}
