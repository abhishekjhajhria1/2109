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
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/shell.dart';
import 'assistant.dart';

/// Opens the card maker, grown out of [origin].
///
/// [concept] fixes what the cards are about. [note] offers the concepts that
/// note names, plus a topic of the reader's own named after [suggested].
void showCardMaker(
  BuildContext origin, {
  String? concept,
  String? note,
  List<NamedConcept> candidates = const <NamedConcept>[],
  String? suggested,
}) {
  showFormSheet(
    origin,
    title: 'A card of your own',
    form: (BuildContext c) => CardSheet(
      concept: concept,
      note: note,
      candidates: candidates,
      suggested: suggested,
    ),
  );
}

/// The card maker, as a form whose *Keep* stays open for the next card.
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

  /// A question, an answer, and a name for a topic of the reader's own
  /// when it is new: *Keep* stays faint until all three are there.
  bool get _ready =>
      _prompt.text.trim().isNotEmpty &&
      _answer.text.trim().isNotEmpty &&
      !(_ownAndNew && _topic.text.trim().isEmpty);

  void _keep() {
    if (!_ready) return;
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

    if (failed != null) {
      Feel.refused();
    } else {
      Feel.done();
      final int kept = _kept + 1;
      ShellScope.maybeOf(context)?.say?.call(
        kept == 1
            ? 'Kept · write another, or close'
            : '$kept kept · write another, or close',
      );
    }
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

  /// [row] is the draft row, which Your own AI grows out of when there is
  /// no key yet.
  Future<void> _draft(BuildContext row) async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Brain? brain = host?.brain;
    final Assistant? assistant = host?.assistant;
    final String? concept = _concept;
    if (host == null || brain == null || assistant == null || concept == null) {
      return;
    }
    if (assistant.setup == null) {
      showAssistant(row);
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
    final Paper p = Paper.of(context);
    final CoreView? core = widget.view ?? CoreHost.maybeOf(context);
    final String? concept = _concept;
    final String? trouble = _trouble;

    return FormSheet(
      // Said once, because it is the thing a reader would otherwise have to
      // take on trust: where a card they write actually goes.
      lead: 'It joins your reviews, ahead of anything new from the syllabus.',
      foot: FormFoot(save: 'Keep this card', onSave: _ready ? _keep : null),
      children: <Widget>[
        PaperField(
          controller: _prompt,
          label: 'Question',
          hint: 'The question',
          rows: 2,
          action: TextInputAction.next,
          autofocus: true,
        ),
        PaperField(
          controller: _answer,
          label: 'Answer',
          hint: 'What you want to be able to say back',
          rows: 3,
        ),
        _aboutChooser(p, core),
        // Drafting needs a concept that exists: a brand-new topic of the
        // reader's own has nothing written about it yet, and the core
        // refuses to ask a model to invent a syllabus. Absent, not greyed.
        if (concept != null || trouble != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (concept != null)
                PaperRow(
                  title: _drafting
                      ? 'Asking your AI…'
                      : 'Draft some with your AI',
                  sub: _draftSubtitle(),
                  subLines: 2,
                  rule: false,
                  onTap: _drafting ? null : (BuildContext row) => _draft(row),
                ),
              if (trouble != null) ...<Widget>[
                const SizedBox(height: PaperSpace.s2),
                Text(trouble, style: PaperType.body.copyWith(color: p.ink)),
              ],
            ],
          ),
        if (_drafts.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const PaperLabel('Drafts · tap one to edit it', gutter: 0),
              for (final Draft d in _drafts)
                PaperRow(
                  title: d.prompt,
                  sub: d.answer,
                  subLines: 3,
                  onTap: (_) => _use(d),
                ),
              const SizedBox(height: PaperSpace.s2),
              Text(
                // Whose words these are, as `AiSaid` says for an explanation.
                'Written by your AI, not by the syllabus. Nothing is kept until '
                'you keep it.',
                style: PaperType.small.copyWith(color: p.inkFaint),
              ),
            ],
          ),
      ],
    );
  }

  /// What the card is about: fixed when there is nothing to choose, a list
  /// when there is - the chosen one ticked, a mark and not a colour (I-35).
  Widget _aboutChooser(Paper p, CoreView? core) {
    final String? fixed = widget.concept;
    if (fixed != null) {
      return PaperBox(label: 'About', value: core?.nameOf(fixed) ?? fixed);
    }
    Widget? tick(String? about, String title) =>
        _about == about ? PenTick(done: true, onTap: null, label: title) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PaperLabel('About', gutter: 0),
        for (final NamedConcept c in widget.candidates)
          PaperRow(
            title: c.title,
            sub: isOwnConcept(c.concept)
                ? 'Your own topic'
                : 'Named in this note',
            trailing: tick(c.concept, c.title),
            onTap: (_) => setState(() => _about = c.concept),
          ),
        PaperRow(
          title: 'A topic of your own',
          sub: 'For something no syllabus here holds',
          trailing: tick(_ownTopic, 'A topic of your own'),
          onTap: (_) => setState(() => _about = _ownTopic),
        ),
        if (_about == _ownTopic && _declared == null) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          PaperField(
            controller: _topic,
            label: 'What to call it',
            hint: 'e.g. Organic reactions',
            capitalization: TextCapitalization.sentences,
          ),
        ],
      ],
    );
  }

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
