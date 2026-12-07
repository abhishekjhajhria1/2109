/// **The redo's screens say only the core's sentences** (ADR-0191, rule 3).
///
/// Every sentence a reader meets on the new Today, the week, the + Ask
/// sheet and the item sheet is the core's: the day's sentence, its free
/// lines, every why, every reading. What Dart may hold is the interface - a
/// button's word, a section's name, a screen reader's template - and a
/// short list of fixed lines the drawing gave.
///
/// This scans the source for string literals of three words or more and
/// holds them to that list, so a sentence built in Dart fails here instead
/// of reaching a phone. A line that truly belongs to the interface is added
/// to [_interface] in the same change, where a reviewer sees it.
///
/// **The sheets moved to the templates in M3 (ADR-0198 §7) are different:**
/// they still build sentences in Dart, so each joins with the lines it had
/// when it moved, frozen. Its list may only shrink, as the core takes the
/// sentences over.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The new look's files, and the lines of three words or more each may say.
/// `…` stands for an interpolation.
const Map<String, Set<String>> _interface = <String, Set<String>>{
  'lib/screens/your_day.dart': <String>{
    // A class that has ended and not been marked, as drawn.
    'Did you go?',
    // Needs you, empty.
    'Nothing waits on you. Anything new will be here.',
    // Needs you's kinds, as `needsYou()` names them: matched to choose a
    // picture, not said by this screen.
    'What can wait',
    'While you were busy',
    "What's in the way",
    // The Day | Week control, for a screen reader.
    'Showing the day',
    'Showing the week',
    // The tick, for a screen reader.
    '…, mark as attended',
    '…, mark as done',
    // The fold, for a screen reader.
    'Earlier: …. Show them',
  },
  // Edit Today (ADR-0195): the setups, the sections and every line under
  // them are the core's; these are the sheet's own few.
  'lib/sheets/edit_today.dart': <String>{
    'Back to the setup',
    'Not on Today',
    'After the day, in this order. Tap Tile or Row to change how one '
        'looks. The day itself and Needs you always stay.',
    'Nothing after the day. Tick a section below to add it.',
    // What a tap does, for a screen reader.
    'take it off Today',
    'add it to Today',
    // The Tile or Row word (ADR-0195 §6), for a screen reader: the
    // section's name, then its look, then what a tap turns it into.
    '… shows as a tile',
    '… shows as rows',
    'show it as rows',
    'show it as a tile',
  },
  // Today's tiles (ADR-0195 §6): every word on a tile is the core's.
  'lib/screens/day_tiles.dart': <String>{},
  'lib/screens/your_week.dart': <String>{},
  'lib/sheets/block.dart': <String>{'I was there', 'Open To do'},
  // A deadline's sheet (feat-deadlines): every line on it is the core's.
  'lib/sheets/due.dart': <String>{},
  // Someone to get back to (ADR-0194): every line on it is the core's.
  'lib/sheets/get_back.dart': <String>{},
  'lib/sheets/plus.dart': <String>{
    'Add anything or ask',
    'Or bring something in',
    'Nothing changes until you tap.',
    'Answered on this phone.',
    'A glass of water logged',
    // The one example under the field, as drawn.
    'Remind me to email Prof. Mehta at 6',
    'This phone has no scanner. Choose Photo instead.',
    // A row of Settings in Go to, read out with its room (ADR-0197).
    'Go to …, in …',
  },
  'lib/shell/bar.dart': <String>{'Ask, or add anything'},
  // The work-hours sheet (ADR-0192), as drawn and approved on 6 Dec 2026:
  // the week's line on its Settings row is the core's.
  'lib/sheets/work_hours.dart': <String>{
    'Ends, next day',
    'A second shift',
    'Add a second shift',
    'No fixed hours',
    'A shift runs up to 16 hours.',
  },
  'lib/shell/grow.dart': <String>{},
  'lib/design/paper/say.dart': <String>{},
  'lib/design/paper/kit.dart': <String>{},
  'lib/design/paper/sheets.dart': <String>{},
  // The pickers (ADR-0198 §7): their lines as they stood when they moved to
  // the picker template, frozen. The list may only shrink.
  'lib/sheets/come_back.dart': <String>{
    'Come back to this',
    'It goes into your day at that time, and the phone tells you when it '
        'comes.',
  },
  'lib/sheets/exam_day.dart': <String>{
    'When do you sit …?',
    'It is only used to say what will have faded by then. Nothing counts '
        'down.',
  },
  'lib/sheets/remind.dart': <String>{
    'What happens to it',
    'What is this about?',
    'Done with it',
    'Archive it. Done with is a real answer.',
    'Stop asking about it',
  },
  'lib/sheets/in_the_way.dart': <String>{
    "What's in the way?",
    'It feels too big',
    "I'm too tired",
    "I don't know where to start",
    '“…” has moved … times. No judgement: the fix depends on why.',
    'Got it. The plan changes to fit.',
  },
  'lib/sheets/skill_form.dart': <String>{'Count as practice'},
};

/// The string literals in [src], adjacent ones joined as Dart joins them,
/// each interpolation written as `…`. Comments are skipped; strings inside
/// an interpolation are not returned.
List<String> _literals(String src) {
  final List<String> out = <String>[];
  int i = 0;

  // Reads a string opened at [i] (the quote), returns its text and moves
  // [i] past the closing quote.
  String readString() {
    final bool raw = i > 0 && src[i - 1] == 'r';
    final String q = src[i];
    final StringBuffer b = StringBuffer();
    i++;
    while (i < src.length && src[i] != q) {
      final String c = src[i];
      if (c == r'\' && !raw) {
        b.write(src[i + 1]);
        i += 2;
      } else if (c == r'$' && !raw && src[i + 1] == '{') {
        // Skip a balanced interpolation, strings inside it included.
        i += 2;
        int depth = 1;
        while (i < src.length && depth > 0) {
          final String d = src[i];
          if (d == "'" || d == '"') {
            readString();
            continue;
          }
          if (d == '{') depth++;
          if (d == '}') depth--;
          i++;
        }
        b.write('…');
      } else if (c == r'$' &&
          !raw &&
          RegExp(r'[A-Za-z_]').hasMatch(src[i + 1])) {
        i++;
        while (i < src.length && RegExp(r'[A-Za-z0-9_]').hasMatch(src[i])) {
          i++;
        }
        b.write('…');
      } else {
        b.write(c);
        i++;
      }
    }
    i++;
    return b.toString();
  }

  while (i < src.length) {
    final String c = src[i];
    if (c == '/' && i + 1 < src.length && src[i + 1] == '/') {
      while (i < src.length && src[i] != '\n') {
        i++;
      }
    } else if (c == '/' && i + 1 < src.length && src[i + 1] == '*') {
      i = src.indexOf('*/', i + 2);
      if (i < 0) break;
      i += 2;
    } else if (c == "'" || c == '"') {
      final StringBuffer joined = StringBuffer(readString());
      // Adjacent literals are one string.
      while (true) {
        int j = i;
        while (j < src.length && ' \n\t\r'.contains(src[j])) {
          j++;
        }
        if (j < src.length && (src[j] == "'" || src[j] == '"')) {
          i = j;
          joined.write(readString());
        } else {
          break;
        }
      }
      out.add(joined.toString());
    } else {
      i++;
    }
  }
  return out;
}

bool _sentenceLike(String s) =>
    s
        .split(RegExp(r'\s+'))
        .where((String w) => RegExp('[A-Za-z]').hasMatch(w))
        .length >=
    3;

void main() {
  test('the scanner finds a sentence, joins adjacent strings and skips '
      'comments', () {
    expect(
      _literals(
        "// 'Not this one at all.'\n"
        "f('One two ' 'three.', '\${a.join(', ')} and \$b too');",
      ),
      <String>['One two three.', '… and … too'],
    );
  });

  for (final MapEntry<String, Set<String>> file in _interface.entries) {
    test('${file.key} says only its interface lines', () {
      final String src = File(file.key).readAsStringSync();
      final Set<String> found = <String>{
        for (final String s in _literals(src))
          if (!s.startsWith('package:') &&
              !s.endsWith('.dart') &&
              _sentenceLike(s))
            s,
      };
      expect(
        found.difference(file.value),
        isEmpty,
        reason:
            'a sentence written in Dart: the core should say it, or it '
            'belongs in the interface list above',
      );
      expect(
        file.value.difference(found),
        isEmpty,
        reason: 'listed but no longer in the file: take it off the list',
      );
    });
  }
}
