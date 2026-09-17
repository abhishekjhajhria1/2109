/// The browser on the same network (ADR-0069).
///
/// Three things, in the order a reader meets them: the code a browser types,
/// the six digits to compare when one asks, and what is already paired.
///
/// **Pairing is answered only while this sheet is open.** A browser saying
/// hello needs somebody looking at the phone, because the digits are the entire
/// defence: they match only when nobody sat in the middle. Closing the sheet
/// forgets anything half-done.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/link.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';

/// Opens it.
void showBrowser(BuildContext context) {
  showSheet(context, (BuildContext c) => const BrowserSheet());
}

/// The code, the digits, and the browsers this phone trusts.
class BrowserSheet extends StatefulWidget {
  const BrowserSheet({super.key});

  @override
  State<BrowserSheet> createState() => _BrowserSheetState();
}

class _BrowserSheetState extends State<BrowserSheet> {
  LinkListener? _link;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_link != null) return;
    final LinkListener? link = CoreHost.maybeActOn(context)?.link;
    if (link == null) return;
    _link = link;
    link.pairing = true;
    // Ordinarily already listening; this covers the case where the app came up
    // without a network and has one now.
    unawaited(link.start());
  }

  @override
  void dispose() {
    _link?.pairing = false;
    _link?.refuse();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // Read through the inherited view as well, so an exchange or a browser
    // asking to pair rebuilds this sheet.
    CoreHost.of(context);
    final LinkListener? link = _link ?? CoreHost.maybeActOn(context)?.link;
    final LinkState state =
        link?.state ?? const LinkState(fault: 'The core is not open yet.');
    final List<PairedBrowser> paired =
        link?.keeper.paired ?? const <PairedBrowser>[];

    final String? fault = state.fault;
    final String? digits = state.digits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Your browser'),
        if (fault != null)
          Text(fault, style: Typo.body.copyWith(color: p.inkSoft))
        else if (digits != null)
          ..._asking(p, link, state, digits)
        else
          ..._code(p, state),
        if (paired.isNotEmpty) ...<Widget>[
          const SizedBox(height: 28),
          const SectionLabel('Paired'),
          Ledger(
            children: <Widget>[
              for (final PairedBrowser browser in paired)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: browser.name,
                  subtitle: 'Tap to forget it. You can pair again any time.',
                  onTap: () {
                    link?.keeper.forget(browser.public);
                    setState(() {});
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// A browser is waiting, and only a person can finish this.
  List<Widget> _asking(
    Palette p,
    LinkListener? link,
    LinkState state,
    String digits,
  ) => <Widget>[
    Text(
      '${state.asking ?? 'A browser'} is asking.',
      style: Typo.body.copyWith(color: p.ink),
    ),
    const SizedBox(height: 12),
    Text(
      digits,
      style: Typo.readout.copyWith(color: p.ink, letterSpacing: 5),
    ),
    const SizedBox(height: 8),
    Text(
      'The browser is showing six digits too. They have to be these, character '
      'for character. If they are not, something else answered.',
      style: Typo.caption.copyWith(color: p.inkSoft),
    ),
    const SizedBox(height: 16),
    Ledger(
      children: <Widget>[
        AppRow(
          flat: true,
          chevron: false,
          title: 'They match',
          subtitle: 'Pair this browser',
          onTap: () {
            link?.confirm();
            setState(() {});
          },
        ),
        AppRow(
          flat: true,
          chevron: false,
          title: 'They do not',
          subtitle: 'Nothing is paired',
          onTap: () {
            link?.refuse();
            setState(() {});
          },
        ),
      ],
    ),
  ];

  /// Nothing is asking: show where this phone is.
  List<Widget> _code(Palette p, LinkState state) => <Widget>[
    Text(
      state.code ?? '',
      style: Typo.readout.copyWith(color: p.ink, letterSpacing: 5),
    ),
    const SizedBox(height: 8),
    Text(
      'In the browser, open Constellation, then Tune this, then Your phone, and '
      'type this code. This phone is at ${state.host ?? ''}.',
      style: Typo.caption.copyWith(color: p.inkSoft),
    ),
    const SizedBox(height: 6),
    Text(
      'The code is an address, not a secret — it is worth nothing to anybody '
      'who is not already on this network. Nothing is accepted from a browser '
      'until six digits match on both screens.',
      style: Typo.caption.copyWith(color: p.inkFaint),
    ),
  ];
}
