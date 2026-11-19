/// One connector: what an AI app of the reader's choosing may read (ADR-0089).
///
/// The sheet answers three questions in order, because that is the order a
/// careful person asks them: *what would it see*, *what would it never see*,
/// and *how do I give it the address*. The switch is a row, not a toggle,
/// because turning one on does something visible - it makes an address - and
/// a toggle that also mints a secret would be a control hiding what it does.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';

/// Opens the sheet for [connector]: `day`, `studied` or `notes`.
void showConnector(BuildContext context, String connector) {
  showSheet(context, (BuildContext c) => ConnectorSheet(connector: connector));
}

/// What the reader calls each connector.
String connectorTitle(String connector) => switch (connector) {
  'studied' => 'What you studied',
  'day' => 'Your day',
  _ => 'Your notes',
};

/// What each connector lends, and what it never does.
(String, String) _connectorSays(String connector) => switch (connector) {
  'studied' => (
    'Lets an AI app you use — Claude, ChatGPT, Gemini and others — '
        'see the paths you follow, which concepts you hold and how '
        'well, and what is due, slipping and next.',
    'Never the course itself: no explanations and no cards. It knows '
        'the subject; this tells it where you are.',
  ),
  'day' => (
    'Lets an AI app you use — Claude, ChatGPT, Gemini and others — '
        'see your day as Saekhi plans it: what is left of today, the '
        'week ahead, and what is due.',
    'Never the name of anything in your calendar, only when you are '
        'busy, and never your exam date. Separate from the others — '
        'each can be on without the rest.',
  ),
  _ => (
    'Lets an AI app you use read the notes you wrote here, and '
        'what you saved by its title and address.',
    'Never the pages you saved, only where they are. Separate from '
        'what you studied — either can be on without the other.',
  ),
};

/// The sheet. Every optional field is a seam for a test or the camera; the
/// app passes none of them and reads the host instead.
class ConnectorSheet extends StatefulWidget {
  const ConnectorSheet({
    super.key,
    required this.connector,
    this.open,
    this.address,
    this.onConnect,
    this.onDisconnect,
  });

  /// `day`, `studied` or `notes`.
  final String connector;

  /// Whether the grant is on. Null reads the core.
  final bool? open;

  /// This phone's address for it. Null reads the keyring.
  final String? address;

  /// Turns it on, answering the address or null when the host was not
  /// reached. Null asks the host.
  final Future<String?> Function()? onConnect;

  /// Turns it off. Null asks the host.
  final Future<void> Function()? onDisconnect;

  @override
  State<ConnectorSheet> createState() => _ConnectorSheetState();
}

class _ConnectorSheetState extends State<ConnectorSheet> {
  bool _busy = false;
  bool _copied = false;
  bool _unreached = false;

  Future<void> _connect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _unreached = false;
    });
    final Future<String?> Function()? injected = widget.onConnect;
    final String? address = injected != null
        ? await injected()
        : await CoreHost.maybeActOn(context)?.connect(widget.connector);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _unreached = address == null;
    });
  }

  Future<void> _disconnect() async {
    if (_busy) return;
    setState(() => _busy = true);
    final Future<void> Function()? injected = widget.onDisconnect;
    if (injected != null) {
      await injected();
    } else {
      await CoreHost.maybeActOn(context)?.disconnect(widget.connector);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _copied = false;
    });
  }

  Future<void> _copy(String address) async {
    await Clipboard.setData(ClipboardData(text: address));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool open =
        widget.open ??
        CoreHost.maybeOf(context)?.connectors.open(widget.connector) ??
        false;
    final String? address =
        widget.address ??
        CoreHost.maybeActOn(context)?.lender?.address(widget.connector);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(connectorTitle(widget.connector)),
        Text(
          _connectorSays(widget.connector).$1,
          style: Typo.body.copyWith(color: p.ink),
        ),
        const SizedBox(height: 8),
        Text(
          _connectorSays(widget.connector).$2,
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 22),
        if (!open) ..._off(p) else ..._on(p, address),
      ],
    );
  }

  List<Widget> _off(Palette p) => <Widget>[
    Ledger(
      children: <Widget>[
        AppRow(
          flat: true,
          chevron: false,
          title: 'Turn on',
          subtitle: _busy
              ? 'Making the address'
              : 'Makes an address on this phone',
          onTap: _connect,
        ),
      ],
    ),
    if (_unreached) ...<Widget>[
      const SizedBox(height: 10),
      Text(
        'The server could not be reached, so nothing was turned on. Try again '
        'with a connection.',
        style: Typo.body.copyWith(color: p.inkSoft),
      ),
    ],
    const SizedBox(height: 12),
    Text(
      'While it is on, each time you open the app a copy goes to Saekhi\'s '
      'server, sealed so the server cannot read it. Only the address opens it, '
      'and the address exists only here and in your AI app.',
      style: Typo.caption.copyWith(color: p.inkFaint),
    ),
  ];

  List<Widget> _on(Palette p, String? address) {
    if (address == null) {
      return <Widget>[
        Text(
          'On, but this phone holds no address for it: it was turned on on '
          'another device, or this phone was restored.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Make an address here',
              subtitle: 'A new address, from this phone',
              onTap: _connect,
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Turn off',
              subtitle: 'Closes it in your log',
              onTap: _disconnect,
            ),
          ],
        ),
      ];
    }
    return <Widget>[
      const SectionLabel('Your address'),
      // An address is one unbroken word; at 200% on a small phone it has to
      // wrap anywhere rather than run off the sheet.
      Text(
        address,
        style: Typo.caption.copyWith(color: p.ink, height: 1.5),
        softWrap: true,
      ),
      const SizedBox(height: 14),
      Ledger(
        children: <Widget>[
          AppRow(
            flat: true,
            chevron: false,
            title: _copied ? 'Copied' : 'Copy the address',
            subtitle: 'Then paste it into your AI app',
            onTap: () => _copy(address),
          ),
          AppRow(
            flat: true,
            chevron: false,
            title: 'Turn off',
            subtitle: _busy
                ? 'Deleting the copy'
                : 'Deletes the copy. This address stops working',
            onTap: _disconnect,
          ),
        ],
      ),
      const SizedBox(height: 14),
      Text(
        'In Claude: Settings, then Connectors, then Add custom connector. Paste '
        'the address and save, then ask it about your studying. ChatGPT in '
        'developer mode, Gemini\'s command line and other apps that take a '
        'connector address work the same way.',
        style: Typo.body.copyWith(color: p.inkSoft),
      ),
      const SizedBox(height: 10),
      Text(
        'Anyone you give this address to can read it until you turn it off. '
        'Turning it off and on again makes a new one.',
        style: Typo.caption.copyWith(color: p.inkFaint),
      ),
    ];
  }
}
