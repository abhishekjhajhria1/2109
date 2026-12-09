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
  'lib/sheets/skill_form.dart': <String>{
    'Count as practice',
    'Add a skill',
    'Change the plan',
    '… is off your skills - its hours stay in your history',
    'Add the skill',
    'Stop tracking it',
    'What you practise',
    'Days a week',
  },
  // The forms (ADR-0198 §7): their lines as they stood when they moved to
  // the form template, frozen, with the rows and lists still to move in
  // the same file. The list may only shrink.
  'lib/sheets/money.dart': <String>{
    'A weekly budget',
    'Nothing logged yet.',
    'Over the budget',
    '… percent of the budget',
    'Set a weekly budget',
    'Change the budget',
    'Where it went',
    'Only what you log is counted. Nothing is read from messages, '
        'notifications or your bank. You can also say it in Ask: "spent 120 on '
        'lunch".',
    'Take back … on …',
    'Type an amount, like 120 or 45.50',
    'Read from the words',
    'Type a weekly amount, like 2000',
    'Budget set for each week',
    'Weeks run Monday to Sunday. Saekhi says what is left and what a day '
        'can hold to stay inside it - nothing more.',
    'Set the budget',
    'How much a week',
  },
  'lib/sheets/goals.dart': <String>{
    'Set a goal',
    'Change the goal',
    'Set how much a week - practice, the gym, study days, or anything of '
        'your own - and each week is counted for you, with the size checked '
        'against your real weeks.',
    'Counted toward this week',
    'New size from next week',
    'Done for the week',
    '… percent of this week',
    'Use … a week',
    '+  Set a goal',
    '… stopped - what you did stays in your history',
    '… set - counted each week',
    'Each Sunday the size is checked against what you really did, and a '
        'better one is offered if it fits. Nothing breaks if a week is quiet.',
    'Set the goal',
    'Stop this goal',
    'e.g. Read 20 pages',
    'No skill yet. Add one on Path, and its practice counts here.',
  },
  'lib/sheets/health.dart': <String>{
    'Food and water',
    'Nothing logged yet today.',
    'A glass of water, a meal - one tap each',
    'Glass of water today',
    'Glasses of water today',
    'A glass of water logged',
    'Take one back',
    'Glasses a day, if you want a goal',
    '… glasses a day',
    'Only what you log is kept, on this phone. Saekhi sets no goal of its '
        'own. You can also say it in Ask: "had 2 glasses of water", "skipped '
        'breakfast".',
  },
  'lib/sheets/words.dart': <String>{
    'Words to listen for',
    'Found in what you record and keep — whole words, any case. Commas '
        'between them; a short phrase is one.',
    'Keep these words',
    'exam, assignment, due date',
    'Where they are',
    'None of them is in anything you have kept yet.',
  },
  'lib/sheets/card.dart': <String>{
    'A card of your own',
    'Kept · write another, or close',
    '… kept · write another, or close',
    'It joins your reviews, ahead of anything new from the syllabus.',
    'Keep this card',
    'What you want to be able to say back',
    'Asking your AI…',
    'Draft some with your AI',
    'Drafts · tap one to edit it',
    'Written by your AI, not by the syllabus. Nothing is kept until you '
        'keep it.',
    'Your own topic',
    'Named in this note',
    'A topic of your own',
    'For something no syllabus here holds',
    'What to call it',
    'e.g. Organic reactions',
    'Needs a key of your own · one tap to add it',
    'Up to four, from this note · one call on your key',
    'Up to four, from the syllabus · one call on your key',
  },
  'lib/sheets/assistant.dart': <String>{
    'Your own AI',
    'The core is not open yet.',
    'Until this app has a model of its own, it asks yours. The key stays '
        'on this phone — the app only adds it to the call.',
    'Saekhi’s own AI, free while we test: up to 30 answers a day. A short '
        'brief goes out, never your notes, and nothing you ask is kept.',
    'Get a key at …',
    'Paste the key',
    'Saekhi’s own AI',
    'Free while we test, up to 30 answers a day',
    'A short brief goes out for each answer, never your notes. Saekhi '
        'keeps nothing you ask, only a count of answers per day.',
    'The key is held in this phone’s keystore, and never in your log.',
    'The key is held in a file on this device, and never in your log. '
        'Nothing here can encrypt it.',
    'Use another AI',
    'Replace the key',
    'A key of your own instead',
    'Or choose somewhere else to ask',
    'Turn Horizon off',
    'And forget what it answered on this phone',
    'The key and everything it answered',
    'Paste a key first.',
  },
  // The lists (ADR-0198 §7), frozen as they moved to the list template.
  // Each list may only shrink.
  'lib/sheets/roadmaps.dart': <String>{
    'Adding one is an overlay, not a restart. Anything the two share '
        'is already done.',
  },
  'lib/sheets/page.dart': <String>{
    'Open the page',
    'In your browser',
    'Count as practice',
    'Time towards one of your skills',
    'Remind me later',
    'Choose when it comes back to you',
    'About the same thing',
    'No browser answered. The page is still kept here.',
  },
  'lib/sheets/found_date.dart': <String>{
    'From your notes',
    'A reminder is set for …. It is on your list of things to do.',
    'Add to calendar',
    'Your calendar opens with it filled in',
    'Open in Maps',
    'Open the note',
    'Not a date, or not one to be offered',
    'Read from your note on this phone. Nothing was sent anywhere to '
        'find it.',
    'No calendar app answered. The date is still in your note.',
    'No map app answered.',
  },
  'lib/sheets/capture.dart': <String>{
    'Put something in',
    'It stays on this phone, in your own log, and nothing is kept '
        'until you say so.',
    'Hold and talk · read it back before it is kept',
    'Record the room',
    'A blank page',
    'From your photos',
    'Choose up to ten · only their words are kept',
    'Scan a page',
    'A book, a handout, a whiteboard · its words, read here',
    'Notes, a past paper, a guide · its words, read here',
    'With a date or without · planned into your day',
    'This phone has no scanner. Choose From your photos instead.',
    'A lecture or a conversation · read on this phone',
    'A lecture or a conversation · needs a one-off download first',
    'A lecture or a conversation',
  },
  'lib/sheets/tasks.dart': <String>{
    'Added to To do',
    'Anything you mean to do, with a date or without. The ones with a '
        'date are planned into your day.',
    'Ring reminders on time',
    'Without this, Android may ring one up to ten minutes late',
    'What needs doing',
    '… · from what you typed',
    'No date yet',
    'In your notes · …',
    'Every line in your notes that says to do it',
    'Still to do',
    'This is no longer in To do.',
    'Off today’s plan, kept under done',
    'Not done after all',
    'Back in To do',
    'Plan it for …',
    'Open the note',
    'Where the line came from',
    'Take it off To do',
    'Not doing it. Nothing is counted against you.',
    'Off To do',
  },
  // Needs you and its cards, one list on the list template (ADR-0198 §7).
  'lib/screens/needs_you.dart': <String>{
    'While you were busy',
    'Ready for your go-ahead',
    "What's in the way",
    'What you watch',
    'What can wait',
    'Nothing waits on you. Anything new will be here.',
    'Back to this · …',
    'A brief each morning, a look back each evening',
    '… says nothing until you choose when',
    'A quiet look back at your week',
    'Each …: what you kept, did and practised, by name. Tap to turn it on',
    'It stays in Settings if you want it later',
    'Look back at your week',
    'Look back at today',
    'The last five went unopened. Start it again in Settings',
    'Look back at your week is on.',
  },
  'lib/screens/while_busy.dart': <String>{
    'On Today, to get back to',
    'Copied - paste it to … in …',
    'Added to To do',
    "Told you'd reply later.",
    'Add to To do',
  },
  'lib/screens/ready.dart': <String>{
    'Added to To do.',
    'Your hours are kept. Change them in Settings.',
  },
  'lib/screens/today_life.dart': <String>{'“…” has moved … times.'},
  'lib/screens/watching.dart': <String>{},
  'lib/screens/can_wait.dart': <String>{
    'Back today at …',
    'Moved out of today so the rest fits. Nothing due today is here.',
    'Bring … back to today',
  },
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
