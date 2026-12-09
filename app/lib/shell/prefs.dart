/// Surface preferences that are not the core's business, and where they live.
///
/// Two things qualify, and the test is the same for both: **is this a fact about
/// what the reader knows, or a way of looking at it?** A temperature is a fact
/// and belongs in the log. Which arrangement the stars are drawn in, and whether
/// the app is dark, are ways of looking — there is no op for either and there
/// never will be. Star *position* always comes from the hash; a style only
/// decides what to do with it.
///
/// They are lifted above every screen rather than kept as private state on
/// whichever one was opened first, because the Map and You must show the same
/// sky or the reader has two of them.
///
/// ## Why a file, and why not `shared_preferences`
///
/// These used to reset on every cold start, and the note here said persisting
/// them meant a new dependency and an ADR. It does not. ADR-0020 already settled
/// that this app's state is *a file, not a database*, `path_provider` is already
/// a dependency because the op log needs it, and this is two enum values. So
/// they go in `settings.json` beside `ops.jsonl`, written whole on every change.
///
/// **It is deliberately not in the op log.** The log is the reader's learning
/// history and it is append-only forever; a theme toggled forty times would be
/// forty permanent ops in the record of what somebody knows.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../design/feel.dart';
import '../design/motion.dart';
import '../design/sky.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/tokens.dart';

/// Which palette to draw, or to follow the system.
enum ThemeChoice {
  /// Whatever the phone is set to. The default, and the right default: a reader
  /// who has set their phone to dark at night has already told us.
  system('Automatic'),

  light('Light'),

  /// Dusk (ADR-0098, ADR-0179) went with ADR-0205: one look, light and dark
  /// (`dec-one-new-look`). A reader who chose it opens in Dark.
  dark('Dark');

  const ThemeChoice(this.label);

  /// What the control calls it.
  final String label;

  static ThemeChoice parse(String? wire) => switch (wire) {
    'light' => ThemeChoice.light,
    // Dusk is gone (ADR-0205); a stored choice of it opens as Dark.
    'dusk' || 'dark' => ThemeChoice.dark,
    _ => ThemeChoice.system,
  };

  String get wire => name;
}

/// The day's rows: plain, or each on a soft fill by kind (ADR-0191). The
/// owner chose both - *"2,3"* - behind one switch, Calm by default.
enum RowColour {
  /// Ink and greys only.
  calm('Calm'),

  /// Each row of the day and of Needs you on a soft fill by kind, its word
  /// always beside it (I-35).
  pastel('Pastel');

  const RowColour(this.label);

  /// What the control calls it.
  final String label;

  static RowColour parse(String? wire) =>
      wire == 'pastel' ? RowColour.pastel : RowColour.calm;

  String get wire => name;
}

/// How tightly Today's rows are packed (ADR-0195 §5): a fact about this
/// screen on this phone, like [RowColour], so a setting and not an op.
enum RowSpacing {
  /// The rows as drawn: room to breathe.
  roomy('Roomy'),

  /// Closer together, for a long day. Every row stays 48 or taller.
  compact('Compact');

  const RowSpacing(this.label);

  /// What the control calls it.
  final String label;

  static RowSpacing parse(String? wire) =>
      wire == 'compact' ? RowSpacing.compact : RowSpacing.roomy;

  String get wire => name;
}

/// How a tile is drawn (ADR-0206): plain paper, or on soft glass over
/// coloured bars. The owner, 9 Dec 2026, on the two drawings: *"Both in
/// customisation options"* - a fact about this phone, like [RowColour], so a
/// setting and not an op. Sharp by default.
enum Surfaces {
  /// Paper: white tiles under Calm, a kind's fill under Pastel. Glass only on
  /// the bar and a scrolled room's head.
  sharp('Sharp'),

  /// The tiles on frosted glass over a band of soft bars. Plain paper again
  /// with high contrast on, where legibility beats material.
  frosted('Frosted');

  const Surfaces(this.label);

  /// What the control calls it.
  final String label;

  static Surfaces parse(String? wire) =>
      wire == 'frosted' ? Surfaces.frosted : Surfaces.sharp;

  String get wire => name;
}

/// Every surface preference, as one immutable value.
@immutable
class Settings {
  const Settings({
    this.theme = ThemeChoice.system,
    this.skyStyle = SkyStyle.constellation,
    this.rows = RowColour.calm,
    this.spacing = RowSpacing.roomy,
    this.surfaces = Surfaces.sharp,
    this.drawnOn = '',
    this.feel = true,
  });

  factory Settings.fromJson(String json) {
    final Object? parsed = jsonDecode(json);
    if (parsed is! Map<String, dynamic>) return const Settings();
    return Settings(
      theme: ThemeChoice.parse(parsed['theme'] as String?),
      skyStyle: parsed['sky'] == 'stream'
          ? SkyStyle.stream
          : SkyStyle.constellation,
      // The old Background (`look`) is not read since M5: one paper look,
      // light and dark (ADR-0205), so a stored value opens to it.
      rows: RowColour.parse(parsed['rows'] as String?),
      spacing: RowSpacing.parse(parsed['spacing'] as String?),
      // Absent in every file written before ADR-0206: Sharp.
      surfaces: Surfaces.parse(parsed['surfaces'] as String?),
      drawnOn: parsed['drawn'] is String ? parsed['drawn'] as String : '',
      // Absent in every file written before ADR-0197: on.
      feel: parsed['feel'] != false,
    );
  }

  final ThemeChoice theme;
  final SkyStyle skyStyle;

  /// The day's rows, Calm or Pastel (ADR-0191). How the phone shows the
  /// record, not what happened, so a setting and not an op.
  final RowColour rows;

  /// Today's rows, Roomy or Compact (ADR-0195 §5).
  final RowSpacing spacing;

  /// Tiles on paper or on frosted glass (ADR-0206).
  final Surfaces surfaces;

  /// The local day Today last drew itself down to now (`2026-12-06`), so it
  /// does so once a day; empty before the first time.
  final String drawnOn;

  /// Whether the phone vibrates for the six moments `Feel` names
  /// (ADR-0197). A preference of this phone, like the theme, not an op. On
  /// until the reader turns it off; the phone's own touch-feedback setting
  /// still wins.
  final bool feel;

  Settings copyWith({
    ThemeChoice? theme,
    SkyStyle? skyStyle,
    RowColour? rows,
    RowSpacing? spacing,
    Surfaces? surfaces,
    String? drawnOn,
    bool? feel,
  }) => Settings(
    theme: theme ?? this.theme,
    skyStyle: skyStyle ?? this.skyStyle,
    rows: rows ?? this.rows,
    spacing: spacing ?? this.spacing,
    surfaces: surfaces ?? this.surfaces,
    drawnOn: drawnOn ?? this.drawnOn,
    feel: feel ?? this.feel,
  );

  String toJson() => jsonEncode(<String, Object>{
    'theme': theme.wire,
    'sky': skyStyle == SkyStyle.stream ? 'stream' : 'constellation',
    'rows': rows.wire,
    'spacing': spacing.wire,
    'surfaces': surfaces.wire,
    'drawn': drawnOn,
    'feel': feel,
  });

  /// The palette to draw, given what the phone says.
  Palette paletteFor(Brightness platform) => switch (theme) {
    ThemeChoice.light => Palette.light,
    ThemeChoice.dark => Palette.dark,
    ThemeChoice.system =>
      platform == Brightness.dark ? Palette.dark : Palette.light,
  };

  /// The redo's paper for the same choice (ADR-0191): Light is paper light,
  /// Dark is paper dark, Automatic follows the phone.
  Paper paperFor(Brightness platform) => switch (theme) {
    ThemeChoice.light => Paper.light,
    ThemeChoice.dark => Paper.dark,
    ThemeChoice.system =>
      platform == Brightness.dark ? Paper.dark : Paper.light,
  };

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.theme == theme &&
      other.skyStyle == skyStyle &&
      other.rows == rows &&
      other.spacing == spacing &&
      other.surfaces == surfaces &&
      other.drawnOn == drawnOn &&
      other.feel == feel;

  @override
  int get hashCode =>
      Object.hash(theme, skyStyle, rows, spacing, surfaces, drawnOn, feel);
}

/// Where settings are kept between launches.
///
/// An interface with a null case rather than a flag, so **the camera and the
/// widget tests get a host that touches no filesystem at all** — a test that
/// writes to the real app support directory is a test that changes the machine
/// it runs on.
abstract interface class SettingsStore {
  Future<Settings?> read();
  Future<void> write(Settings settings);
}

/// `settings.json`, beside the op log.
class FileSettings implements SettingsStore {
  const FileSettings();

  Future<File> _file() async {
    final Directory dir = await getApplicationSupportDirectory();
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}settings.json');
  }

  @override
  Future<Settings?> read() async {
    try {
      final File file = await _file();
      if (!file.existsSync()) return null;
      return Settings.fromJson(file.readAsStringSync());
    } on Object {
      // A corrupt or unreadable settings file is not worth a broken app. The
      // defaults are all correct; the reader re-picks a theme and it heals.
      return null;
    }
  }

  @override
  Future<void> write(Settings settings) async {
    try {
      final File file = await _file();
      file.writeAsStringSync(settings.toJson(), flush: true);
    } on Object {
      // Failing to persist a preference is not worth telling anybody about, and
      // it is certainly not worth losing the change they just made on screen.
    }
  }
}

/// Holds the settings and hands them, plus a setter, down the tree.
class SettingsHost extends StatefulWidget {
  const SettingsHost({
    super.key,
    required this.child,
    this.store,
    this.initial = const Settings(),
  });

  final Widget child;

  /// What to start from before anything is read - the defaults in the app,
  /// a chosen look in a test or a photograph.
  final Settings initial;

  /// Where to persist. Null keeps everything in memory, which is what the
  /// camera and the tests want.
  final SettingsStore? store;

  /// The settings in scope.
  static Settings of(BuildContext context) => _scope(context).settings;

  /// The settings in scope, or null where there is no host - a widget drawn
  /// on its own in a test.
  static Settings? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SettingsScope>()?.settings;

  /// Change them. Rebuilds everything that read [of] and nothing else, and
  /// writes the file without waiting for it — a preference that has taken
  /// effect on screen has taken effect.
  static void set(BuildContext context, Settings settings) =>
      _scope(context).set(settings);

  static _SettingsScope _scope(BuildContext context) {
    final _SettingsScope? scope = context
        .dependOnInheritedWidgetOfExactType<_SettingsScope>();
    assert(scope != null, 'No SettingsHost in scope.');
    return scope!;
  }

  @override
  State<SettingsHost> createState() => _SettingsHostState();
}

class _SettingsHostState extends State<SettingsHost> {
  late Settings _settings = widget.initial;

  @override
  void initState() {
    super.initState();
    Feel.on = _settings.feel;
    _load();
  }

  /// **After the first frame, never before it.** Reading a file is a future, and
  /// blocking the first frame on a preference would trade a visible app for a
  /// blank one. The cost is that a reader who chose Dark sees one frame of their
  /// system theme on a cold start; the alternative is a slower launch for
  /// everybody.
  Future<void> _load() async {
    final Settings? stored = await widget.store?.read();
    if (stored == null || !mounted) return;
    Feel.on = stored.feel;
    setState(() => _settings = stored);
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsScope(
      settings: _settings,
      set: (Settings next) {
        if (next == _settings) return;
        // `Feel` is read outside the tree, so it hears the switch here.
        Feel.on = next.feel;
        setState(() => _settings = next);
        widget.store?.write(next);
      },
      child: widget.child,
    );
  }
}

class _SettingsScope extends InheritedWidget {
  const _SettingsScope({
    required this.settings,
    required this.set,
    required super.child,
  });

  final Settings settings;
  final ValueChanged<Settings> set;

  @override
  bool updateShouldNotify(_SettingsScope old) => old.settings != settings;
}

/// The control for how the stars are arranged, shared by the Map and by You.
class SkyStylePicker extends StatelessWidget {
  const SkyStylePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return PaperChoice<SkyStyle>(
      options: <(SkyStyle, String)>[
        for (final SkyStyle s in SkyStyle.values) (s, s.label),
      ],
      chosen: settings.skyStyle,
      onChoose: (SkyStyle s) =>
          SettingsHost.set(context, settings.copyWith(skyStyle: s)),
    );
  }
}

/// Tiles, Sharp or Frosted (ADR-0206): one switch, Sharp by default.
class SurfacesPicker extends StatelessWidget {
  const SurfacesPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return PaperChoice<Surfaces>(
      options: <(Surfaces, String)>[
        for (final Surfaces s in Surfaces.values) (s, s.label),
      ],
      chosen: settings.surfaces,
      onChoose: (Surfaces s) =>
          SettingsHost.set(context, settings.copyWith(surfaces: s)),
    );
  }
}

/// The day's rows, Calm or Pastel (ADR-0191): one switch, Calm by default.
class RowColourPicker extends StatelessWidget {
  const RowColourPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return PaperChoice<RowColour>(
      options: <(RowColour, String)>[
        for (final RowColour r in RowColour.values) (r, r.label),
      ],
      chosen: settings.rows,
      onChoose: (RowColour r) =>
          SettingsHost.set(context, settings.copyWith(rows: r)),
    );
  }
}

/// Today's rows, Roomy or Compact (ADR-0195 §5): one switch, Roomy by
/// default.
class RowSpacingPicker extends StatelessWidget {
  const RowSpacingPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return PaperChoice<RowSpacing>(
      options: <(RowSpacing, String)>[
        for (final RowSpacing r in RowSpacing.values) (r, r.label),
      ],
      chosen: settings.spacing,
      onChoose: (RowSpacing r) =>
          SettingsHost.set(context, settings.copyWith(spacing: r)),
    );
  }
}

/// Vibration, On or Off (ADR-0197): the six haptics, or none.
class VibrationPicker extends StatelessWidget {
  const VibrationPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return PaperChoice<bool>(
      options: PaperChoice.onOff,
      chosen: settings.feel,
      switches: true,
      onChoose: (bool on) {
        // The switch buzzes before the new value lands, so Off is felt
        // once, as any switch is, and On would be silent: it is played here.
        if (on) {
          Feel.on = true;
          Feel.toggle(true);
        }
        SettingsHost.set(context, settings.copyWith(feel: on));
      },
    );
  }
}

/// Light, dark, or whatever the phone says.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return Swatches<ThemeChoice>(
      options: ThemeChoice.values,
      selected: settings.theme,
      label: (ThemeChoice t) => t.label,
      preview: (ThemeChoice t) => switch (t) {
        ThemeChoice.light => const _ThemePreview(paper: Paper.light),
        ThemeChoice.dark => const _ThemePreview(paper: Paper.dark),
        // Half the morning, half the night: it follows the phone.
        ThemeChoice.system => const Row(
          children: <Widget>[
            Expanded(child: _ThemePreview(paper: Paper.light, half: true)),
            Expanded(child: _ThemePreview(paper: Paper.dark, half: true)),
          ],
        ),
      },
      onChanged: (ThemeChoice t) =>
          SettingsHost.set(context, settings.copyWith(theme: t)),
    );
  }
}

/// **A choice you can see** (ADR-0179): each option drawn as a small picture
/// of itself, its name under it, the chosen one ringed in ink. A theme is a
/// look; reading words and imagining each was the hard way to choose one.
///
/// All across while the longest name fits its share at the reader's text
/// size, two by two when it does not, so no name is ever cut.
class Swatches<T> extends StatelessWidget {
  const Swatches({
    super.key,
    required this.options,
    required this.selected,
    required this.label,
    required this.preview,
    required this.onChanged,
  });

  final List<T> options;
  final T selected;
  final String Function(T) label;
  final Widget Function(T) preview;
  final ValueChanged<T> onChanged;

  static const double _gap = 10;

  static TextStyle _style(bool chosen) => PaperType.label.copyWith(
    fontWeight: chosen ? FontWeight.w600 : FontWeight.w500,
    fontVariations: <FontVariation>[FontVariation('wght', chosen ? 600 : 500)],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final TextScaler scaler = MediaQuery.textScalerOf(context);
      double longest = 0;
      for (final T o in options) {
        final TextPainter tp = TextPainter(
          text: TextSpan(text: label(o), style: _style(true)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (tp.width > longest) longest = tp.width;
        tp.dispose();
      }
      final int n = options.length;
      final double share = (box.maxWidth - _gap * (n - 1)) / n;
      final int across = longest + 4 <= share ? n : 2;
      final double width = (box.maxWidth - _gap * (across - 1)) / across;
      return Wrap(
        spacing: _gap,
        runSpacing: 14,
        children: <Widget>[
          for (final T o in options)
            SizedBox(
              width: width,
              child: _Swatch(
                label: label(o),
                selected: o == selected,
                onTap: () {
                  if (o == selected) return;
                  Feel.step();
                  onChanged(o);
                },
                child: preview(o),
              ),
            ),
        ],
      );
    },
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Duration d = travel(context, const Duration(milliseconds: 220));
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // The ring stands outside the picture, so choosing never shrinks
            // what is chosen: concentric, 3pt off the picture's corners.
            AnimatedContainer(
              duration: d,
              curve: ease,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                  color: selected ? p.ink : const Color(0x00000000),
                  width: 2,
                ),
              ),
              child: AnimatedScale(
                duration: d,
                curve: ease,
                scale: selected ? 1 : 0.96,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.rule),
                    ),
                    child: SizedBox(height: 64, child: child),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Swatches._style(
                selected,
              ).copyWith(color: selected ? p.ink : p.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

/// A theme in miniature: its ground, a sheet on it with two lines of its
/// ink, and its ink button - the three things a reader sees most.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.paper, this.half = false});

  final Paper paper;

  /// One side of *Automatic*: the sheet runs off the edge.
  final bool half;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: paper.ground,
    child: Padding(
      padding: EdgeInsets.fromLTRB(half ? 6 : 9, 10, half ? 0 : 9, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paper.sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
          border: Border.all(color: paper.hairline, width: 0.6),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(7, 8, 7, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _bar(paper.ink, 0.72, 4),
              const SizedBox(height: 5),
              _bar(paper.inkFaint, 0.48, 3),
              const SizedBox(height: 8),
              _bar(paper.ink, 0.56, 9, round: 5),
            ],
          ),
        ),
      ),
    ),
  );

  static Widget _bar(Color c, double w, double h, {double round = 2}) =>
      FractionallySizedBox(
        widthFactor: w,
        child: Container(
          height: h,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(round),
          ),
        ),
      );
}
