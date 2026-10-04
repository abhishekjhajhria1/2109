/// Studying with somebody (ADR-0096): signing in, a code to show, a code to
/// enter, and what the people you study with may see.
///
/// ## The order of the sheet is the order of the questions
///
/// A careful person asks *what would they see*, then *how do we meet*, then
/// *how do I stop*. So the sentence about what travels comes first, above
/// everything, and says what never travels too; the codes come next; the
/// switch for what they see sits under them; and signing out and deleting the
/// account are last, where a person looking for a way out looks.
///
/// ## Nothing here is a directory
///
/// There is no search and no list of people to add. People meet by a code one
/// of them chose to show (*"nothing beyond QR and codes"*, the owner, 19 Sep
/// 2026) - on this phone as a QR another phone's camera reads, or as eight
/// characters read aloud.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/party.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/qr.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';

/// Opens the party sheet, with [code] ready to look up when a link opened
/// the app on one.
void showParty(BuildContext context, {String? code}) {
  showSheet(context, (BuildContext c) => PartySheet(code: code));
}

/// What a grain is called where the reader chooses it.
String grainTitle(String grain) => switch (grain) {
  'shape' => 'Your shape',
  'warmth' => 'Your shape, and how warm it is',
  _ => 'Nothing',
};

/// The sheet. Every optional field is a seam for a test or the camera; the
/// app passes none of them and reads the host instead.
class PartySheet extends StatefulWidget {
  const PartySheet({
    super.key,
    this.code,
    this.party,
    this.core,
    this.grain,
    this.qr,
    this.now,
    this.invitation,
  });

  /// A code already asked for, shown at once: a seam for the camera.
  final Invitation? invitation;

  /// A code to look up at once: the link another phone's QR opened.
  final String? code;

  final Party? party;
  final PartyCore? core;

  /// What the party may see, from the log. Null reads the host.
  final String? grain;

  /// Draws a QR's rows for a link. Null asks the core.
  final List<String> Function(String link)? qr;

  final DateTime? now;

  @override
  State<PartySheet> createState() => _PartySheetState();
}

class _PartySheetState extends State<PartySheet> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _typed = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _circle = TextEditingController();

  bool _busy = false;
  bool _sent = false;
  bool _choosingGroup = false;
  bool _deleting = false;
  String? _said;
  Invitation? _invitation;
  Preview? _preview;

  Party? get _party => widget.party ?? CoreHost.maybeActOn(context)?.party;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final String? code = widget.code;
    if (code != null) _typed.text = code;
    _invitation = widget.invitation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final Party? party = _party;
      if (party != null) {
        _name.text = party.lastName ?? '';
        if (party.signedIn) {
          _run((Party p, PartyCore core) async {
            await p.sync(core, _now);
            return null;
          });
        }
      }
      if (code != null && (party?.signedIn ?? false)) _lookUp();
    });
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _email,
      _code,
      _typed,
      _name,
      _circle,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Runs [work] with the party and the core, the injected ones in a test
  /// and the host's otherwise, and shows what it said.
  Future<void> _run(
    Future<String?> Function(Party party, PartyCore core) work,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    String? said;
    final Party? party = widget.party;
    final PartyCore? core = widget.core;
    if (party != null && core != null) {
      said = await work(party, core);
    } else {
      said = await CoreHost.maybeActOn(context)?.withParty<String?>(work);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = said;
    });
  }

  // ---- signing in ----------------------------------------------------------

  void _askForCode() => _run((Party p, PartyCore core) async {
    final String? said = await p.requestCode(_email.text);
    if (said == null && mounted) setState(() => _sent = true);
    return said;
  });

  void _signIn() => _run((Party p, PartyCore core) async {
    final String? said = await p.signIn(core, _email.text, _code.text, _now);
    if (said == null && mounted) {
      _name.text = p.lastName ?? '';
      if (_typed.text.trim().isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _lookUp());
      }
    }
    return said;
  });

  // ---- codes ---------------------------------------------------------------

  void _invite(String kind) {
    if (kind == 'group' && !_choosingGroup) {
      setState(() => _choosingGroup = true);
      return;
    }
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _said = 'Say what you would like to be called first.');
      return;
    }
    _run((Party p, PartyCore core) async {
      final ({Invitation? invitation, String? said}) got = await p.invite(
        kind,
        name,
        circleName: kind == 'group' ? _circle.text.trim() : null,
      );
      if (mounted) {
        setState(() {
          _invitation = got.invitation;
          if (got.invitation != null) _choosingGroup = false;
        });
      }
      return got.said;
    });
  }

  void _lookUp() => _run((Party p, PartyCore core) async {
    final ({Preview? preview, String? said}) got = await p.preview(
      core,
      _typed.text,
    );
    if (mounted) setState(() => _preview = got.preview);
    return got.said;
  });

  void _accept(Preview preview) {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _said = 'Say what you would like to be called first.');
      return;
    }
    _run((Party p, PartyCore core) async {
      final String? said = await p.accept(core, preview.code, name, _now);
      if (said == null && mounted) {
        setState(() {
          _preview = null;
          _typed.clear();
        });
      }
      return said;
    });
  }

  Future<void> _share(String grain) async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    setState(() => _busy = true);
    await host.share(grain);
    if (mounted) setState(() => _busy = false);
  }

  // ---- the sheet -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Party? party = _party;
    final Widget body = party == null
        ? const SizedBox.shrink()
        : ListenableBuilder(
            listenable: party,
            builder: (BuildContext context, Widget? _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: party.signedIn
                  ? _signedIn(context, p, party)
                  : _signedOut(p),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Study with someone',
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 6),
        Text(
          'People you study with see the shape of what you learn: which '
          'concepts, and how they connect. Never a number, a streak or a time '
          'of day. Either of you can stop, whenever you like.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 22),
        if (party != null && !party.configured)
          Text(
            'This build of Nogging has no party server yet.',
            style: Typo.body.copyWith(color: p.ink),
          )
        else
          body,
      ],
    );
  }

  List<Widget> _signedOut(Palette p) => <Widget>[
    Text(
      'Sign in with your email, so the people you study with can find this '
      'phone, and your next one. Nobody you study with ever sees your email, '
      'and nobody can look you up by it.',
      style: Typo.body.copyWith(color: p.ink),
    ),
    const SizedBox(height: 16),
    Writing(
      controller: _email,
      hint: 'Your email',
      action: TextInputAction.send,
      capitalization: TextCapitalization.none,
    ),
    if (_sent) ...<Widget>[
      const SizedBox(height: 10),
      Writing(
        controller: _code,
        hint: 'The six digits we sent',
        action: TextInputAction.done,
        capitalization: TextCapitalization.none,
        autofocus: true,
      ),
    ],
    const SizedBox(height: 16),
    Ledger(
      children: <Widget>[
        if (!_sent)
          AppRow(
            flat: true,
            chevron: false,
            title: _busy ? 'Sending…' : 'Send me a code',
            subtitle: 'Six digits, to your email. It works for ten minutes',
            onTap: _busy ? null : _askForCode,
          )
        else ...<Widget>[
          AppRow(
            flat: true,
            chevron: false,
            title: _busy ? 'Signing in…' : 'Sign in',
            subtitle: 'With the code from the email',
            onTap: _busy ? null : _signIn,
          ),
          AppRow(
            flat: true,
            chevron: false,
            title: 'Send another code',
            subtitle: 'If it did not arrive, or ran out',
            onTap: _busy ? null : _askForCode,
          ),
        ],
      ],
    ),
    ..._saying(p),
  ];

  List<Widget> _signedIn(BuildContext context, Palette p, Party party) {
    final String grain =
        widget.grain ?? CoreHost.maybeOf(context)?.party.grain ?? 'nothing';
    final Preview? preview = _preview;
    final Invitation? invitation = _invitation;
    return <Widget>[
      if (preview != null) ...<Widget>[
        ..._previewing(p, preview),
        const SizedBox(height: 30),
      ],
      const SectionLabel('Your name, as they will see it'),
      Writing(
        controller: _name,
        hint: 'A first name, or what your friends call you',
        action: TextInputAction.done,
      ),
      const SizedBox(height: 26),
      const SectionLabel('Show your code'),
      if (invitation != null)
        ..._showing(p, invitation)
      else ...<Widget>[
        if (_choosingGroup) ...<Widget>[
          Writing(
            controller: _circle,
            hint: "The group's name, like GMAT October",
            action: TextInputAction.done,
            autofocus: true,
          ),
          const SizedBox(height: 12),
        ],
        Ledger(
          children: <Widget>[
            if (!_choosingGroup) ...<Widget>[
              AppRow(
                flat: true,
                chevron: false,
                title: 'For one person',
                subtitle: "You each see the other's shape",
                onTap: _busy ? null : () => _invite('pair'),
              ),
              AppRow(
                flat: true,
                chevron: false,
                title: 'For a guardian',
                subtitle: 'They see your shape; you see nothing of theirs',
                onTap: _busy ? null : () => _invite('guardian'),
              ),
            ],
            AppRow(
              flat: true,
              chevron: false,
              title: _choosingGroup ? "Make the group's code" : 'For a group',
              subtitle: 'Everyone in it sees everyone',
              onTap: _busy ? null : () => _invite('group'),
            ),
          ],
        ),
      ],
      const SizedBox(height: 26),
      const SectionLabel('Enter their code'),
      Writing(
        controller: _typed,
        hint: 'Eight letters and numbers, like 7K2M-9QXD',
        action: TextInputAction.search,
        capitalization: TextCapitalization.characters,
      ),
      const SizedBox(height: 12),
      Ledger(
        children: <Widget>[
          AppRow(
            flat: true,
            chevron: false,
            title: _busy ? 'Looking…' : 'Look it up',
            subtitle: 'Nothing happens until you say yes',
            onTap: _busy ? null : _lookUp,
          ),
        ],
      ),
      ..._saying(p),
      const SizedBox(height: 26),
      const SectionLabel('What they see of you'),
      Ledger(
        children: <Widget>[
          for (final (String g, String says) in <(String, String)>[
            (
              'nothing',
              'Nothing leaves this phone, and what did is taken back',
            ),
            ('shape', 'Which concepts you have met, and how they connect'),
            ('warmth', 'And how well you hold each, in the words the map uses'),
          ])
            AppRow(
              flat: true,
              chevron: false,
              title: grainTitle(g),
              subtitle: says,
              subtitleLines: 2,
              trailing: g == grain
                  ? Text('ON', style: Typo.section.copyWith(color: p.ink))
                  : null,
              onTap: g == grain || _busy ? null : () => _share(g),
            ),
        ],
      ),
      if (party.circles.isNotEmpty) ...<Widget>[
        const SizedBox(height: 26),
        const SectionLabel('Your groups'),
        Ledger(
          children: <Widget>[
            for (final Circle c in party.circles)
              AppRow(
                flat: true,
                chevron: false,
                title: 'Leave ${c.name}',
                subtitle:
                    'And everyone it brought, unless you study with '
                    'them otherwise',
                subtitleLines: 2,
                onTap: _busy
                    ? null
                    : () => _run(
                        (Party p, PartyCore core) => p.leave(core, c, _now),
                      ),
              ),
          ],
        ),
      ],
      const SizedBox(height: 26),
      const SectionLabel('This phone'),
      Ledger(
        children: <Widget>[
          AppRow(
            flat: true,
            title: party.email ?? 'Signed in',
            subtitle: 'Only you see your email',
          ),
          if (widget.core != null || CoreHost.maybeActOn(context) != null)
            AppRow(
              flat: true,
              title: 'Your key',
              subtitle: _fingerprint(party) ?? 'Made when you signed in',
            ),
          AppRow(
            flat: true,
            chevron: false,
            title: 'Sign out',
            subtitle: 'The people you study with stay in your list',
            onTap: _busy
                ? null
                : () => _run((Party p, PartyCore core) async {
                    await p.signOut();
                    return null;
                  }),
          ),
          AppRow(
            flat: true,
            chevron: false,
            title: _deleting ? 'Tap again to delete it' : 'Delete your account',
            subtitle: 'Everything about you on the server, for good',
            onTap: _busy
                ? null
                : () {
                    if (!_deleting) {
                      setState(() => _deleting = true);
                      return;
                    }
                    _run(
                      (Party p, PartyCore core) => p.deleteAccount(core, _now),
                    );
                  },
          ),
        ],
      ),
    ];
  }

  String? _fingerprint(Party party) {
    final PartyCore? core = widget.core;
    if (core != null) return party.fingerprint(core);
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final brain = host?.brain;
    return brain == null ? null : party.fingerprint(BrainParty(brain));
  }

  List<Widget> _showing(Palette p, Invitation invitation) {
    final List<String> rows = _rows(invitation.link);
    final String lasts = invitation.kind == 'group'
        ? 'for a week, for anyone you show it to'
        : 'for a day, for one person';
    final String who = switch (invitation.kind) {
      'guardian' => 'your guardian',
      'group' => 'anyone you want in ${invitation.circle ?? 'the group'}',
      _ => 'them',
    };
    return <Widget>[
      Center(
        child: QrCode(
          rows: rows,
          label:
              'A code for $who to scan with their phone camera: '
              '${invitation.shown.split('').join(' ')}',
        ),
      ),
      const SizedBox(height: 16),
      Center(
        child: Text(
          invitation.shown,
          style: Typo.title(context).copyWith(
            color: p.ink,
            letterSpacing: 3,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Show this to $who. Their phone camera opens Nogging on it, or they can '
        'type the code under Study with someone. It works $lasts.',
        style: Typo.body.copyWith(color: p.inkSoft),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 14),
      Ledger(
        children: <Widget>[
          AppRow(
            flat: true,
            chevron: false,
            title: 'Copy the link',
            subtitle: 'To send it in a message instead',
            onTap: () =>
                Clipboard.setData(ClipboardData(text: invitation.link)),
          ),
          AppRow(
            flat: true,
            chevron: false,
            title: 'Done',
            subtitle: 'They appear here when they have entered it',
            onTap: () => setState(() => _invitation = null),
          ),
        ],
      ),
    ];
  }

  List<String> _rows(String link) {
    final List<String> Function(String)? injected = widget.qr;
    if (injected != null) return injected(link);
    final brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return const <String>[];
    try {
      final Object? d = jsonDecode(brain.qr(link));
      if (d is! Map<String, dynamic>) return const <String>[];
      return <String>[
        for (final Object? r in (d['rows'] as List?) ?? const <Object?>[])
          if (r is String) r,
      ];
    } on Object {
      return const <String>[];
    }
  }

  List<Widget> _previewing(Palette p, Preview preview) {
    final String sentence = switch (preview.kind) {
      'guardian' =>
        '${preview.name} asks you to be their guardian. You will see the '
            'shape of what they learn; they see nothing of yours.',
      'group' =>
        'Join ${preview.circle ?? 'a group'}'
            '${preview.members.isEmpty ? '' : ', with ${_names(preview.members)}'}. '
            'Everyone in it sees everyone.',
      _ =>
        '${preview.name} wants to study with you. You will each see the '
            "other's shape.",
    };
    final String verb = switch (preview.kind) {
      'guardian' => 'Be ${preview.name}\'s guardian',
      'group' => 'Join the group',
      _ => 'Study with ${preview.name}',
    };
    return <Widget>[
      Text(sentence, style: Typo.body.copyWith(color: p.ink)),
      const SizedBox(height: 12),
      Ledger(
        children: <Widget>[
          AppRow(
            flat: true,
            chevron: false,
            title: _busy ? 'Joining…' : verb,
            subtitle: 'Under the name below',
            onTap: _busy ? null : () => _accept(preview),
          ),
          AppRow(
            flat: true,
            chevron: false,
            title: 'Not now',
            subtitle: 'Nothing is joined',
            onTap: () => setState(() => _preview = null),
          ),
        ],
      ),
    ];
  }

  static String _names(List<String> names) {
    if (names.length == 1) return names.first;
    return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  }

  List<Widget> _saying(Palette p) {
    final String? said = _said;
    if (said == null) return const <Widget>[];
    return <Widget>[
      const SizedBox(height: 10),
      Text(said, style: Typo.body.copyWith(color: p.ink)),
    ];
  }
}

/// A partner's own view, from the log's roster and the host's answers.
extension PartyNames on PartyView {
  /// What this reader calls [id], or null.
  String? nameOf(String id) {
    for (final ({String id, String name}) p in partners) {
      if (p.id == id) return p.name;
    }
    return null;
  }
}
