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
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'note.dart';

/// Opens the recorder.
void showListen(BuildContext context) {
  showSheet(context, (BuildContext c) => const ListenSheet());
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
    final Palette p = Skin.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Record the room'),
        Text(
          _held
              ? 'A lecture, a class, a conversation. It is read on this phone, '
                    'and the recording is deleted as soon as the words exist.'
              : 'This needs a voice model on the phone. It is downloaded once '
                    'and works with no network after that.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        if (!_looked)
          Text('Looking…', style: Typo.body.copyWith(color: p.inkSoft))
        else if (!_held)
          ..._models(p)
        else
          ..._recorder(p),
        if (_ears.failure != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(_ears.failure!, style: Typo.body.copyWith(color: p.ink)),
        ],
      ],
    );
  }

  /// The sizes, with what each costs said before it is chosen.
  List<Widget> _models(Palette p) {
    final int? fetching = _ears.fetching;
    if (fetching != null) {
      return <Widget>[
        Text(
          'Downloading… $fetching%',
          style: Typo.body.copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(
          'It is checked against a known fingerprint before it is used.',
          style: Typo.sub.copyWith(color: p.inkFaint),
        ),
      ];
    }

    return <Widget>[
      Ledger(
        children: <Widget>[
          for (final VoiceModel model in VoiceModel.offered)
            AppRow(
              flat: true,
              chevron: false,
              title: '${model.name} · ${model.size}',
              subtitle: model.note,
              subtitleLines: 2,
              onTap: () => _fetch(model),
            ),
        ],
      ),
    ];
  }

  /// The recorder itself: one tap in, one tap out.
  List<Widget> _recorder(Palette p) {
    switch (_ears.state) {
      case Hearing.listening:
        final Duration run = DateTime.now().difference(
          _since ?? DateTime.now(),
        );
        return <Widget>[
          Text(
            'Listening · ${_said(run)}',
            style: Typo.title(context).copyWith(color: p.ink),
          ),
          const SizedBox(height: 4),
          Text(
            'Everyone in the room should know. That part is yours, not ours.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
          // **Said, rather than quietly true** (ADR-0075). Without the
          // notification permission the recording still runs and the notice is
          // hidden — so leaving the app would mean recording with nothing on
          // screen saying so and no way back in. The phone's own microphone
          // indicator is still there, and it is named, because it is the thing
          // the reader can actually look for.
          if (!_noticed) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'This will keep recording if you leave the app, but your phone '
              'will not show a notice for it — you turned those off. The '
              'microphone dot at the top of the screen still appears.',
              style: Typo.sub.copyWith(color: p.ink),
            ),
          ],
          const SizedBox(height: 16),
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                chevron: false,
                title: 'Stop and read it back',
                subtitle: 'The recording is deleted once the words exist',
                onTap: _stop,
              ),
              AppRow(
                flat: true,
                chevron: false,
                title: 'Throw it away',
                subtitle: 'Nothing is kept',
                onTap: () => unawaited(_ears.cancel()),
              ),
            ],
          ),
        ];

      case Hearing.thinking:
        return <Widget>[
          Text('Reading it…', style: Typo.body.copyWith(color: p.ink)),
          const SizedBox(height: 4),
          Text(
            'On this phone. A long recording takes a while.',
            style: Typo.sub.copyWith(color: p.inkFaint),
          ),
        ];

      case Hearing.heard:
        return <Widget>[
          Writing(
            controller: _fixed,
            hint: 'What was said',
            rows: 6,
            // The lines below follow what is in the field, edits and all.
            onChanged: (String _) => setState(() {}),
          ),
          ..._found(p),
          const SizedBox(height: 16),
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                chevron: false,
                title: 'Keep it as a note',
                subtitle: 'Yours to edit first',
                onTap: _keep,
              ),
              AppRow(
                flat: true,
                chevron: false,
                title: 'Throw it away',
                subtitle: 'Nothing is kept',
                onTap: () => unawaited(_ears.cancel()),
              ),
            ],
          ),
        ];

      case Hearing.idle:
      case Hearing.asking:
      case Hearing.failed:
        return <Widget>[
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                chevron: false,
                title: _ears.state == Hearing.asking
                    ? 'Waiting for the microphone…'
                    : 'Start recording',
                subtitle: 'One tap to start, one to stop',
                onTap: _ears.state == Hearing.asking ? null : _start,
              ),
            ],
          ),
        ];
    }
  }

  /// The lines holding the reader's words (ADR-0104), found by the core in
  /// what is in the field now. **Listed, not yet actionable**: a line to come
  /// back to points at a note, and there is no note until this is kept — the
  /// note it opens into lists the same lines with a time to choose.
  List<Widget> _found(Palette p) {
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
      const SizedBox(height: 18),
      const SectionLabel('Lines with your words'),
      for (final KeywordHit hit in hits)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(hit.text, style: Typo.body.copyWith(color: p.ink)),
              Text(
                hit.words.join(' · '),
                style: Typo.caption.copyWith(color: p.inkFaint),
              ),
            ],
          ),
        ),
      Text(
        'Keep it, and any of these can be a line to come back to.',
        style: Typo.sub.copyWith(color: p.inkFaint),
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
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;

    String? made;
    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.saveNote(noteId: note, text: text, at: now);
      made = note;
    });

    Feel.done();
    ShellScope.of(context).dismissTop();
    final String? id = made;
    if (id != null) showNote(context, id);
  }
}
