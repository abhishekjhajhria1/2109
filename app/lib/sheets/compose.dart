/// What Today shows, chosen by the reader (ADR-0081).
///
/// One row per band that has arrived, each a tap to keep or drop. **Nothing
/// here is a list of what you cannot have**: a band whose feature has not
/// arrived is not a row at all, because the core has already left it out of
/// `offerable` (ADR-0100 §5). So this sheet grows by itself as the ladder does,
/// and there is no branch on this side deciding what anybody deserves to see.
///
/// ## Three things are not offered, and the sheet says so
///
/// The sky and the census, the one display sentence, and the capture key. They
/// are the screen's spine: a reader who could hide the lead would have an app
/// that never says the thing it exists to say, and one who could hide the key
/// would have an app with no door. That is stated in a line rather than drawn
/// as three switches that refuse to move, because a disabled control is a
/// worse answer than no control.
///
/// ## Every tap writes the whole composition
///
/// `TodayComposed` carries the full wanted list, so a later op supersedes an
/// earlier one entirely. There is no Save to forget and no half-made choice to
/// leave behind - the same rule every sheet in this app follows.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';

/// Opens the composer.
void showCompose(BuildContext context) {
  showSheet(context, (BuildContext c) => const ComposeSheet());
}

/// What each band is called on this screen, and what it is for.
///
/// **Worded here rather than in the core**, deliberately and unlike almost
/// everything else in this app. The core's band names are a vocabulary two
/// boundaries parse; these are sentences a person reads, and the browser will
/// want different ones for the same bands when it grows a Today of its own.
const Map<String, (String, String)> _said = <String, (String, String)>{
  'noticed': ('What I noticed', 'Why today looks the way it does'),
  'missing': (
    'What is underneath',
    'The foundations under something you keep missing',
  ),
  'fading': (
    'What is fading',
    'What you would lose first, with a date to lose it by',
  ),
  'day': ('Your day', 'The rest of today, planned around how you live it'),
  'asked': ('Asked for later', 'Things you said to bring back'),
  'waiting': ('Waiting to be read', 'What you saved and have not opened'),
  'notes': ('Your notes', 'Pinned first, then what you wrote last'),
  'next': ('What is next', 'The concepts your path opens onto'),
  'curiosity': ('How things work', 'The half nobody assigned'),
};

/// The chooser.
class ComposeSheet extends StatelessWidget {
  const ComposeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView view = CoreHost.of(context);
    final CompositionView composition = view.composition;
    final List<BandChoice> rows = composition.offerable;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('What Today shows'),
        Text(
          // The spine, named once, in a sentence rather than as rows that
          // cannot be switched off.
          'The day, the one sentence at the top and the capture key are always '
          'here. Everything else is yours.',
          style: Typo.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        if (rows.isEmpty)
          // Day one, before anything has arrived. Not an error and not an
          // empty state to apologise for - there is genuinely nothing to
          // choose between yet.
          Text(
            'Nothing to choose yet. Bands appear here as they arrive.',
            style: Typo.sub.copyWith(color: p.inkSoft),
          )
        else
          Ledger(
            children: <Widget>[
              for (final BandChoice row in rows)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: _said[row.band]?.$1 ?? row.band,
                  subtitle: _said[row.band]?.$2,
                  subtitleLines: 2,
                  trailing: _Mark(on: row.wanted),
                  onTap: () => _toggle(context, composition, row.band),
                ),
            ],
          ),
        if (!composition.isDefault) ...<Widget>[
          const SizedBox(height: 16),
          Ledger(
            children: <Widget>[
              AppRow(
                flat: true,
                chevron: false,
                title: 'Put it back as it was',
                subtitle: 'The order this app was designed around',
                onTap: () => _write(context, _defaultOrder(rows)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Keeps or drops one band, and writes the whole composition.
  ///
  /// **Order is preserved**, not rebuilt: a band switched off and on again
  /// returns to where the default put it rather than to the end, because the
  /// reader did not ask to reorder anything. `offerable` is always in the one
  /// fixed order, so filtering it is what does that.
  void _toggle(BuildContext context, CompositionView composition, String band) {
    final Set<String> wanted = <String>{
      for (final BandChoice row in composition.offerable)
        if (row.wanted) row.band,
    };

    if (!wanted.remove(band)) wanted.add(band);

    // Bands the reader wants that have not arrived are **kept**. They are not
    // in `offerable`, so rebuilding from it alone would silently drop a choice
    // made before a feature arrived - and the reader would never know.
    final List<String> held = <String>[
      for (final String band in composition.bands)
        if (!composition.offerable.any((BandChoice row) => row.band == band))
          band,
    ];

    _write(context, <String>[
      for (final BandChoice row in composition.offerable)
        if (wanted.contains(row.band)) row.band,
      ...held,
    ]);
  }

  /// Everything currently offerable, in the order the core lists it.
  List<String> _defaultOrder(List<BandChoice> rows) => <String>[
    for (final BandChoice row in rows) row.band,
  ];

  void _write(BuildContext context, List<String> bands) {
    CoreHost.actOn(
      context,
    ).act((Brain brain) => brain.composeToday(bands, DateTime.now()));
  }
}

/// On or off, drawn rather than typed.
///
/// A filled dot for kept, a hollow ring for dropped, on the same 24 grid as
/// every other mark. Announced by the row's own semantics rather than by a
/// glyph nobody can hear.
class _Mark extends StatelessWidget {
  const _Mark({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      label: on ? 'Showing. Tap to hide.' : 'Hidden. Tap to show.',
      child: SizedBox(
        width: 22,
        height: 22,
        child: CustomPaint(
          painter: _MarkPainter(on: on, palette: p),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.on, required this.palette});

  final bool on;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height / 2);
    final double r = size.shortestSide / 2 - 2;

    if (on) {
      canvas.drawCircle(centre, r, Paint()..color = palette.ink);
    } else {
      canvas.drawCircle(
        centre,
        r,
        Paint()
          ..color = palette.inkFaint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.on != on || old.palette != palette;
}
