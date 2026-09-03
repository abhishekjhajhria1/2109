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

import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';

/// Which palette to draw, or to follow the system.
enum ThemeChoice {
  /// Whatever the phone is set to. The default, and the right default: a reader
  /// who has set their phone to dark at night has already told us.
  system('Automatic'),

  light('Light'),

  dark('Dark');

  const ThemeChoice(this.label);

  /// What the control calls it.
  final String label;

  static ThemeChoice parse(String? wire) => switch (wire) {
    'light' => ThemeChoice.light,
    'dark' => ThemeChoice.dark,
    _ => ThemeChoice.system,
  };

  String get wire => name;
}

/// Every surface preference, as one immutable value.
@immutable
class Settings {
  const Settings({
    this.theme = ThemeChoice.system,
    this.skyStyle = SkyStyle.constellation,
  });

  factory Settings.fromJson(String json) {
    final Object? parsed = jsonDecode(json);
    if (parsed is! Map<String, dynamic>) return const Settings();
    return Settings(
      theme: ThemeChoice.parse(parsed['theme'] as String?),
      skyStyle: parsed['sky'] == 'stream'
          ? SkyStyle.stream
          : SkyStyle.constellation,
    );
  }

  final ThemeChoice theme;
  final SkyStyle skyStyle;

  Settings copyWith({ThemeChoice? theme, SkyStyle? skyStyle}) => Settings(
    theme: theme ?? this.theme,
    skyStyle: skyStyle ?? this.skyStyle,
  );

  String toJson() => jsonEncode(<String, String>{
    'theme': theme.wire,
    'sky': skyStyle == SkyStyle.stream ? 'stream' : 'constellation',
  });

  /// The palette to draw, given what the phone says.
  Palette paletteFor(Brightness platform) => switch (theme) {
    ThemeChoice.light => Palette.light,
    ThemeChoice.dark => Palette.dark,
    ThemeChoice.system =>
      platform == Brightness.dark ? Palette.dark : Palette.light,
  };

  @override
  bool operator ==(Object other) =>
      other is Settings && other.theme == theme && other.skyStyle == skyStyle;

  @override
  int get hashCode => Object.hash(theme, skyStyle);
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
  const SettingsHost({super.key, required this.child, this.store});

  final Widget child;

  /// Where to persist. Null keeps everything in memory, which is what the
  /// camera and the tests want.
  final SettingsStore? store;

  /// The settings in scope.
  static Settings of(BuildContext context) => _scope(context).settings;

  /// Change them. Rebuilds everything that read [of] and nothing else, and
  /// writes the file without waiting for it — a preference that has taken
  /// effect on screen has taken effect.
  static void set(BuildContext context, Settings settings) =>
      _scope(context).set(settings);

  /// The sky style alone, which is all most callers want.
  static SkyStyle skyOf(BuildContext context) => of(context).skyStyle;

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
  Settings _settings = const Settings();

  @override
  void initState() {
    super.initState();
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
    setState(() => _settings = stored);
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsScope(
      settings: _settings,
      set: (Settings next) {
        if (next == _settings) return;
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

/// A row of mutually exclusive choices.
///
/// **Solid, never glass.** The sky picker sits on the sky with the whole picture
/// behind it, and a blur over content that is already the content is the muddy
/// rectangle the glass rules forbid — the rail is solid for exactly the same
/// reason.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final List<T> options;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(R.chip),
        border: p.isDark ? Border.all(color: p.rule, width: M.hair) : null,
        boxShadow: [
          BoxShadow(
            color: p.isDark ? const Color(0x66000000) : const Color(0x14171A22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final T option in options)
            Expanded(
              child: _Segment(
                label: label(option),
                selected: option == selected,
                onTap: () => onChanged(option),
              ),
            ),
        ],
      ),
    );
  }
}

/// The control for how the stars are arranged, shared by the Map and by You.
class SkyStylePicker extends StatelessWidget {
  const SkyStylePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return Segmented<SkyStyle>(
      options: SkyStyle.values,
      selected: settings.skyStyle,
      label: (SkyStyle s) => s.label,
      onChanged: (SkyStyle s) =>
          SettingsHost.set(context, settings.copyWith(skyStyle: s)),
    );
  }
}

/// Light, dark, or whatever the phone says.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final Settings settings = SettingsHost.of(context);
    return Segmented<ThemeChoice>(
      options: ThemeChoice.values,
      selected: settings.theme,
      label: (ThemeChoice t) => t.label,
      onChanged: (ThemeChoice t) =>
          SettingsHost.set(context, settings.copyWith(theme: t)),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Color tint = selected ? p.ink : p.inkSoft;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: travel(context, D.destination),
        curve: ease,
        alignment: Alignment.center,
        constraints: const BoxConstraints(minHeight: M.touch - 6),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? (p.isDark ? p.surfaceHover : p.surfaceSunk)
              : const Color(0x00000000),
          borderRadius: BorderRadius.circular(R.chip),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Typo.label.copyWith(color: tint),
        ),
      ),
    );
  }
}
