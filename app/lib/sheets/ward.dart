/// Ward's settings: what it is called, whether it speaks first, and when
/// (ADR-0138).
///
/// The one sentence: **when may Ward speak to you?**
///
/// The name is a choice of two: *Saekhi*, the app's own name, or a name the
/// reader brings. No other name is ever offered (the owner, 28 Oct 2026).
///
/// Every control writes the whole setting at once (`ButlerSet`), the moment it
/// is touched - no *Save* at the bottom, out of reach. Until the reader sets it
/// up here, Ward never speaks first. Turning a time on is the moment of value,
/// so it is also when the notification permission is asked for, and never at
/// launch.
library;

import 'dart:async';

import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/prefs.dart';

/// Times the brief may come, local minutes past midnight. Seven is the
/// earliest: the core never speaks in quiet hours (ADR-0103).
const List<int?> morningTimes = <int?>[
  null,
  7 * 60,
  7 * 60 + 30,
  8 * 60,
  9 * 60,
];

/// Times the look-back may come. Before eleven, when quiet hours begin.
const List<int?> eveningTimes = <int?>[null, 20 * 60, 21 * 60, 22 * 60];

/// `7:30`, or `Off`.
String timeSaid(int? minute) => minute == null
    ? 'Off'
    : '${minute ~/ 60}:${(minute % 60).toString().padLeft(2, '0')}';

/// The kinds of nudge, in the words the reader reads them in.
const Map<String, String> kindSaid = <String, String>{
  'morning': 'The morning brief',
  'evening': 'The evening look-back',
  'study': 'The start of your study',
  'fading': 'What is fading',
  'week': 'Look back at your week',
};

class WardSettings extends StatefulWidget {
  const WardSettings({super.key, required this.view});

  final CoreView view;

  @override
  State<WardSettings> createState() => _WardSettingsState();
}

class _WardSettingsState extends State<WardSettings> {
  late final TextEditingController _name = TextEditingController(
    text: widget.view.ward.named ? widget.view.ward.name : '',
  );

  /// Whether the field for a name of the reader's own is open. Choosing it
  /// writes nothing; the name is kept once it is typed.
  late bool _own = widget.view.ward.named;

  /// Held so a name typed and never submitted is still kept when the room
  /// closes: nothing typed is lost (`mobile-ux`).
  CoreHostState? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _host = CoreHost.maybeActOn(context);
  }

  @override
  void dispose() {
    final String typed = _name.text.trim();
    if (typed.isNotEmpty && typed != widget.view.ward.name) {
      _write(_host, name: typed);
    }
    _name.dispose();
    super.dispose();
  }

  /// What this sheet last wrote, until the core's answer arrives with it
  /// (ADR-0199): the refresh after a write comes a moment later, and a second
  /// change made meanwhile must build on the first, not on what the screen
  /// still shows - or a new evening would put the old morning back.
  WardSetting? _written;

  WardSetting get _setting =>
      _written ??
      widget.view.ward.setting ??
      const WardSetting(speaks: true, morning: 7 * 60 + 30, evening: 21 * 60);

  @override
  void didUpdateWidget(WardSettings old) {
    super.didUpdateWidget(old);
    // A new answer from the core is after the write: the host shows no
    // refresh read before the last write (`CoreHost._rereadAway`).
    if (!identical(old.view, widget.view)) _written = null;
  }

  void _write(
    CoreHostState? host, {
    String? name,
    bool? speaks,
    int? Function()? morning,
    int? Function()? evening,
  }) {
    if (host == null) return;
    final WardSetting s = _setting;
    final String called = (name ?? _name.text).trim();
    final WardSetting next = WardSetting(
      speaks: speaks ?? s.speaks,
      morning: morning != null ? morning() : s.morning,
      evening: evening != null ? evening() : s.evening,
    );
    host.act(
      (Brain brain) => brain.setButler(
        // Empty is "no name chosen": the core answers with its default
        // (ADR-0144), rather than this sheet writing one into the log.
        name: called,
        speaks: next.speaks,
        morning: next.morning,
        evening: next.evening,
      ),
    );
    if (mounted) _written = next;
    if (next.speaks && (next.morning != null || next.evening != null)) {
      unawaited(host.nudges.ask());
    }
  }

  /// Saekhi, or a name of the reader's own. Going back to Saekhi writes the
  /// empty name, which the core reads as none chosen (ADR-0144).
  void _choose(bool own) {
    setState(() => _own = own);
    if (own) return;
    _name.clear();
    if (widget.view.ward.named) _write(_host, name: '');
  }

  /// Turns the week on or off (ADR-0131): the latest of the two ops decides.
  void _week(bool on) {
    final CoreHostState? host = _host;
    if (host == null) return;
    final DateTime now = DateTime.now();
    host.act(
      (Brain brain) => on
          ? brain.enableFeature('weekly_review', now)
          : brain.dismissFeature('weekly_review', now),
    );
    if (on) unawaited(host.nudges.ask());
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final WardView ward = widget.view.ward;
    final WardSetting? set = ward.setting;
    final WardSetting s = _setting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          set == null
              ? '${ward.name} can brief you each morning and look back with you '
                    'each evening, and says nothing until you choose when.'
              : '${ward.name} plans your day from what you told the app, says '
                    'why, and only ever speaks at the times below.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 18),
        _Label('Name'),
        Segmented<bool>(
          options: const <bool>[false, true],
          selected: _own,
          label: (bool own) => own ? 'A name of your own' : WardView.given,
          onChanged: _choose,
        ),
        if (_own) ...<Widget>[
          const SizedBox(height: 10),
          Writing(
            controller: _name,
            hint: 'Type a name',
            capitalization: TextCapitalization.words,
            autofocus: !ward.named,
            onSubmitted: (String typed) => _write(_host, name: typed),
          ),
        ],
        const SizedBox(height: 18),
        if (set == null)
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                title: 'Turn on the brief and the look-back',
                subtitle:
                    'At 7:30 each morning and 21:00 each evening. '
                    'Change either below.',
                subtitleLines: 2,
                onTap: () => _write(_host, speaks: true),
              ),
            ],
          )
        else ...<Widget>[
          _Label('Speaks first'),
          Segmented<bool>(
            isSwitch: true,
            options: const <bool>[true, false],
            selected: s.speaks,
            label: (bool on) => on ? 'At these times' : 'Never',
            onChanged: (bool on) => _write(_host, speaks: on),
          ),
          const SizedBox(height: 18),
          _Label('The morning brief'),
          Segmented<int?>(
            options: morningTimes,
            selected: s.morning,
            label: timeSaid,
            onChanged: (int? m) => _write(_host, morning: () => m),
          ),
          const SizedBox(height: 18),
          _Label('The evening look-back'),
          Segmented<int?>(
            options: eveningTimes,
            selected: s.evening,
            label: timeSaid,
            onChanged: (int? e) => _write(_host, evening: () => e),
          ),
          const SizedBox(height: 10),
          Text(
            'Never between 23:00 and 7:00. Times you chose for a task always '
            'ring, whatever is set here.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ],
        const SizedBox(height: 22),
        _Label('Look back at your week'),
        Segmented<bool>(
          isSwitch: true,
          options: const <bool>[true, false],
          selected: widget.view.week.on,
          label: (bool on) => on ? 'On ${widget.view.week.day}s' : 'Off',
          onChanged: _week,
        ),
        const SizedBox(height: 10),
        Text(
          'One look back at the week: what you kept, did and practised, and '
          'what is still open. By name, never a score. It stands in for that '
          "evening's look-back.",
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        if (ward.paused.isNotEmpty) ...<Widget>[
          const SizedBox(height: 22),
          _Label('Stopped, because they went unopened'),
          Ledger(
            children: <Widget>[
              for (final String kind in ward.paused)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: kindSaid[kind] ?? kind,
                  subtitle: 'The last five were not opened, so it stopped',
                ),
              AppRow(
                flat: true,
                title: 'Start them again',
                subtitle: '${ward.name} will try once more',
                onTap: () => _write(_host),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    return Padding(
      padding: EdgeInsets.only(left: 4, bottom: 7 * k),
      child: Text(text, style: Typo.section.copyWith(color: p.inkSoft)),
    );
  }
}
