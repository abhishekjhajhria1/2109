/// Record a room, and keep what was said as a note (ADR-0072).
///
/// The other half of `speak.dart`. That one is a sentence held down and spoken
/// into a field; this is a lecture, a class or a conversation — minutes of it —
/// read afterwards by a model on the phone.
///
/// Three things it will not do, each on purpose:
///
/// - **It does not record a call.** No third-party app on either platform can,
///   and an app that tried would be removed rather than shipped.
/// - **It does not start on its own**, ever. Recording begins on a tap and ends
///   on a tap, and the audio is deleted the moment the words exist.
/// - **It does not keep the note for you.** The transcript lands in a field the
///   reader can edit, and nothing is written until they say so — the same rule
///   dictation follows, because a recogniser deciding what you said is not an
///   explicit action (ADR-0051).
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/beat.dart';
import '../core/brain.dart';
import '../core/ears.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import 'note.dart';

/// Opens the recorder, grown out of [origin] - or, with [rise], from the
/// window's foot, when a shortcut asked for it.
void showListen(BuildContext origin, {bool rise = false}) {
  showGrown(
    origin,
    title: 'Record the room',
    rise: rise,
    body: (BuildContext c) => const ListenSheet(),
  );
}

class ListenSheet extends StatefulWidget {
  const ListenSheet({super.key});

  @override
  State<ListenSheet> createState() => _ListenSheetState();
}

class _ListenSheetState extends State<ListenSheet> {
  final Ears _ears = Ears();
  final TextEditingController _fixed = TextEditingController();

  bool _looked = false;
  bool _held = false;

  /// Whether a recording notice will be seen. Checked once the recording is
  /// actually going, because the answer is decided by a dialog that is still up
  /// when [_start] returns.
  bool _noticed = true;
  bool _askedAboutNotices = false;

  /// When this take started, so the sheet can say how long it has been going.
  DateTime? _since;
  Beat? _tick;

  @override
  void initState() {
    super.initState();
    _ears.addListener(_moved);
    unawaited(_look());
  }

  @override
  void dispose() {
    _tick?.dispose();
    _ears.removeListener(_moved);
    _ears.dispose();
    _fixed.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    final ({bool present, int bytes}) model = await _ears.model();
    if (!mounted) return;
    setState(() {
      _held = model.present;
      _looked = true;
    });
  }

  void _moved() {
    // Once it is actually recording, find out whether anybody outside this
    // screen can tell. The answer is settled by a dialog that was still up when
    // `start` returned, so it cannot be asked any earlier.
    if (_ears.state == Hearing.listening && !_askedAboutNotices) {
      _askedAboutNotices = true;
      unawaited(
        _ears.noticed().then((bool seen) {
          if (mounted) setState(() => _noticed = seen);
        }),
      );
    }
    // The transcript lands in the field polished, and only just: fillers out, a
    // repeated word collapsed, a concept's real spelling restored. The core
    // does it, as it does for dictation.
    if (_ears.state == Hearing.heard && _fixed.text.isEmpty) {
      final Brain? brain = CoreHost.maybeActOn(context)?.brain;
      _fixed.text = brain == null
          ? _ears.said
          : parsePolished(brain.polish(_ears.said));
      _tick?.dispose();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? failure = _ears.failure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SheetLead(
          _held
              ? 'A lecture, a class, a conversation. It is read on this phone, '
                    'and the recording is deleted as soon as the words exist.'
              : 'This needs a voice model on the phone. It is downloaded once '
                    'and works with no network after that.',
        ),
        const SizedBox(height: PaperSpace.s4),
        if (!_looked)
          Text('Looking…', style: PaperType.body.copyWith(color: p.inkSoft))
        else if (!_held)
          ..._models(p)
        else
          ..._recorder(p),
        if (failure != null) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(failure, style: PaperType.body.copyWith(color: p.ink)),
        ],
      ],
    );
  }

  /// Two buttons side by side, wrapping when they do not fit.
  static Widget _buttons(List<Widget> buttons) => Wrap(
    spacing: PaperSpace.s2,
    runSpacing: PaperSpace.s2,
    children: buttons,
  );

  /// A faint line under the buttons, saying what they do.
  static Widget _faint(Paper p, String words) => Padding(
    padding: const EdgeInsets.only(top: PaperSpace.s2),
    child: Text(words, style: PaperType.small.copyWith(color: p.inkFaint)),
  );

  /// The sizes, with what each costs said before it is chosen.
  List<Widget> _models(Paper p) {
    final int? fetching = _ears.fetching;
    if (fetching != null) {
      return <Widget>[
        Text(
          'Downloading… $fetching%',
          style: PaperType.body.copyWith(color: p.ink),
        ),
        _faint(
          p,
          'It is checked against a known fingerprint before it is used.',
        ),
      ];
    }

    return <Widget>[
      for (final VoiceModel model in VoiceModel.offered)
        PaperRow(
          title: '${model.name} · ${model.size}',
          sub: model.note,
          subLines: 2,
          onTap: (BuildContext _) => _fetch(model),
        ),
    ];
  }

  /// The recorder itself: one tap in, one tap out.
  List<Widget> _recorder(Paper p) {
    switch (_ears.state) {
      case Hearing.listening:
        final Duration run = DateTime.now().difference(
          _since ?? DateTime.now(),
        );
        return <Widget>[
          Text(
            'Listening · ${_said(run)}',
            style: PaperType.focus.copyWith(
              color: p.ink,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          _faint(
            p,
            'Everyone in the room should know. That part is yours, not ours.',
          ),
          // **Said, rather than quietly true** (ADR-0075). Without the
          // notification permission the recording still runs and the notice is
          // hidden — so leaving the app would mean recording with nothing on
          // screen saying so and no way back in. The phone's own microphone
          // indicator is still there, and it is named, because it is the thing
          // the reader can actually look for.
          if (!_noticed) ...<Widget>[
            const SizedBox(height: PaperSpace.s2),
            Text(
              'This will keep recording if you leave the app, but your phone '
              'will not show a notice for it — you turned those off. The '
              'microphone dot at the top of the screen still appears.',
              style: PaperType.small.copyWith(color: p.ink),
            ),
          ],
          const SizedBox(height: PaperSpace.s4),
          _buttons(<Widget>[
            InkButton(label: 'Stop and read it back', onTap: _stop),
            QuietButton(
              label: 'Throw it away',
              onTap: () => unawaited(_ears.cancel()),
            ),
          ]),
          _faint(p, 'The recording is deleted once the words exist.'),
        ];

      case Hearing.thinking:
        return <Widget>[
          Text('Reading it…', style: PaperType.body.copyWith(color: p.ink)),
          _faint(p, 'On this phone. A long recording takes a while.'),
        ];

      case Hearing.heard:
        return <Widget>[
          PaperField(
            controller: _fixed,
            hint: 'What was said',
            rows: 6,
            // The lines below follow what is in the field, edits and all.
            onChanged: (String _) => setState(() {}),
          ),
          ..._found(p),
          const SizedBox(height: PaperSpace.s4),
          _buttons(<Widget>[
            InkButton(label: 'Keep it as a note', onTap: _keep),
            QuietButton(
              label: 'Throw it away',
              onTap: () => unawaited(_ears.cancel()),
            ),
          ]),
          _faint(p, 'Yours to edit first. Throw it away and nothing is kept.'),
        ];

      case Hearing.idle:
      case Hearing.asking:
      case Hearing.failed:
        final bool asking = _ears.state == Hearing.asking;
        return <Widget>[
          InkButton(
            label: asking ? 'Waiting for the microphone…' : 'Start recording',
            onTap: asking ? null : _start,
            wide: true,
          ),
          _faint(p, 'One tap to start, one to stop.'),
        ];
    }
  }

  /// The lines holding the reader's words (ADR-0104), found by the core in
  /// what is in the field now. **Listed, not yet actionable**: a line to come
  /// back to points at a note, and there is no note until this is kept — the
  /// note it opens into lists the same lines with a time to choose.
  List<Widget> _found(Paper p) {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    final List<String> words =
        CoreHost.maybeOf(context)?.keywords ?? const <String>[];
    final Brain? brain = core?.brain;
    if (brain == null || words.isEmpty || _fixed.text.trim().isEmpty) {
      return const <Widget>[];
    }
    final List<KeywordHit> hits = KeywordHit.parseAll(
      brain.keywordHits(_fixed.text),
    );
    if (hits.isEmpty) return const <Widget>[];
    return <Widget>[
      const SizedBox(height: PaperSpace.s5),
      const PaperLabel('Lines with your words', gutter: 0),
      const SizedBox(height: PaperSpace.s3),
      for (final KeywordHit hit in hits)
        Padding(
          padding: const EdgeInsets.only(bottom: PaperSpace.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(hit.text, style: PaperType.body.copyWith(color: p.ink)),
              Text(
                hit.words.join(' · '),
                style: PaperType.small.copyWith(color: p.inkFaint),
              ),
            ],
          ),
        ),
      Text(
        'Keep it, and any of these can be a line to come back to.',
        style: PaperType.small.copyWith(color: p.inkFaint),
      ),
    ];
  }

  /// Minutes and seconds, which is all a recording needs said about it.
  static String _said(Duration run) {
    final String seconds = (run.inSeconds % 60).toString().padLeft(2, '0');
    return '${run.inMinutes}:$seconds';
  }

  Future<void> _fetch(VoiceModel model) async {
    final bool got = await _ears.fetch(model);
    if (!mounted) return;
    setState(() => _held = got);
  }

  Future<void> _start() async {
    await _ears.start();
    if (!mounted) return;
    _since = DateTime.now();
    // On the second while the app is in front; coming back shows the
    // time at once (ADR-0200).
    _tick?.dispose();
    _tick = Beat(
      every: const Duration(seconds: 1),
      onBeat: () {
        if (mounted && _ears.state == Hearing.listening) setState(() {});
      },
    );
  }

  Future<void> _stop() async {
    _tick?.dispose();
    await _ears.stop(language: Ears.here);
  }

  /// Writes it down as a note, and opens it — the same ending dictation has.
  void _keep() {
    final String text = _fixed.text.trim();
    if (text.isEmpty) return;
    String? made;
    if (!sheetWrite(CoreHost.maybeActOn(context), (Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.saveNote(noteId: note, text: text, at: now);
      made = note;
    })) {
      return;
    }
    final String? id = made;
    if (id == null) return;
    Feel.done();
    Grown.handOff(context, (BuildContext from) => showNote(from, id));
  }
}
