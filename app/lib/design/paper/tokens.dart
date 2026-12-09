/// The redo's tokens: the October look made better (ADR-0191).
///
/// **A copy.** The source is `crates/core/src/design/paper.rs`, where the
/// hue fence and the contrast floors are tested; this copy exists because the
/// app paints before the core opens (the loading frame, the screen that says
/// the core did not open). `test/paper_test.dart` parses the Rust file and
/// fails when a value here differs, so change both together.
///
/// New screens read [Paper.of]; the old screens keep reading `Skin` until each
/// one converts (R3).
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion.dart' show ease, reduced;

/// One theme's colours.
@immutable
class Paper {
  const Paper._({
    required this.isDark,
    required this.ground,
    required this.sheet,
    required this.sunk,
    required this.hairline,
    required this.rule,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.onInk,
    required this.press,
    required this.scrim,
    required this.fillClass,
    required this.fillStudy,
    required this.fillExercise,
    required this.fillPersonal,
    required this.fillDeadline,
  });

  /// Whether it is the dark one, for the status bar's icons.
  final bool isDark;

  /// The page.
  final Color ground;

  /// A sheet: one step above the page.
  final Color sheet;

  /// Fields, and the bring-in discs in Calm.
  final Color sunk;

  /// Between rows, and under section labels.
  final Color hairline;

  /// A stronger rule, only where needed: a quiet button's edge.
  final Color rule;

  /// Text, filled buttons, the + Ask key, the tab marker. No accent colour.
  final Color ink;

  /// Section labels and past rows; times and sub-lines on a Pastel fill.
  final Color inkSoft;

  /// Times, sub-lines and the date, on the page and on a sheet - never on a
  /// fill, where it falls under 4.5:1.
  final Color inkFaint;

  /// Words on a filled button.
  final Color onInk;

  /// A row under a finger.
  final Color press;

  /// The page behind a sheet.
  final Color scrim;

  /// Pastel: a class.
  final Color fillClass;

  /// Pastel: study, review and practice.
  final Color fillStudy;

  /// Pastel: exercise.
  final Color fillExercise;

  /// Pastel: personal things and errands.
  final Color fillPersonal;

  /// Pastel: a deadline.
  final Color fillDeadline;

  /// Ink on warm white.
  static const Paper light = Paper._(
    isDark: false,
    ground: Color(0xFFFAF8F4),
    sheet: Color(0xFFFFFFFF),
    sunk: Color(0xFFEFEBE4),
    hairline: Color(0xFFE3DED5),
    rule: Color(0xFFC9C3B8),
    ink: Color(0xFF1F2328),
    inkSoft: Color(0xFF4A5059),
    inkFaint: Color(0xFF646973),
    onInk: Color(0xFFFFFFFF),
    press: Color(0x0E1F2328),
    scrim: Color(0x4D181613),
    fillClass: Color(0xFFD9E8F5),
    fillStudy: Color(0xFFD5EEDF),
    fillExercise: Color(0xFFF9DFCD),
    fillPersonal: Color(0xFFF2E8C9),
    fillDeadline: Color(0xFFF8DCD8),
  );

  /// Warm light ink on a warm near-black, with deep, muted fills.
  static const Paper dark = Paper._(
    isDark: true,
    ground: Color(0xFF1A1917),
    sheet: Color(0xFF25231F),
    sunk: Color(0xFF131210),
    hairline: Color(0xFF302E2A),
    rule: Color(0xFF4A4640),
    ink: Color(0xFFEEEBE5),
    inkSoft: Color(0xFFC0BBB2),
    inkFaint: Color(0xFFA29D94),
    onInk: Color(0xFF1A1917),
    press: Color(0x0FEEEBE5),
    scrim: Color(0x80000000),
    fillClass: Color(0xFF263947),
    fillStudy: Color(0xFF293A32),
    fillExercise: Color(0xFF47342B),
    fillPersonal: Color(0xFF3D372F),
    fillDeadline: Color(0xFF453130),
  );

  /// The fill the core named for a row (`class`, `study`, `exercise`,
  /// `personal`, `deadline`), or null for a row that sits plain.
  Color? fill(String? name) => switch (name) {
    'class' => fillClass,
    'study' => fillStudy,
    'exercise' => fillExercise,
    'personal' => fillPersonal,
    'deadline' => fillDeadline,
    _ => null,
  };

  /// Every colour, by the name the core gives it, for the copy test and the
  /// fence test.
  Map<String, Color> get named => <String, Color>{
    'ground': ground,
    'sheet': sheet,
    'sunk': sunk,
    'hairline': hairline,
    'rule': rule,
    'ink': ink,
    'ink_soft': inkSoft,
    'ink_faint': inkFaint,
    'on_ink': onInk,
    'press': press,
    'scrim': scrim,
    'class': fillClass,
    'study': fillStudy,
    'exercise': fillExercise,
    'personal': fillPersonal,
    'deadline': fillDeadline,
  };

  /// Between two themes, for the room changing light.
  static Paper lerp(Paper a, Paper b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    return Paper._(
      isDark: t < 0.5 ? a.isDark : b.isDark,
      ground: c(a.ground, b.ground),
      sheet: c(a.sheet, b.sheet),
      sunk: c(a.sunk, b.sunk),
      hairline: c(a.hairline, b.hairline),
      rule: c(a.rule, b.rule),
      ink: c(a.ink, b.ink),
      inkSoft: c(a.inkSoft, b.inkSoft),
      inkFaint: c(a.inkFaint, b.inkFaint),
      onInk: c(a.onInk, b.onInk),
      press: c(a.press, b.press),
      scrim: c(a.scrim, b.scrim),
      fillClass: c(a.fillClass, b.fillClass),
      fillStudy: c(a.fillStudy, b.fillStudy),
      fillExercise: c(a.fillExercise, b.fillExercise),
      fillPersonal: c(a.fillPersonal, b.fillPersonal),
      fillDeadline: c(a.fillDeadline, b.fillDeadline),
    );
  }

  /// The paper in scope; light where none was installed (a widget drawn on
  /// its own in a test).
  static Paper of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaperScope>()?.paper ??
      Paper.light;

  @override
  bool operator ==(Object other) =>
      other is Paper &&
      other.isDark == isDark &&
      other.ground == ground &&
      other.ink == ink &&
      other.sheet == sheet &&
      other.fillClass == fillClass &&
      other.inkSoft == inkSoft;

  @override
  int get hashCode => Object.hash(isDark, ground, ink, sheet, fillClass);
}

/// Carries the [Paper] down the tree, beside the old `Skin`.
class PaperScope extends InheritedWidget {
  const PaperScope({super.key, required this.paper, required super.child});

  final Paper paper;

  @override
  bool updateShouldNotify(PaperScope old) => old.paper != paper;
}

/// [PaperScope] that turns from one theme to the next instead of snapping,
/// on the same 420 ms as the old palette (ADR-0179). Colour, not travel, so
/// it stays under Reduce Motion, shorter.
class AnimatedPaper extends StatelessWidget {
  const AnimatedPaper({super.key, required this.paper, required this.child});

  final Paper paper;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Paper>(
    tween: _PaperTween(end: paper),
    duration: reduced(context)
        ? const Duration(milliseconds: 160)
        : const Duration(milliseconds: 420),
    curve: ease,
    builder: (BuildContext context, Paper p, Widget? child) =>
        PaperScope(paper: p, child: child!),
    child: child,
  );
}

class _PaperTween extends Tween<Paper> {
  _PaperTween({super.end});

  @override
  Paper lerp(double t) => Paper.lerp(begin ?? end!, end!, t);
}

/// A spring as the core writes it: seconds to settle, and how much it gives.
@immutable
class PaperSpring {
  const PaperSpring(this.response, this.damping);

  /// Seconds to settle.
  final double response;

  /// 1 is no overshoot; lower gives.
  final double damping;

  /// For Flutter: response becomes stiffness, `(2π / response)²`, the same
  /// rule `Springs` uses.
  SpringDescription get description => SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: math.pow(2 * math.pi / response, 2).toDouble(),
    ratio: damping,
  );
}

/// The springs, one per thing a finger or the day moves.
abstract final class PaperSprings {
  static const PaperSpring pressIn = PaperSpring(0.09, 1.0);
  static const PaperSpring pressOut = PaperSpring(0.42, 0.62);
  static const PaperSpring settle = PaperSpring(0.36, 1.0);
  static const PaperSpring thrown = PaperSpring(0.36, 0.82);
  static const PaperSpring tab = PaperSpring(0.3, 1.0);
  static const PaperSpring zoom = PaperSpring(0.44, 1.0);
  static const PaperSpring tick = PaperSpring(0.26, 1.0);
  static const PaperSpring swell = PaperSpring(0.46, 0.78);
  static const PaperSpring land = PaperSpring(0.46, 0.66);
  static const PaperSpring toggle = PaperSpring(0.28, 0.86);
  static const PaperSpring show = PaperSpring(0.32, 1.0);
  static const PaperSpring open = PaperSpring(0.42, 1.0);

  /// By the core's name, for the copy test.
  static const Map<String, PaperSpring> named = <String, PaperSpring>{
    'PRESS_IN': pressIn,
    'PRESS_OUT': pressOut,
    'SETTLE': settle,
    'THROW': thrown,
    'TAB': tab,
    'ZOOM': zoom,
    'TICK': tick,
    'SWELL': swell,
    'LAND': land,
    'SWITCH': toggle,
    'SHOW': show,
    'OPEN': open,
  };
}

/// The numbers, by the core's `module.NAME`, for the copy test. Read through
/// the typed holders below.
abstract final class PaperNumbers {
  static const Map<String, num> named = <String, num>{
    'marker.STIFFNESS': PaperMarker.stiffness,
    'marker.DAMPING': PaperMarker.damping,
    'marker.LEAD_STIFFNESS': PaperMarker.leadStiffness,
    'marker.LEAD_DAMPING': PaperMarker.leadDamping,
    'ms.FADE': PaperMs.fade,
    'ms.PRESS_OUT': PaperMs.pressOut,
    'ms.ROWS': PaperMs.rows,
    'ms.DRAW': PaperMs.draw,
    'ms.ROW_IN': PaperMs.rowIn,
    'ms.SAY_OUT': PaperMs.sayOut,
    'ms.SAY_MOVE': PaperMs.sayMove,
    'ms.SAY_IN': PaperMs.sayIn,
    'ms.SAY_STAGGER': PaperMs.sayStagger,
    'ms.TOAST': PaperMs.toast,
    'ms.TOAST_HOLD': PaperMs.toastHold,
    'ms.SWITCH': PaperMs.toggle,
    'grow.INK_OUT': PaperGrow.inkOut,
    'grow.PAPER_IN': PaperGrow.paperIn,
    'grow.CONTENT_FROM': PaperGrow.contentFrom,
    'grow.CONTENT_TO': PaperGrow.contentTo,
    'grow.LEAD': PaperGrow.lead,
    'grow.SCRIM': PaperGrow.scrim,
    'size.SAY': PaperSize.say,
    'size.SAY_MIN': PaperSize.sayMin,
    'size.SAY_WIDTH': PaperSize.sayWidth,
    'size.SAY_WEIGHT': PaperSize.sayWeight,
    'size.SAY_TRACK': PaperSize.sayTrack,
    'size.FOCUS': PaperSize.focus,
    'size.BODY': PaperSize.body,
    'size.SMALL': PaperSize.small,
    'size.SHEET': PaperSize.sheet,
    'size.FIELD': PaperSize.field,
    'size.CONTROL': PaperSize.control,
    'size.PROMPT': PaperSize.prompt,
    'size.ANSWER': PaperSize.answer,
    'size.FIGURE': PaperSize.figure,
    'size.FIGURE_WORDS': PaperSize.figureWords,
    'space.S1': PaperSpace.s1,
    'space.S2': PaperSpace.s2,
    'space.S3': PaperSpace.s3,
    'space.S4': PaperSpace.s4,
    'space.S5': PaperSpace.s5,
    'space.S6': PaperSpace.s6,
    'space.GUTTER': PaperSpace.gutter,
    'space.GUTTER_NARROW': PaperSpace.gutterNarrow,
    'space.NARROW': PaperSpace.narrow,
    'space.TIME_COLUMN': PaperSpace.timeColumn,
    'space.TIME_COLUMN_NARROW': PaperSpace.timeColumnNarrow,
    'space.COLUMN_GAP': PaperSpace.columnGap,
    'space.COLUMN_GAP_NARROW': PaperSpace.columnGapNarrow,
    'space.PICTURE': PaperSpace.picture,
    'space.FILL_INSET': PaperSpace.fillInset,
    'space.FILL_GAP': PaperSpace.fillGap,
    'space.BAR': PaperSpace.bar,
    'space.SHEET_GAP': PaperSpace.sheetGap,
    'space.ROW_PAD': PaperSpace.rowPad,
    'space.ROW_PAD_COMPACT': PaperSpace.rowPadCompact,
    'space.ROW_MIN': PaperSpace.rowMin,
    'space.ROW_MIN_COMPACT': PaperSpace.rowMinCompact,
    'space.SECTION_GAP': PaperSpace.sectionGap,
    'space.SECTION_GAP_COMPACT': PaperSpace.sectionGapCompact,
    'space.TILE_GAP': PaperSpace.tileGap,
    'space.TILE_PAD': PaperSpace.tilePad,
    'space.TILE_MIN': PaperSpace.tileMin,
    'space.TILE_HEIGHT': PaperSpace.tileHeight,
    'radius.FILL': PaperRadius.fill,
    'radius.ACTION': PaperRadius.action,
    'radius.FIELD': PaperRadius.field,
    'radius.SHEET': PaperRadius.sheet,
    'radius.PRESS': PaperRadius.press,
    'radius.CARD': PaperRadius.card,
    'radius.TILE': PaperRadius.tile,
  };
}

/// The tab marker's two edges: stiffness and damping ratio. The leading edge
/// runs ahead, so the marker stretches as it moves.
abstract final class PaperMarker {
  static const double stiffness = 380;
  static const double damping = 0.8;
  static const double leadStiffness = 560;
  static const double leadDamping = 0.86;
}

/// Durations for what the system does, in milliseconds.
abstract final class PaperMs {
  /// Every move becomes this fade under Reduce Motion.
  static const int fade = 140;
  static const int pressOut = 120;

  /// Calm and Pastel cross-fade.
  static const int rows = 300;

  /// The day drawing itself to now, once a day.
  static const int draw = 700;
  static const int rowIn = 220;
  static const int sayOut = 130;
  static const int sayMove = 240;
  static const int sayIn = 190;
  static const int sayStagger = 18;
  static const int toast = 160;
  static const int toastHold = 2400;
  static const int toggle = 160;

  /// A millisecond count as a duration.
  static Duration of(int ms) => Duration(milliseconds: ms);
}

/// A container growing from what was tapped, as fractions of the move.
abstract final class PaperGrow {
  static const double inkOut = 0.3;
  static const double paperIn = 0.3;
  static const double contentFrom = 0.15;
  static const double contentTo = 0.4;
  static const double lead = 0.45;
  static const double scrim = 0.3;
}

/// Type sizes before the reader's text scale.
abstract final class PaperSize {
  static const double say = 42;
  static const double sayMin = 36;
  static const double sayWidth = 80;
  static const double sayWeight = 700;
  static const double sayTrack = -0.024;
  static const double focus = 20;
  static const double body = 17;
  static const double small = 15;
  static const double sheet = 22;
  static const double field = 19;
  static const double control = 16;
  static const double prompt = 26;
  static const double answer = 34;
  static const double figure = 26;
  static const double figureWords = 19;
}

/// Space.
abstract final class PaperSpace {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double gutter = 24;
  static const double gutterNarrow = 20;
  static const double narrow = 370;
  static const double timeColumn = 3.34;
  static const double timeColumnNarrow = 3.07;
  static const double columnGap = 14;
  static const double columnGapNarrow = 12;
  static const double picture = 32;
  static const double fillInset = 10;
  static const double fillGap = 3;
  static const double bar = 64;
  static const double sheetGap = 56;
  static const double rowPad = 14;
  static const double rowPadCompact = 8;
  static const double rowMin = 56;
  static const double rowMinCompact = 48;
  static const double sectionGap = 24;
  static const double sectionGapCompact = 16;
  static const double tileGap = 10;
  static const double tilePad = 14;
  static const double tileMin = 150;
  static const double tileHeight = 118;

  /// The side margin for a window this wide.
  static double gutterFor(double width) =>
      width <= narrow ? gutterNarrow : gutter;
}

/// How tightly Today's rows are packed (ADR-0195 §5), from the phone's own
/// setting: its padding, its least height, and the gap above a section's
/// name. Compact keeps every row at 48 or more.
@immutable
class PaperRows {
  const PaperRows._(this.pad, this.min, this.gap);

  static const PaperRows roomy = PaperRows._(
    PaperSpace.rowPad,
    PaperSpace.rowMin,
    PaperSpace.sectionGap,
  );

  static const PaperRows compact = PaperRows._(
    PaperSpace.rowPadCompact,
    PaperSpace.rowMinCompact,
    PaperSpace.sectionGapCompact,
  );

  /// Above and below a row's words.
  final double pad;

  /// A row's least height.
  final double min;

  /// Above a section's name.
  final double gap;
}

/// Corner radii, by role.
abstract final class PaperRadius {
  static const double fill = 18;
  static const double action = 999;
  static const double field = 14;
  static const double sheet = 28;
  static const double press = 12;
  static const double card = 24;
  static const double tile = 22;
}
