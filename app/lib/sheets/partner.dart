/// Somebody the reader studies with: their landscape, and the way to stop
/// (ADR-0096).
///
/// **A place you go to, never something always on screen** (I-40). Their
/// landscape is drawn only here, after a tap on their name, so no screen the
/// reader opens anyway sets their study beside somebody else's.
///
/// What is drawn is exactly what they chose to share and no more: at *shape*,
/// a tree in ink for each concept they have met and no colour at all; at
/// *warmth*, each tree at its temperature. No lanterns, no clouds, no moon,
/// and nothing counted - their forest is a picture, not a score.
library;

import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/party.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/scene.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart' show ShellScope;
import 'party.dart' show grainTitle;

/// Opens [partner]'s sheet.
void showPartner(BuildContext context, String partner, String name) {
  showSheet(
    context,
    (BuildContext c) => PartnerSheet(partner: partner, name: name),
  );
}

class PartnerSheet extends StatefulWidget {
  const PartnerSheet({
    super.key,
    required this.partner,
    required this.name,
    this.person,
    this.scene,
    this.grain,
    this.theirGrain,
    this.onRelease,
    this.now,
  });

  final String partner;

  /// What the reader calls them, from the log.
  final String name;

  /// The host's answer about them. Null reads the host.
  final Person? person;

  /// Their landscape. Null asks the core.
  final SceneView? scene;

  /// What the reader shares. Null reads the log.
  final String? grain;

  /// What they share: `shape` or `warmth`, or null when nothing has arrived.
  /// Null reads the box.
  final String? theirGrain;

  final Future<String?> Function()? onRelease;
  final DateTime? now;

  @override
  State<PartnerSheet> createState() => _PartnerSheetState();
}

class _PartnerSheetState extends State<PartnerSheet> {
  bool _stopping = false;
  bool _busy = false;
  String? _said;

  DateTime get _now => widget.now ?? DateTime.now();

  Future<void> _release() async {
    if (!_stopping) {
      setState(() => _stopping = true);
      return;
    }
    setState(() => _busy = true);
    final Future<String?> Function()? injected = widget.onRelease;
    final String? said = injected != null
        ? await injected()
        : await CoreHost.maybeActOn(context)?.withParty<String?>(
            (Party party, PartyCore core) =>
                party.release(core, widget.partner, _now),
          );
    if (!mounted) return;
    if (said == null) {
      context.getInheritedWidgetOfExactType<ShellScope>()?.dismissTop();
      return;
    }
    setState(() {
      _busy = false;
      _said = said;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final Party? party = host?.party;
    final Person? person = widget.person ?? party?.person(widget.partner);
    final Opened? opened = party?.openedFrom(widget.partner);
    final SceneView? scene = widget.scene ?? _sceneOf(host, opened);
    final String? theirs = widget.theirGrain ?? _grainOf(opened);
    final String mine =
        widget.grain ?? CoreHost.maybeOf(context)?.party.grain ?? 'nothing';
    final String here = presence(person?.seen, _now);
    final List<String> about = <String>[
      if (here.isNotEmpty) here,
      for (final String c in person?.circles ?? const <String>[]) 'in $c',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(widget.name, style: Typo.title(context).copyWith(color: p.ink)),
        if (about.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(about.join(' · '), style: Typo.body.copyWith(color: p.inkSoft)),
        ],
        const SizedBox(height: 18),
        if (scene != null && !scene.isEmpty) ...<Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 190,
              child: Semantics(
                image: true,
                label: _spoken(widget.name, theirs),
                child: SceneCanvas(scene: scene, stageTop: 22),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            theirs == 'warmth'
                ? 'Their shape, and how warm it is: a tree for each concept '
                      'they have met, at the temperature they hold it.'
                : 'Their shape: a tree for each concept they have met, drawn '
                      'in ink. They share which, not how well.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ] else
          Text(_nothing(person), style: Typo.body.copyWith(color: p.ink)),
        const SizedBox(height: 26),
        const SectionLabel('What they see of you'),
        Text(
          person != null && !person.iShareWith
              ? 'Nothing: you are not sharing with them. They look after you '
                    'only if you ask them to.'
              : mine == 'nothing'
              ? 'Nothing: you share with nobody right now.'
              : grainTitle(mine),
          style: Typo.body.copyWith(color: p.ink),
        ),
        const SizedBox(height: 22),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: _stopping
                  ? 'Tap again to stop'
                  : 'Stop studying with ${widget.name}',
              subtitle: 'Neither of you sees the other any more',
              onTap: _busy ? null : _release,
            ),
          ],
        ),
        if (_said != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(_said!, style: Typo.body.copyWith(color: p.ink)),
        ],
      ],
    );
  }

  SceneView? _sceneOf(CoreHostState? host, Opened? opened) {
    final brain = host?.brain;
    if (brain == null || opened == null) return null;
    try {
      return SceneView.parse(brain.partnerScene(opened.shared, _now));
    } on Object {
      return null;
    }
  }

  static String? _grainOf(Opened? opened) {
    if (opened == null) return null;
    try {
      final Object? d = jsonDecode(opened.shared);
      final Object? grain = d is Map<String, dynamic> ? d['grain'] : null;
      return grain == 'warmth' || grain == 'shape' ? grain as String : null;
    } on FormatException {
      return null;
    }
  }

  static String _nothing(Person? person) {
    if (person == null) {
      return 'Nothing from them yet. Their landscape appears here once the '
          'server has heard from them.';
    }
    if (!person.sharesWithMe) {
      return 'They share nothing with you. A guardian sees you and shares '
          'nothing back, which is what a guardian is.';
    }
    return 'Nothing from them yet: they have not opened Saekhi since you began '
        'studying together, or they share nothing right now.';
  }

  static String _spoken(String name, String? grain) {
    // Never how many: their forest is a picture, not a score (ADR-0100 §7).
    return grain == 'warmth'
        ? "$name's landscape: a tree for each concept they have met, each at "
              'the temperature they hold it.'
        : "$name's landscape: a tree in ink for each concept they have met.";
  }
}
