/// What the reader said they would do (ADR-0116), on the phone.
///
/// Every answer below is a **literal answer from the real core**, printed by
/// `cargo run -p brain-wire --example said_to_do` and pasted. The reading -
/// the title, the time, which lines of a note count - is the core's and is
/// proved in `crates/core/src/intentions.rs` and
/// `crates/wire/tests/said_to_do.rs`; this holds the phone to the field names
/// and to saying, before the tap, what the tap will do.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/tasks.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// Monday 19 October 2026, ten in the morning in India - when the answers
/// below were read.
final DateTime _monday = DateTime.fromMillisecondsSinceEpoch(1792384200000);

/// `brain_intention_read "remind me to call Mum tomorrow at 6 pm"`.
const String _callMum =
    '{"title":"Call Mum","said":"tomorrow at 6 pm","due_ms":null,"planned_ms'
    '":1792499400000,"all_day":false,"deadline":false,"marked":true}';

/// `brain_intention_read "submit the form by Friday"`.
const String _form =
    '{"title":"Submit the form","said":"Friday","due_ms":1792780140000,"plann'
    'ed_ms":1792726200000,"all_day":true,"deadline":true,"marked":false}';

/// `brain_note_intentions "" ` - what the task list offers.
const String _offered =
    '{"intentions":[{"note":"note-1","note_title":"Lecture 4","block":"b-0","'
    'line":"Remember to email Prof. Rao by Friday","boxed":false,"task":null,'
    '"title":"Email Prof. Rao","said":"Friday","due_ms":1792780140000,"planne'
    'd_ms":1792726200000,"all_day":true,"deadline":true,"marked":true}],"tota'
    'l":1}';

/// `brain_note_intentions note-1` - one offered, one already on the list.
const String _inTheNote =
    '{"intentions":[{"note":"note-1","note_title":"Lecture 4","block":"b-0","'
    'line":"Remember to email Prof. Rao by Friday","boxed":false,"task":null,'
    '"title":"Email Prof. Rao","said":"Friday","due_ms":1792780140000,"planne'
    'd_ms":1792726200000,"all_day":true,"deadline":true,"marked":true},{"note'
    '":"note-1","note_title":"Lecture 4","block":"b-2","line":"need to renew '
    'the library card","boxed":false,"task":"task-1","title":"Renew the libra'
    'ry card","said":null,"due_ms":null,"planned_ms":null,"all_day":false,"de'
    'adline":false,"marked":true}],"total":2}';

void main() {
  setUpAll(loadShippedFonts);

  test('what was said is read by the names the core sends', () {
    final IntentionRead call = IntentionRead.parse(_callMum)!;
    expect(call.title, 'Call Mum');
    expect(call.said, 'tomorrow at 6 pm');
    expect(call.due, isNull, reason: 'a time to do it is not a deadline');
    expect(
      call.planned,
      _monday.add(const Duration(hours: 32)),
      reason: 'six tomorrow evening',
    );
    expect(call.marked, isTrue);
    expect(call.timed, isTrue);

    final IntentionRead form = IntentionRead.parse(_form)!;
    expect(form.deadline, isTrue);
    expect(form.allDay, isTrue);
    expect(form.marked, isFalse);

    expect(IntentionRead.parse('null'), isNull, reason: 'when, and not what');
  });

  test('a note\'s lines carry where they stand with the list', () {
    final NoteIntentions found = NoteIntentions.parse(_inTheNote);
    expect(found.total, 2);
    expect(found.intentions.first.task, isNull);
    expect(
      found.intentions.first.line,
      'Remember to email Prof. Rao by Friday',
    );
    expect(found.intentions.first.read.title, 'Email Prof. Rao');
    expect(found.intentions.last.task, 'task-1');
    expect(found.intentions.last.read.timed, isFalse);
  });

  test('when it reminds and when it is due, in the reader\'s words', () {
    expect(
      intentionSaid(IntentionRead.parse(_callMum)!, _monday),
      startsWith('Reminds you tomorrow at'),
    );
    final String form = intentionSaid(IntentionRead.parse(_form)!, _monday);
    expect(form, contains('Reminds you Friday at'));
    expect(form, endsWith('Due Friday'), reason: 'no last minute named');
  });

  testWidgets('the line says what it read before the tap adds it', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      TasksSheet(
        now: _monday,
        read: (String text) =>
            text.trim().isEmpty ? null : IntentionRead.parse(_callMum),
        found: () => NoteIntentions.parse(_offered),
      ),
    );
    expect(find.text('Add it'), findsOneWidget);
    expect(find.text('No date yet'), findsOneWidget);

    await tester.enterText(
      find.byType(EditableText),
      'remind me to call Mum tomorrow at 6 pm',
    );
    await tester.pump();
    expect(find.text('Add “Call Mum”'), findsOneWidget);
    expect(find.textContaining('Reminds you tomorrow at'), findsOneWidget);
    expect(find.textContaining('from what you typed'), findsOneWidget);
  });

  testWidgets('a chip the reader picks wins over what was read', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      TasksSheet(
        now: _monday,
        read: (String _) => IntentionRead.parse(_callMum),
        found: () => NoteIntentions.none,
      ),
    );
    await tester.enterText(find.byType(EditableText), 'call Mum tomorrow 6 pm');
    await tester.pump();
    await tester.tap(find.text('Tomorrow').first);
    await tester.pump();
    expect(find.textContaining('from what you typed'), findsNothing);
    expect(find.textContaining('Due '), findsOneWidget);
  });

  testWidgets('the notes\' lines are offered under the line, one tap each', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      TasksSheet(
        now: _monday,
        read: (String _) => null,
        found: () => NoteIntentions.parse(_offered),
      ),
    );
    expect(find.text('In your notes · 1'), findsOneWidget);
    expect(find.text('Email Prof. Rao'), findsOneWidget);
    expect(find.textContaining('From Lecture 4'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
  });

  testWidgets('with nothing in the notes there is no heading over nothing', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      TasksSheet(
        now: _monday,
        read: (String _) => null,
        found: () => NoteIntentions.none,
      ),
    );
    expect(find.textContaining('IN YOUR NOTES'), findsNothing);
  });
}

Future<void> _mount(WidgetTester tester, Widget sheet) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SettingsHost(
        child: Chrome(
          palette: Palette.dark,
          child: ShellScope(
            go: (Dest _) {},
            pushSheet: (WidgetBuilder _) {},
            dismissTop: () => false,
            claimBack: (bool Function() _) {},
            releaseBack: (bool Function() _) {},
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: sheet,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
