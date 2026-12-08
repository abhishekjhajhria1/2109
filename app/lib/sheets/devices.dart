/// Your devices (ADR-0069, link v2): the reader's other phones, tablets and
/// browsers on the same network.
///
/// **The question it answers:** which of my devices share this record, and how
/// do I add one?
///
/// Three things, in the order a reader meets them: show this device's code or
/// type another's, the six digits to compare when two meet, and the devices
/// already paired - each with *Catch up* and *Forget*.
///
/// **Pairing is answered only while the code is shown.** A device saying hello
/// needs somebody looking at this screen, because the digits are the entire
/// defence: they match only when nobody sat in the middle. Hiding the code or
/// closing the sheet forgets anything half-done.
///
/// **Joining two apps makes one record of two**, and both screens say so in
/// plain words before *They match*: once ops are merged they never leave a log
/// (rule 1), so there is no un-joining. The line is not shown for a browser:
/// its record has always been the phone's too (ADR-0190 §6, ADR-0069).
///
/// **Catching up is a tap** (the owner, 4 Oct 2026), and once right after
/// pairing. Plain, from the design kit; the redo restyles it later.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/link.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';

/// Opens it, grown out of [origin].
void showDevices(BuildContext origin) {
  showGrown(
    origin,
    title: 'Your devices',
    body: (BuildContext c) => const DevicesSheet(),
  );
}

/// A code or six digits, read character by character against another
/// screen: wide-spaced, with figures that line up.
TextStyle _readout(Paper p) => PaperType.sheet.copyWith(
  color: p.ink,
  letterSpacing: 5,
  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
);

Widget _faint(Paper p, String words) => Padding(
  padding: const EdgeInsets.only(top: PaperSpace.s2),
  child: Text(words, style: PaperType.small.copyWith(color: p.inkFaint)),
);

Widget _buttons(List<Widget> buttons) => Padding(
  padding: const EdgeInsets.only(top: PaperSpace.s4),
  child: Wrap(
    spacing: PaperSpace.s2,
    runSpacing: PaperSpace.s2,
    children: buttons,
  ),
);

/// What joining two apps means, said on both screens before *They match*.
const String joinedForGood = "Both records become one. This can't be undone.";

/// What the top of the sheet is doing.
enum _Mode { rest, showing, joining }

/// The code, the digits, and the devices this one trusts.
class DevicesSheet extends StatefulWidget {
  const DevicesSheet({super.key, this.link, this.caller});

  /// The two sides of the link, when they are not the app's own: a test
  /// pairing two cores on one machine hands each sheet its own. Null in the
  /// app, which reads them from [CoreHost].
  final LinkListener? link;
  final LinkCaller? caller;

  @override
  State<DevicesSheet> createState() => _DevicesSheetState();
}

class _DevicesSheetState extends State<DevicesSheet> {
  LinkListener? _link;
  LinkCaller? _caller;
  LinkKeeper? _keeper;

  _Mode _mode = _Mode.rest;

  /// The code being typed to join a device. Owned here, so what was typed
  /// outlives a rebuild.
  final TextEditingController _code = TextEditingController();

  /// A pinned device's new code, typed to reach it again.
  final TextEditingController _newCode = TextEditingController();

  /// The device found by the typed code, waiting on the digits.
  Joining? _joining;

  /// Whether a join is out on the network.
  bool _finding = false;

  /// The last thing the top half has to say: why a join failed, or how the
  /// first catch-up after it went.
  String? _said;

  /// Which pinned device's new code is being typed, if any.
  String? _readdressing;

  /// How the last catch-up with each device went, while the sheet is open.
  final Map<String, String> _news = <String, String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final LinkListener? link = widget.link ?? host?.link;
    if (link == null || identical(link, _link)) return;
    // A core replaced behind this sheet (ADR-0084: a write that failed
    // poisons it) comes back with a new listener and caller. The old ones
    // are stopped and would answer every tap here with nothing.
    final bool replaced = _link != null;
    _keeper?.removeListener(_redraw);
    _link?.removeListener(_redraw);
    _link = link..addListener(_redraw);
    _caller = widget.caller ?? host?.caller;
    _keeper = link.keeper..addListener(_redraw);
    // A code on screen stays answerable on the new listener.
    if (replaced && _mode == _Mode.showing) link.pairing = true;
  }

  @override
  void dispose() {
    _keeper?.removeListener(_redraw);
    _link?.removeListener(_redraw);
    _hideCode();
    _code.dispose();
    _newCode.dispose();
    super.dispose();
  }

  /// A pin, a cursor or a last-reached time changed, or a device is asking -
  /// from a tap here, or from a device calling this one.
  void _redraw() {
    if (mounted) setState(() {});
  }

  void _showCode() {
    final LinkListener? link = _link;
    if (link == null) return;
    link.pairing = true;
    // Ordinarily already listening; this covers an app that came up without
    // a network and has one now.
    unawaited(link.start());
    setState(() {
      _mode = _Mode.showing;
      _said = null;
    });
  }

  void _hideCode() {
    final LinkListener? link = _link;
    if (link == null) return;
    link.pairing = false;
    link.refuse();
  }

  void _rest() {
    _hideCode();
    setState(() {
      _mode = _Mode.rest;
      _joining = null;
      _finding = false;
    });
  }

  Future<void> _find() async {
    final LinkCaller? caller = _caller;
    final String code = _code.text.trim();
    if (caller == null || code.isEmpty || _finding) return;
    setState(() {
      _finding = true;
      _said = null;
    });
    try {
      final Joining joining = await caller.join(code);
      // The reader may have left the join while it was out.
      if (!mounted || _mode != _Mode.joining) return;
      setState(() => _joining = joining);
    } on LinkTrouble catch (trouble) {
      if (!mounted || _mode != _Mode.joining) return;
      setState(() => _said = trouble.said);
    } finally {
      if (mounted) setState(() => _finding = false);
    }
  }

  Future<void> _theyMatch(Joining joining) async {
    final LinkCaller? caller = _caller;
    if (caller == null) return;
    setState(() {
      _joining = null;
      _mode = _Mode.rest;
      _code.clear();
      _said = 'Paired with ${theKind(joining.kind)}. Catching up…';
    });
    final Reach reach = await caller.confirm(joining);
    if (!mounted) return;
    setState(() {
      _said = null;
      _news[joining.public] = _told(reach);
    });
  }

  Future<void> _catchUp(Peer peer) async {
    final LinkCaller? caller = _caller;
    if (caller == null) return;
    setState(() => _news.remove(peer.public));
    final Future<Reach> going = caller.catchUp(peer.public);
    // Redrawn once it is out, so the row can say it is catching up.
    setState(() {});
    final Reach reach = await going;
    if (!mounted) return;
    setState(() => _news[peer.public] = _told(reach));
  }

  Future<void> _reachAt(Peer peer) async {
    final LinkCaller? caller = _caller;
    final String code = _newCode.text.trim();
    if (caller == null || code.isEmpty) return;
    setState(() {
      _readdressing = null;
      _news.remove(peer.public);
    });
    final Future<Reach> going = caller.reachAt(peer.public, code);
    setState(() {});
    final Reach reach = await going;
    if (!mounted) return;
    _newCode.clear();
    setState(() => _news[peer.public] = _told(reach));
  }

  void _forget(Peer peer) {
    _keeper?.forget(peer.public);
    setState(() {
      _news.remove(peer.public);
      if (_readdressing == peer.public) _readdressing = null;
    });
  }

  /// One line about a catch-up: what it said, or what came across.
  String _told(Reach reach) {
    final String? said = reach.said;
    if (said != null) return said;
    if (!reach.reached) return '';
    if (reach.sent == 0 && reach.took == 0) return 'Already up to date.';
    return 'Sent ${reach.sent} and took ${reach.took}. Both are up to date.';
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    // Read through the inherited view as well, so an exchange or a device
    // asking to pair rebuilds this sheet.
    CoreHost.maybeOf(context);
    final LinkListener? link = _link;
    final List<Peer> peers = _keeper?.peers ?? const <Peer>[];
    final String? said = _said;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Your phones, tablets and laptops, and the browser extension. Once '
          'paired, two apps catch up when you tap Catch up. The browser '
          'catches up on its own while Saekhi is open here.',
          style: PaperType.body.copyWith(color: p.inkSoft, height: 1.5),
        ),
        const SizedBox(height: PaperSpace.s4),
        if (link == null)
          Text(
            'The core is not open yet.',
            style: PaperType.body.copyWith(color: p.inkSoft),
          )
        else
          ...switch (_mode) {
            _Mode.rest => _choose(),
            _Mode.showing => _showing(p, link),
            _Mode.joining => _typing(p),
          },
        if (said != null && said.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(said, style: PaperType.body.copyWith(color: p.ink)),
        ],
        if (peers.isNotEmpty) ...<Widget>[
          const SizedBox(height: PaperSpace.s6),
          const PaperLabel('Paired', gutter: 0),
          for (final Peer peer in peers) ..._peer(p, peer),
          _faint(
            p,
            'Nothing moves until the other device answers, so a catch-up cut '
            'off half way loses nothing. Tap it again.',
          ),
        ],
      ],
    );
  }

  /// Nothing under way: the two ways to begin.
  List<Widget> _choose() => <Widget>[
    PaperRow(
      title: 'Show my code',
      sub: 'For a browser or another device to join this one',
      subLines: 2,
      onTap: (BuildContext _) => _showCode(),
    ),
    PaperRow(
      title: 'Join a device',
      sub: 'Type the code another device is showing',
      subLines: 2,
      onTap: (BuildContext _) => setState(() {
        _mode = _Mode.joining;
        _said = null;
      }),
    ),
  ];

  /// Listening: the code, or a device asking with six digits.
  List<Widget> _showing(Paper p, LinkListener link) {
    final LinkState state = link.state;
    final String? fault = state.fault;
    final String? digits = state.digits;
    return <Widget>[
      if (fault != null)
        Text(fault, style: PaperType.body.copyWith(color: p.inkSoft))
      else if (digits != null)
        ..._asking(p, link, state, digits)
      else ...<Widget>[
        ..._where(p, link, state),
        _buttons(<Widget>[QuietButton(label: 'Hide my code', onTap: _rest)]),
        _faint(p, 'Nothing can ask to pair while it is hidden.'),
      ],
      if (fault != null || digits != null)
        _buttons(<Widget>[QuietButton(label: 'Hide my code', onTap: _rest)]),
    ];
  }

  /// Nothing is asking: show where this device is.
  List<Widget> _where(Paper p, LinkListener link, LinkState state) => <Widget>[
    Text(state.code ?? '', style: _readout(p)),
    const SizedBox(height: PaperSpace.s2),
    Text(
      'On the other device, open Your devices, tap Join a device and type '
      'this code. In the browser, open Saekhi, then Tune this, then Your '
      'phone. This ${link.keeper.kind} is at ${state.host ?? ''}.',
      style: PaperType.small.copyWith(color: p.inkSoft),
    ),
    _faint(
      p,
      'The code is an address, not a secret — it is worth nothing to anybody '
      'who is not already on this network. Nothing is accepted from a device '
      'until six digits match on both screens.',
    ),
  ];

  /// A device is waiting, and only a person can finish this.
  List<Widget> _asking(
    Paper p,
    LinkListener link,
    LinkState state,
    String digits,
  ) => <Widget>[
    Text(
      '${aKind(state.askingKind ?? browserKind)} is asking'
      '${_calls(state.asking, state.askingKind)}.',
      style: PaperType.body.copyWith(color: p.ink),
    ),
    const SizedBox(height: PaperSpace.s3),
    Text(digits, style: _readout(p)),
    const SizedBox(height: PaperSpace.s2),
    Text(
      'It is showing six digits too. They have to be these, character for '
      'character. If they are not, something else answered.',
      style: PaperType.small.copyWith(color: p.inkSoft),
    ),
    if (state.askingIsApp) ...<Widget>[
      const SizedBox(height: PaperSpace.s3),
      Text(joinedForGood, style: PaperType.body.copyWith(color: p.ink)),
    ],
    _buttons(<Widget>[
      InkButton(
        label: 'They match',
        onTap: () {
          final String other = theKind(state.askingKind ?? browserKind);
          final bool app = state.askingIsApp;
          // The digits and the key this button was drawn with. A device
          // that said hello since that frame is not the one the reader
          // compared, and is not pinned: the code stays up and the sheet
          // redraws to what is asking now.
          if (!link.confirm(digits: digits, public: state.askingPublic ?? '')) {
            setState(
              () => _said =
                  'Nothing was paired: a device asked again as you tapped. '
                  'Check the digits once more.',
            );
            return;
          }
          // Done with the code: hidden, so nothing else can ask.
          _rest();
          // True whichever reader tapped first: the other may still be on
          // its digits, or may already have tapped and been told to wait.
          setState(
            () => _said = app
                ? 'Paired with $other. Tap They match there, or Catch up if '
                      'you already have.'
                : 'Paired with $other. It catches up on its own while '
                      'Saekhi is open here.',
          );
        },
      ),
      QuietButton(
        label: 'They do not',
        onTap: () {
          link.refuse();
          setState(() {});
        },
      ),
    ]),
    _faint(
      p,
      state.askingIsApp
          ? 'They match joins the two records. They do not pairs nothing.'
          : 'They match pairs this browser. They do not pairs nothing.',
    ),
  ];

  /// Joining: type the code, then compare the digits.
  List<Widget> _typing(Paper p) {
    final Joining? joining = _joining;
    if (joining != null) {
      return <Widget>[
        Text(
          '${_opened(theKind(joining.kind))} at ${joining.host} is showing '
          'six digits.',
          style: PaperType.body.copyWith(color: p.ink),
        ),
        const SizedBox(height: PaperSpace.s3),
        Text(joining.digits, style: _readout(p)),
        const SizedBox(height: PaperSpace.s2),
        Text(
          'They have to be these, character for character. If they are not, '
          'something else answered.',
          style: PaperType.small.copyWith(color: p.inkSoft),
        ),
        if (joining.isApp) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(joinedForGood, style: PaperType.body.copyWith(color: p.ink)),
        ],
        _buttons(<Widget>[
          InkButton(label: 'They match', onTap: () => _theyMatch(joining)),
          QuietButton(label: 'They do not', onTap: _rest),
        ]),
        _faint(
          p,
          joining.isApp
              ? 'They match joins the two records, then catches up. They do '
                    'not pairs nothing.'
              : 'They match pairs, then catches up. They do not pairs '
                    'nothing.',
        ),
      ];
    }
    return <Widget>[
      PaperField(
        controller: _code,
        hint: 'Its code, like 7K2M-9QXD',
        action: TextInputAction.go,
        capitalization: TextCapitalization.characters,
        onSubmitted: (_) => _find(),
      ),
      _buttons(<Widget>[
        InkButton(
          label: _finding ? 'Finding it…' : 'Find it',
          onTap: _finding ? null : _find,
        ),
        QuietButton(label: 'Not now', onTap: _rest),
      ]),
      _faint(p, 'Nothing is paired until you say the digits match.'),
    ];
  }

  /// One paired device: what it is, when it was last reached, and what can be
  /// done with it.
  List<Widget> _peer(Paper p, Peer peer) {
    final bool reaching = _caller?.reaching(peer.public) ?? false;
    final String? news = _news[peer.public];
    // A new code is the answer when there is no address, or when the last
    // try may not have reached this device at all - nothing answered, or
    // what answered did not know it (see Peer.unreachable) - and not for an
    // older build, a full disk or a busy device.
    final bool lost = peer.isApp && (!peer.addressed || peer.unreachable);
    return <Widget>[
      PaperRow(title: peer.name, sub: _about(peer, news), subLines: 6),
      if (peer.isApp && peer.addressed)
        PaperRow(
          title: reaching ? 'Catching up…' : 'Catch up',
          sub: 'Bring both up to date now',
          onTap: reaching ? null : (BuildContext _) => _catchUp(peer),
        ),
      if (lost && _readdressing != peer.public)
        PaperRow(
          title: peer.addressed ? 'Type its new code' : 'Type its code',
          sub:
              'Tap Show my code on ${theKind(peer.kind)}. Nothing is paired '
              'again',
          subLines: 2,
          onTap: reaching
              ? null
              : (BuildContext _) => setState(() => _readdressing = peer.public),
        ),
      PaperRow(
        title: 'Forget it',
        sub: 'Its key goes. What it brought stays here',
        subLines: 2,
        onTap: (BuildContext _) => _forget(peer),
      ),
      if (_readdressing == peer.public) ...<Widget>[
        const SizedBox(height: PaperSpace.s3),
        PaperField(
          controller: _newCode,
          hint: 'Its code, like 7K2M-9QXD',
          action: TextInputAction.go,
          capitalization: TextCapitalization.characters,
          autofocus: true,
          onSubmitted: (_) => _reachAt(peer),
        ),
        _buttons(<Widget>[
          InkButton(label: 'Reach it', onTap: () => _reachAt(peer)),
        ]),
        _faint(p, 'At the new address, with the same key.'),
      ],
      const SizedBox(height: PaperSpace.s4),
    ];
  }

  /// The subline under a device: its kind, when it was last reached, why the
  /// last try did not finish - or how it went, just now - and what is held
  /// back for an update.
  String _about(Peer peer, String? news) {
    final DateTime now = DateTime.now();
    final DateTime? reached = peer.reachedAt;
    final String when = reached == null
        ? (peer.isApp ? 'Not caught up yet' : 'Not reached yet')
        : 'Last caught up ${_reachedSaid(reached, now)}';
    final String how = peer.isApp
        ? ''
        : ' · It catches up on its own while Saekhi is open here';
    final String? last = (news != null && news.isNotEmpty) ? news : peer.why;
    // A catch-up just now says what is held back itself; said once.
    final String? held = peer.waiting == last ? null : peer.waiting;
    return <String>[
      '${kindName(peer.kind)} · $when$how',
      ?last,
      ?held,
    ].join('\n');
  }
}

/// What a device calls itself, when that says more than its kind.
String _calls(String? name, String? kind) =>
    name == null || name == kindName(kind ?? browserKind)
    ? ''
    : ' - it calls itself $name';

/// [said] with a capital, as the first words of a sentence.
String _opened(String said) =>
    said.isEmpty ? said : said[0].toUpperCase() + said.substring(1);

/// When a device was last reached: `today at 3 pm`, `yesterday at 9 am`, or
/// the date.
String _reachedSaid(DateTime at, DateTime now) {
  final String said = daySaid(at, now);
  return said.startsWith('today') || said.startsWith('yesterday')
      ? said
      : dayNamed(at, now);
}
