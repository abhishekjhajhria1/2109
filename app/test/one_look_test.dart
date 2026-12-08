// One look, light and dark (dec-one-new-look, ADR-0205).
//
// The owner, 8 Dec 2026: "Please make sure theme is consistent and anything
// doesn't look broken and is easy to use". Since then the old look's tokens
// draw the paper's values (the bridge), and every screen and sheet still
// written against the old look is listed here by name. A file must keep
// using the old look to stay listed, so the list only shrinks: M7 of the
// simple-first plan is finished when it is empty and the old look is deleted.
//
// What counts as the old look: its palette and type (`Skin.of`, `Palette`,
// `Typo.`), its sheets and rooms (`showSheet`, `showRoom`), its rows
// (`AppRow`, `Ledger`), its glass (`Frost`, `GlassPaint`, `MovingLight`),
// a raw `Curves.` where the motion tokens have a curve, and a colour literal
// that is not transparent, outside the paper's own token file.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files that used the old look on 8 Dec 2026, when the bridge went in. Each
/// goes when its surface converts.
const Set<String> _legacy = <String>{
  'lib/design/atmosphere.dart',
  'lib/design/chrome.dart',
  'lib/design/diagram.dart',
  'lib/design/hue.dart',
  'lib/design/instrument.dart',
  'lib/design/kit.dart',
  'lib/design/lenses.dart',
  'lib/design/light.dart',
  'lib/design/paper/kit.dart',
  'lib/design/paper/pict.dart',
  'lib/design/paper/say.dart',
  'lib/design/scene.dart',
  'lib/design/skin.dart',
  'lib/design/sky.dart',
  'lib/design/tokens.dart',
  'lib/main.dart',
  'lib/screens/atlas.dart',
  'lib/screens/atlas_list.dart',
  'lib/screens/begin.dart',
  'lib/screens/chat.dart',
  'lib/screens/curious.dart',
  'lib/screens/day_tiles.dart',
  'lib/screens/desk.dart',
  'lib/screens/path.dart',
  'lib/screens/review.dart',
  'lib/screens/you.dart',
  'lib/sheets/ask.dart',
  'lib/sheets/caught.dart',
  'lib/sheets/concept.dart',
  'lib/sheets/connect.dart',
  'lib/sheets/devices.dart',
  'lib/sheets/document.dart',
  'lib/sheets/edit_today.dart',
  'lib/sheets/facts.dart',
  'lib/sheets/focus.dart',
  'lib/sheets/folder.dart',
  'lib/sheets/goals.dart',
  'lib/sheets/health.dart',
  'lib/sheets/kept.dart',
  'lib/sheets/letter.dart',
  'lib/sheets/life.dart',
  'lib/sheets/listen.dart',
  'lib/sheets/look_back.dart',
  'lib/sheets/note.dart',
  'lib/sheets/partner.dart',
  'lib/sheets/party.dart',
  'lib/sheets/plus.dart',
  'lib/sheets/practice.dart',
  'lib/sheets/quarterly.dart',
  'lib/sheets/settings.dart',
  'lib/sheets/share.dart',
  'lib/sheets/shelf_note.dart',
  'lib/sheets/shot.dart',
  'lib/sheets/speak.dart',
  'lib/sheets/ward.dart',
  'lib/sheets/week.dart',
  'lib/shell/prefs.dart',
  'lib/shell/room.dart',
  'lib/shell/sheet.dart',
  'lib/shell/shell.dart',
};

/// Never scanned, each for a reason that outlives the old look.
const Set<String> _exempt = <String>{
  // The paper's own tokens: the one place a colour is written down.
  'lib/design/paper/tokens.dart',
  // A QR code is black on white for every scanner, in either theme.
  'lib/design/qr.dart',
};

final RegExp _old = RegExp(
  <String>[
    r'\bSkin\.of\b',
    r'\bPalette\b',
    r'\bTypo\.',
    r'\bshowSheet\b',
    r'\bshowRoom\b',
    r'\bAppRow\b',
    r'\bLedger\b',
    r'\bFrost\b',
    r'\bGlassPaint\b',
    r'\bMovingLight\b',
    r'\bCurves\.',
    // A colour literal that is not transparent (alpha 00).
    r'\bColor\(0x(?!00)',
  ].join('|'),
);

/// Each file in `lib/` that uses the old look, with the first few uses.
/// Comments are not code: a line is read up to its `//`.
Map<String, List<String>> _oldLook() {
  final Map<String, List<String>> out = <String, List<String>>{};
  for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    final String path = f.path.replaceAll(r'\', '/');
    if (_exempt.contains(path)) continue;
    final List<String> lines = f.readAsLinesSync();
    for (int i = 0; i < lines.length; i++) {
      final String code = lines[i].split('//').first;
      for (final Match m in _old.allMatches(code)) {
        final List<String> uses = out[path] ??= <String>[];
        if (uses.length < 3) uses.add('${i + 1}: ${m.group(0)}');
      }
    }
  }
  return out;
}

void main() {
  test('no new file uses the old look, and the old ones only leave', () {
    final Map<String, List<String>> old = _oldLook();
    final Set<String> fresh = old.keys.toSet().difference(_legacy);
    expect(
      fresh,
      isEmpty,
      reason:
          'the old look in ${{for (final String f in fresh) f: old[f]}}; '
          'draw it with Paper.of, PaperType and the paper kit',
    );
    final Set<String> healed = _legacy.difference(old.keys.toSet());
    expect(
      healed,
      isEmpty,
      reason: 'these no longer use the old look; take them off the list',
    );
  });

  test('Today and its first steps are in the paper look', () {
    final Map<String, List<String>> old = _oldLook();
    for (final String path in <String>[
      'lib/screens/your_day.dart',
      'lib/screens/first_steps.dart',
    ]) {
      expect(old[path], isNull, reason: '$path: ${old[path]}');
    }
  });
}
