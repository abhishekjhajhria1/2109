/// The linked folder's two doors (ADR-0126): the row in Settings that links
/// and stops it, and the row on the Desk that says new pictures are there.
///
/// **The op comes first, then Android's picker**, as every consent here: a
/// reader who cancels the picker has the op taken back the same moment, so
/// the log never says yes to a folder nobody linked.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/brain.dart';
import '../core/catching.dart';
import '../core/folder.dart';
import '../core/view.dart';
import '../design/kit.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import 'shot.dart';

/// *Your screenshots folder*, in Settings > Ways in.
class FolderRow extends StatefulWidget {
  const FolderRow({super.key, this.host = const FolderHost()});

  final FolderHost host;

  @override
  State<FolderRow> createState() => _FolderRowState();
}

class _FolderRowState extends State<FolderRow> {
  FolderState _state = FolderState.none;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  Future<void> _look() async {
    final FolderState state = await widget.host.state();
    if (mounted) setState(() => _state = state);
  }

  void _allow(CoreHostState core, bool on) => core.act(
    (Brain brain) => brain.allowCatching(Catch.folder, on, DateTime.now()),
  );

  Future<void> _link() async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    _allow(core, true);
    final FolderState? linked = await widget.host.link();
    if (!mounted) return;
    if (linked == null || !linked.linked) {
      _allow(core, false);
      return;
    }
    setState(() => _state = linked);
  }

  Future<void> _stop() async {
    final CoreHostState? core = CoreHost.maybeActOn(context);
    if (core == null) return;
    _allow(core, false);
    await widget.host.stop();
    if (mounted) setState(() => _state = FolderState.none);
  }

  @override
  Widget build(BuildContext context) {
    final bool allowed = CoreHost.maybeOf(context)?.catching.folder ?? false;
    final bool on = allowed && _state.linked;
    return AppRow(
      flat: true,
      chevron: false,
      title: 'Your screenshots folder',
      subtitle: on
          ? '${_state.name ?? 'Linked'} · new ones wait on the Desk · tap to stop'
          : _state.gone
          ? "Can't see the folder any more · tap to link it again"
          : 'Link it, and new screenshots wait on the Desk. Nothing is read '
                'until you keep one',
      subtitleLines: 2,
      onTap: on ? _stop : _link,
    );
  }
}

/// *3 new screenshots*, at the top of the Desk's saved things. Absent when
/// the folder is not linked, not allowed, or holds nothing new. Listed when
/// it is built and when the app comes back to the front - never otherwise.
class FolderTray extends StatefulWidget {
  const FolderTray({super.key, this.host = const FolderHost(), this.allowed});

  final FolderHost host;

  /// The core's answer, for a test. Null in the app, which asks the core.
  final bool? allowed;

  @override
  State<FolderTray> createState() => _FolderTrayState();
}

class _FolderTrayState extends State<FolderTray> with WidgetsBindingObserver {
  List<String> _fresh = const <String>[];
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool allowed =
        widget.allowed ?? CoreHost.maybeOf(context)?.catching.folder ?? false;
    if (allowed != _allowed) {
      _allowed = allowed;
      unawaited(_list());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_list());
  }

  /// **Only with the core's yes**: a persisted grant without the op lists
  /// nothing.
  Future<void> _list() async {
    if (_allowed != true) {
      if (_fresh.isNotEmpty && mounted) {
        setState(() => _fresh = const <String>[]);
      }
      return;
    }
    final List<String> fresh = await widget.host.fresh();
    if (mounted) setState(() => _fresh = fresh);
  }

  Future<void> _look() async {
    final List<String> fresh = _fresh;
    await widget.host.seen();
    if (!mounted) return;
    setState(() => _fresh = const <String>[]);
    // The tray goes as the review opens, so the review rises.
    showShots(context, fresh, rise: true);
  }

  Future<void> _later() async {
    await widget.host.seen();
    if (mounted) setState(() => _fresh = const <String>[]);
  }

  @override
  Widget build(BuildContext context) {
    if (_fresh.isEmpty) return const SizedBox.shrink();
    final int n = _fresh.length;
    return Padding(
      padding: const EdgeInsets.only(top: PaperSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaperRow(
            title: n == 1 ? '1 new screenshot' : '$n new screenshots',
            sub: 'From your folder · look, and keep what you want',
            chevron: true,
            onTap: (_) => _look(),
          ),
          PaperRow(
            title: 'Not now',
            sub: 'Only newer ones will show here',
            rule: false,
            onTap: (_) => _later(),
          ),
        ],
      ),
    );
  }
}
