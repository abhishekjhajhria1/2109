/// Study mode's doors (ADR-0128): the consent, the row in Settings, and
/// *Start Study mode* on the study block Today is about to begin.
///
/// The one sentence: **may Saekhi make your phone quiet for a block you
/// planned?** Asked once, in our words, before Android's own screen - and
/// **started only by the reader's tap**, never on its own, ended by the
/// block's end or by *End* on the notification it always shows.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/focus.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/paper/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';

/// `18:40`.
String _clock(DateTime at) =>
    '${at.hour}:${at.minute.toString().padLeft(2, '0')}';

/// The consent, in the app's words, before Android's.
void showFocusConsent(
  BuildContext context, {
  FocusHost host = const FocusHost(),
}) {
  showSheet(context, (BuildContext _) => FocusConsent(host: host));
}

class FocusConsent extends StatelessWidget {
  const FocusConsent({super.key, this.host = const FocusHost()});

  final FocusHost host;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Study mode'),
        Text(
          'When a study block on Today begins, you can tap Start and your '
          'phone goes quiet until the block ends. Alarms, starred contacts and '
          'a second call from the same person still come through.',
          style: Typo.body.copyWith(color: p.ink, height: 1.5),
        ),
        const SizedBox(height: 10),
        Text(
          'It never starts on its own. End it any time from its notification. '
          'Android will ask you to let Saekhi use Do Not Disturb.',
          style: Typo.sub.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Allow Study mode',
              subtitle: 'Then Android’s Do Not Disturb screen',
              onTap: () => _allow(context),
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Not now',
              subtitle: 'Nothing changes',
              onTap: () => ShellScope.of(context).dismissTop(),
            ),
          ],
        ),
      ],
    );
  }

  /// The op first, then Android's screen - in that order, always.
  Future<void> _allow(BuildContext context) async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    ShellScope.of(context).dismissTop();
    if (core == null) return;
    core.act((Brain brain) => brain.allowFocus(true, DateTime.now()));
    final FocusState state = await host.state();
    if (!state.access) await host.openAccess();
  }
}

/// *Study mode* in Settings > Your rhythm: allow, or stop.
class StudyModeRow extends StatefulWidget {
  const StudyModeRow({
    super.key,
    required this.allowed,
    this.host = const FocusHost(),
  });

  /// The core's answer.
  final bool allowed;
  final FocusHost host;

  @override
  State<StudyModeRow> createState() => _StudyModeRowState();
}

class _StudyModeRowState extends State<StudyModeRow>
    with WidgetsBindingObserver {
  FocusState _state = FocusState.none;

  /// Stopped in this visit, while Android still grants the access: the row
  /// that offers to take it back too (ADR-0128).
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  Future<void> _look() async {
    final FocusState state = await widget.host.state();
    if (mounted) setState(() => _state = state);
  }

  Future<void> _stop() async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    core.act((Brain brain) => brain.allowFocus(false, DateTime.now()));
    await widget.host.remove();
    if (mounted) setState(() => _stopped = true);
  }

  @override
  Widget build(BuildContext context) {
    final bool on = widget.allowed;
    return Ledger(
      children: <Widget>[
        AppRow(
          flat: true,
          chevron: false,
          title: 'Study mode',
          subtitle: !on
              ? 'A quiet phone for a study block you planned. Off'
              : !_state.access
              ? 'Allowed, but Android has not let Saekhi use Do Not Disturb · '
                    'tap to stop'
              : 'On. Start it from a study block on Today · tap to stop',
          subtitleLines: 2,
          onTap: on
              ? _stop
              : () => showFocusConsent(context, host: widget.host),
        ),
        if (on && !_state.access)
          AppRow(
            flat: true,
            title: 'Let Saekhi use Do Not Disturb',
            subtitle: 'Android’s own screen',
            onTap: widget.host.openAccess,
          ),
        if (!on && _stopped && _state.access)
          AppRow(
            flat: true,
            title: 'Take back Do Not Disturb access too',
            subtitle: 'Android still allows it until you turn it off there',
            onTap: widget.host.openAccess,
          ),
      ],
    );
  }
}

/// *Start Study mode* under the study block that is on now or next, once the
/// reader allowed it. Running, it says until when, and *End*.
class FocusStartRow extends StatefulWidget {
  const FocusStartRow({
    super.key,
    required this.block,
    this.host = const FocusHost(),
  });

  final DayBlock block;
  final FocusHost host;

  @override
  State<FocusStartRow> createState() => _FocusStartRowState();
}

class _FocusStartRowState extends State<FocusStartRow> {
  FocusState _state = FocusState.none;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  Future<void> _look() async {
    final FocusState state = await widget.host.state();
    if (mounted) setState(() => _state = state);
  }

  Future<void> _start() async {
    final DateTime? ends = widget.block.ends;
    if (ends == null) return;
    if (!_state.access) {
      await widget.host.openAccess();
      return;
    }
    final bool started = await widget.host.start(ends);
    if (!mounted) return;
    ShellScope.of(context).say?.call(
      started ? 'Quiet until ${_clock(ends)}.' : 'Study mode could not start.',
    );
    await _look();
  }

  Future<void> _end() async {
    await widget.host.end();
    await _look();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? ends = widget.block.ends;
    if (ends == null) return const SizedBox.shrink();
    final DateTime? until = _state.until;
    // A paper row under Today's now row (ADR-0128 §3, drawn again since
    // ADR-0205): it went undrawn when Today was rebuilt in the new look.
    if (_state.running && until != null) {
      return PaperRow(
        title: 'Study mode is on',
        sub: 'Quiet until ${_clock(until)} · tap to end',
        onTap: (BuildContext _) => _end(),
      );
    }
    return PaperRow(
      title: 'Start Study mode',
      sub: _state.access
          ? 'A quiet phone until ${_clock(ends)}'
          : 'First let Saekhi use Do Not Disturb, in Android’s screen',
      onTap: (BuildContext _) => _start(),
    );
  }
}
