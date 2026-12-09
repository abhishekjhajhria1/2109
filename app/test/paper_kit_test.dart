/// The sheet templates' parts (ADR-0198), driven as a finger would: a row
/// that lets go when a scroll takes it, a field that takes a tap on any of
/// its lines, a one-of choice that steps and stacks at 200%, a form whose
/// *Save* stays above the keyboard and whose state goes with the sheet, and
/// a picker whose tap writes once and closes.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/feel.dart';
import 'package:constellation/design/paper/kit.dart';
import 'package:constellation/design/paper/sheets.dart';
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size _phone = Size(412, 915);
const MethodChannel _feel = MethodChannel('constellation/feel');

void main() {
  setUpAll(loadShippedFonts);

  late List<String> felt;
  setUp(() {
    felt = <String>[];
    Feel.on = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_feel, (MethodCall call) async {
          felt.add('${call.method}:${call.arguments}');
          return true;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_feel, null);
  });

  testWidgets('a row lights on touch-down and goes out when a scroll takes '
      'it', (WidgetTester tester) async {
    int opened = 0;
    await _bare(
      tester,
      ListView(
        children: <Widget>[
          for (int i = 0; i < 30; i++)
            PaperRow(title: 'Row $i', onTap: (_) => opened++),
        ],
      ),
    );
    final TestGesture finger = await tester.startGesture(
      tester.getCenter(find.text('Row 2')),
    );
    await tester.pump();
    expect(_tint(tester, 'Row 2').opacity, 1, reason: 'lit on touch-down');

    await finger.moveBy(const Offset(0, -40));
    await tester.pump();
    final AnimatedOpacity out = _tint(tester, 'Row 2');
    expect(out.opacity, 0, reason: 'the drag is a scroll');
    expect(out.duration, Duration.zero, reason: 'out at once, not faded');
    await finger.up();
    await tester.pumpAndSettle();
    expect(opened, 0, reason: 'a scroll opens nothing');

    await tester.tap(find.text('Row 3'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('a field takes a tap on any of its lines', (
    WidgetTester tester,
  ) async {
    final TextEditingController words = TextEditingController();
    addTearDown(words.dispose);
    await _bare(
      tester,
      Padding(
        padding: const EdgeInsets.all(24),
        child: PaperField(controller: words, hint: 'What it says', rows: 3),
      ),
    );
    final Finder field = find.byType(PaperField);
    expect(tester.getSize(field).height, greaterThan(90), reason: '3 rows');

    // Near the bottom of an empty three-row box: well below the one line
    // the editable is.
    await tester.tapAt(tester.getBottomLeft(field) + const Offset(30, -8));
    await tester.pump();
    final EditableText text = tester.widget<EditableText>(
      find.byType(EditableText),
    );
    expect(text.focusNode.hasFocus, isTrue);
  });

  testWidgets('a choice says its name, and steps only on a change', (
    WidgetTester tester,
  ) async {
    int? chose;
    await _bare(
      tester,
      Padding(
        padding: const EdgeInsets.all(24),
        child: PaperChoice<int>(
          label: 'How many',
          options: const <(int, String)>[(10, 'Ten'), (20, 'Twenty')],
          chosen: 10,
          onChoose: (int v) => chose = v,
        ),
      ),
    );
    // Its name is drawn above it, as a field's is - not only heard.
    expect(
      tester.getBottomLeft(find.text('How many')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Ten')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Ten')).dy,
      tester.getTopLeft(find.text('Twenty')).dy,
      reason: 'side by side when they fit',
    );
    await tester.tap(find.text('Ten'));
    await tester.pumpAndSettle();
    expect(chose, isNull, reason: 'the chosen one takes no tap');
    expect(felt, isEmpty);

    await tester.tap(find.text('Twenty'));
    await tester.pumpAndSettle();
    expect(chose, 20);
    expect(felt, <String>['play:step']);
  });

  testWidgets('at 200% a word that does not fit stacks the choice, whole', (
    WidgetTester tester,
  ) async {
    await _bare(
      tester,
      size: const Size(360, 800),
      scale: 2,
      Padding(
        padding: const EdgeInsets.all(20),
        child: PaperChoice<int>(
          options: const <(int, String)>[
            (1, 'Short'),
            (2, 'Somewhat longer still'),
          ],
          chosen: 1,
          onChoose: (_) {},
        ),
      ),
    );
    final Rect a = tester.getRect(find.text('Short'));
    final Rect b = tester.getRect(find.text('Somewhat longer still'));
    expect(b.top, greaterThan(a.bottom), reason: 'one per line');
    Size pill(String word) => tester.getSize(
      find
          .ancestor(
            of: find.text(word),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(
      pill('Short').width,
      pill('Somewhat longer still').width,
      reason: 'each the full width, not a ragged wrap',
    );
    final RenderParagraph words = tester.renderObject<RenderParagraph>(
      find.text('Somewhat longer still'),
    );
    expect(words.didExceedMaxLines, isFalse, reason: 'not cut');
  });

  testWidgets("a form's foot shares a line until the words do not fit, then "
      'Save takes it', (WidgetTester tester) async {
    Widget foot() => Padding(
      padding: const EdgeInsets.all(20),
      child: FormFoot(
        save: 'Save',
        onSave: () {},
        also: QuietButton(label: 'No fixed hours', onTap: () {}),
      ),
    );
    await _bare(tester, foot());
    expect(
      tester.getCenter(find.text('Save')).dy,
      moreOrLessEquals(
        tester.getCenter(find.text('No fixed hours')).dy,
        epsilon: 1,
      ),
      reason: 'one line at 100%',
    );

    await _bare(tester, foot(), size: const Size(360, 800), scale: 2);
    final Rect save = tester.getRect(find.text('Save'));
    final Rect also = tester.getRect(find.text('No fixed hours'));
    expect(also.top, greaterThan(save.bottom), reason: 'Save above it');
    for (final String word in <String>['Save', 'No fixed hours']) {
      expect(
        tester.renderObject<RenderParagraph>(find.text(word)).didExceedMaxLines,
        isFalse,
        reason: '$word whole',
      );
    }
  });

  testWidgets('a form keeps Save above the keyboard, and its state goes '
      'with the sheet', (WidgetTester tester) async {
    final List<_FormState> made = <_FormState>[];
    await _inShell(tester, keyboard: 320, (BuildContext row) {
      showFormSheet(
        row,
        title: 'A form',
        form: (_) => _Form(made: made.add),
      );
    });
    expect(
      tester.getBottomLeft(find.text('Save')).dy,
      lessThanOrEqualTo(_phone.height - 320),
    );
    expect(_ready(tester), isFalse, reason: 'nothing typed yet');

    await tester.enterText(find.byType(EditableText), 'Lamp');
    await tester.pump();
    expect(_ready(tester), isTrue, reason: 'the foot hears the fields');

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsNothing);
    expect(made.single.disposed, isTrue);
  });

  testWidgets('a picker writes once, closes, and says what it did', (
    WidgetTester tester,
  ) async {
    int writes = 0;
    await _inShell(
      tester,
      (BuildContext row) => showGrown(
        row,
        title: 'When',
        body: (BuildContext c) => PickerSheet<int>(
          options: const <PickerOption<int>>[
            PickerOption<int>(1, 'Tomorrow', sub: 'At nine'),
            PickerOption<int>(2, 'Next week'),
          ],
          onPick: (int v) {
            writes++;
            return const Pick('Back tomorrow');
          },
        ),
      ),
    );
    await tester.tap(find.text('Tomorrow'));
    await tester.pump();
    expect(felt, isEmpty, reason: 'done is Flutter\'s own, not a step');
    // A second tap while it goes home writes nothing more.
    await tester.tap(find.text('Next week'), warnIfMissed: false);
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(writes, 1);
    expect(find.text('Tomorrow'), findsNothing, reason: 'closed');
    expect(find.text('Back tomorrow'), findsOneWidget, reason: 'and said');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('at 200% on a narrow phone a choice wraps, whole', (
    WidgetTester tester,
  ) async {
    const String choice = "I don't know where to start";
    await _inShell(
      tester,
      phone: const Size(360, 800),
      scale: 2,
      (BuildContext row) => showGrown(
        row,
        title: 'Why',
        body: (BuildContext c) => PickerSheet<int>(
          options: const <PickerOption<int>>[PickerOption<int>(1, choice)],
          onPick: (_) => null,
        ),
      ),
    );
    final RenderParagraph words = tester.renderObject<RenderParagraph>(
      find.text(choice),
    );
    expect(words.didExceedMaxLines, isFalse, reason: 'never cut short');
    expect(
      tester.getSize(find.text(choice)).height,
      greaterThan(PaperSize.body * 2 * 1.5),
      reason: 'on two lines',
    );
  });

  testWidgets('a refused pick leaves the picker open', (
    WidgetTester tester,
  ) async {
    await _inShell(
      tester,
      (BuildContext row) => showGrown(
        row,
        title: 'When',
        body: (BuildContext c) => PickerSheet<int>(
          options: const <PickerOption<int>>[PickerOption<int>(1, 'Tomorrow')],
          onPick: (_) => null,
        ),
      ),
    );
    await tester.tap(find.text('Tomorrow'));
    await tester.pumpAndSettle();
    expect(find.text('Tomorrow'), findsOneWidget);
  });
}

/// A form as the nine are: one widget whose state holds the typed words,
/// read by its fields and its *Save*.
class _Form extends StatefulWidget {
  const _Form({required this.made});

  final ValueChanged<_FormState> made;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final TextEditingController words = TextEditingController();
  bool disposed = false;

  @override
  void initState() {
    super.initState();
    widget.made(this);
    words.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    disposed = true;
    words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormSheet(
    foot: FormFoot(save: 'Save', onSave: words.text.isEmpty ? null : () {}),
    children: <Widget>[
      PaperField(controller: words, hint: 'Name'),
      const SizedBox(height: 900),
    ],
  );
}

/// The press tint of the row titled [title].
AnimatedOpacity _tint(WidgetTester tester, String title) =>
    tester.widget<AnimatedOpacity>(
      find
          .descendant(
            of: find
                .ancestor(
                  of: find.text(title),
                  matching: find.byType(PaperPress),
                )
                .first,
            matching: find.byType(AnimatedOpacity),
          )
          .first,
    );

/// Whether the form's ink button is ready.
bool _ready(WidgetTester tester) =>
    tester.widget<InkButton>(find.byType(InkButton)).onTap != null;

Future<void> _bare(
  WidgetTester tester,
  Widget child, {
  Size size = _phone,
  double scale = 1,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        devicePixelRatio: 1,
        textScaler: TextScaler.linear(scale),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(palette: Palette.light, child: child),
      ),
    ),
  );
}

/// A real shell whose page is one row; a tap on it runs [open].
Future<void> _inShell(
  WidgetTester tester,
  void Function(BuildContext row) open, {
  double keyboard = 0,
  Size phone = _phone,
  double scale = 1,
}) async {
  await tester.binding.setSurfaceSize(phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: phone,
        devicePixelRatio: 1,
        textScaler: TextScaler.linear(scale),
        padding: const EdgeInsets.only(top: 24, bottom: 16),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 16),
        viewInsets: EdgeInsets.only(bottom: keyboard),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: const <Dest>[Dest.today, Dest.path],
            build: (BuildContext context, Dest dest) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 80),
                Builder(
                  builder: (BuildContext row) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => open(row),
                    child: const SizedBox(height: 56, child: Text('open')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}
