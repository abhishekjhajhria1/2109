/// The root, and the four things it does that a `MaterialApp` would have done
/// differently and worse.
///
/// 1. **`WidgetsApp`, not `MaterialApp`.** Material arrives carrying a seed
///    colour and paints selection, focus and every default control with it. In
///    this product colour means a learning temperature and nothing else, and
///    deleting Material is the only way to make that enforceable rather than
///    aspirational.
/// 2. **Text scaling is clamped, never disabled.** `withNoTextScaling` makes
///    Dynamic Type and Android's font-size setting do nothing at all, and it is
///    invisible unless somebody changes the setting — which a developer rarely
///    does and a reader with poor eyesight always has.
/// 3. **The two status-bar flags are named after opposite things.** iOS's
///    `statusBarBrightness` describes the *background*; Android's
///    `statusBarIconBrightness` describes the *icons*. Set both to the same
///    value and one platform's status bar goes invisible.
/// 4. **Portrait is locked on phones and freed above 600pt**, measured on the
///    shortest side. An unconditional lock overrides the plist and portrait-locks
///    a tablet.
library;

import 'dart:async' show unawaited;
import 'dart:io' show Directory, File, Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'core/glance.dart';
import 'core/opening.dart';
import 'core/practice_clock.dart';
import 'core/shot.dart' as edge;
import 'core/view.dart';
import 'design/chrome.dart';
import 'design/instrument.dart' show Ledger;
import 'design/kit.dart' show AppRow;
import 'design/metrics.dart';
import 'design/paper/tokens.dart';
import 'design/scene.dart' show Ambient, paintScenePng;
import 'design/sky.dart' show paintSkyPng;
import 'design/skin.dart';
import 'design/tokens.dart';
import 'design/type.dart';
import 'screens/begin.dart';
import 'screens/atlas_list.dart';
import 'screens/chat.dart';
import 'screens/path.dart';
import 'screens/review.dart';
import 'screens/today.dart';
import 'sheets/capture.dart';
import 'sheets/caught.dart';
import 'sheets/document.dart';
import 'sheets/doors.dart';
import 'sheets/kept.dart' show keepShared;
import 'sheets/listen.dart';
import 'sheets/look_back.dart';
import 'sheets/notes.dart' show writeNote;
import 'sheets/party.dart' show showParty;
import 'sheets/shot.dart';
import 'sheets/quarterly.dart';
import 'sheets/speak.dart';
import 'sheets/week.dart';
import 'screens/you.dart';
import 'shell/navbar.dart';
import 'shell/power.dart';
import 'shell/prefs.dart';
import 'shell/room.dart';
import 'shell/shell.dart';
import 'shell/target.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  _lockOrientationForPhones();
  // A practice session left running by an earlier launch (ADR-0153).
  unawaited(PracticeClock.load());
  // Battery saver holds the moving light still (ADR-0162).
  Power.watch();
  runApp(const ConstellationApp());
}

/// Portrait on a phone, free on anything larger.
///
/// The shortest side, from the platform dispatcher rather than from a
/// `MediaQuery` that does not exist yet at this point in startup. A tablet is
/// not a device check — it is a window wider than 600pt in both orientations,
/// which is the same ruler every layout in this app uses.
void _lockOrientationForPhones() {
  final view = PlatformDispatcher.instance.views.first;
  final Size size = view.physicalSize / view.devicePixelRatio;
  final double shortest = size.shortestSide;
  if (shortest > 0 && shortest < 600) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }
}

/// The app.
class ConstellationApp extends StatelessWidget {
  const ConstellationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      // No `home`, no `routes`, no `onGenerateRoute` — which is what keeps
      // `WidgetsApp` from installing a Navigator. Sheets are a stack the shell
      // owns; there are no routes in this app.
      color: Paper.light.ground,
      debugShowCheckedModeBanner: false,
      // **The settings host is above the theme**, because the theme is one of
      // the settings. It is also above the core, so a re-read never resets which
      // way the reader is looking at their sky.
      //
      // **The scene may move here, and only here** (ADR-0095): clouds drift
      // and the season's specks fall on a phone. Every test and the camera
      // pump screens without this, and get a still picture they can check.
      builder: (BuildContext context, Widget? _) => const Ambient(
        on: true,
        child: _Overlaid(
          child: SettingsHost(store: FileSettings(), child: _Themed()),
        ),
      ),
    );
  }
}

/// An [Overlay] over the whole app, and the one thing it is for.
///
/// **Text selection handles and the copy menu live in an overlay.** This app
/// installs no `Navigator` — there are no routes, and sheets are a stack the
/// shell owns — so nothing provides one for free, and an `EditableText` that
/// asks for handles without one asserts the moment it takes focus. That was
/// invisible until the notes editor, because the only text input in the app was
/// a search box that nobody needs to select inside.
///
/// The base entry is built once and told to rebuild when the child changes,
/// rather than being reconstructed in `build`: `Overlay` reads `initialEntries`
/// on its first build and ignores every later one, so an entry rebuilt each
/// frame would silently freeze the whole app at its first frame.
class _Overlaid extends StatefulWidget {
  const _Overlaid({required this.child});

  final Widget child;

  @override
  State<_Overlaid> createState() => _OverlaidState();
}

class _OverlaidState extends State<_Overlaid> {
  late final OverlayEntry _base = OverlayEntry(
    opaque: true,
    maintainState: true,
    builder: (BuildContext _) => widget.child,
  );

  @override
  void didUpdateWidget(_Overlaid old) {
    super.didUpdateWidget(old);
    if (widget.child != old.child) _base.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) =>
      Overlay(initialEntries: <OverlayEntry>[_base]);
}

class _Themed extends StatefulWidget {
  const _Themed();

  @override
  State<_Themed> createState() => _ThemedState();
}

class _ThemedState extends State<_Themed> {
  /// Where the map should open, when a screen has an opinion.
  ///
  /// **Stateful only for this.** The notifier has to outlive a rebuild — the
  /// palette changes on every brightness flip — and an `InheritedNotifier`
  /// handed a fresh notifier each time notifies nobody, which is a channel that
  /// silently never delivers.
  final ValueNotifier<String?> _mapTarget = ValueNotifier<String?>(null);

  /// Where You's Desk should open next, set by a door on another screen
  /// (ADR-0117) and consumed by the Desk.
  final ValueNotifier<DeskPart?> _deskTarget = ValueNotifier<DeskPart?>(null);

  /// Whether the reader is still on the first screen, choosing.
  ///
  /// **Following is several taps now** (ADR-0055), each writing its op at once,
  /// so "an exam is chosen" can no longer be what ends day one — the first tap
  /// would whisk the picker away before a second path could be added. The
  /// picker stays until the reader presses Start and answers the one question
  /// asked at first start (ADR-0057). Held here rather than in the log because
  /// it is where the reader is looking, not a fact about them.
  bool _arriving = false;

  @override
  void dispose() {
    _mapTarget.dispose();
    _deskTarget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The reader's choice wins; `Automatic` defers to the phone, which is the
    // default and the right one — somebody who set their phone to dark at night
    // has already told us.
    final Settings settings = SettingsHost.of(context);
    final Brightness platform = MediaQuery.platformBrightnessOf(context);
    final Palette palette = settings.paletteFor(platform);
    // The redo's paper (ADR-0191), beside the old palette until every
    // screen converts: the new screens read it, the old ones read `Skin`.
    final Paper paper = settings.paperFor(platform);
    final bool dark = palette.isDark;

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        // Android: describes the ICONS. Dark ground wants light icons.
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        // iOS: describes the BACKGROUND. Dark ground is a dark background.
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: const Color(0x00000000),
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
    );

    // **The room changes light** (ADR-0179): a new theme is eased in over
    // 420ms rather than swapped in one frame.
    return AnimatedChrome(
      palette: palette,
      child: AnimatedPaper(
        paper: paper,
        child: MapTarget(
          target: _mapTarget,
          child: DeskTarget(
            target: _deskTarget,
            child: CoreHost(
              loading: ColoredBox(color: paper.ground),
              failed: (BuildContext context, String reason) => _Failed(reason),
              child: (BuildContext context, CoreView view) => _SkyGlance(
                view: view,
                child: Shell(
                  destinations: barFor(
                    chosen: view.start.started,
                    arriving: _arriving,
                  ),
                  onGo: (Dest dest) => _visit(context, switch (dest) {
                    Dest.ask => 'ask',
                    Dest.today => 'today',
                    Dest.path => 'path',
                    Dest.you => 'you',
                  }),
                  build: (BuildContext context, Dest dest) => _Unkept(
                    child: _Shared(
                      child: _Opened(
                        child: _Copied(
                          child: _screen(
                            context,
                            dest,
                            view,
                            arriving: _arriving,
                            arrive: (bool still) {
                              if (still != _arriving) {
                                setState(() => _arriving = still);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps the *Sky* widget's picture in step with the reader's sky (ADR-0078).
///
/// **Here, and not in `CoreHost`**, because `core/` draws nothing and this is
/// drawing: `Glance.sky` decides whether a picture is worth sending, and this
/// hands it the painter Today uses. After the frame and unawaited, so a widget
/// on somebody's home screen is never the reason the screen in their hand
/// waits.
class _SkyGlance extends StatefulWidget {
  const _SkyGlance({required this.view, required this.child});

  final CoreView view;
  final Widget child;

  @override
  State<_SkyGlance> createState() => _SkyGlanceState();
}

class _SkyGlanceState extends State<_SkyGlance> {
  @override
  void initState() {
    super.initState();
    _send();
  }

  @override
  void didUpdateWidget(_SkyGlance old) {
    super.didUpdateWidget(old);
    if (!identical(old.view, widget.view)) _send();
  }

  void _send() {
    final CoreView view = widget.view;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(Glance.sky(view, () => _paint(view)));
    });
  }

  /// One picture per theme, because the home screen changes theme while the
  /// app is not running to repaint it. 2:1 - the 4x2 Android widget, and near
  /// enough the medium iOS one - at 3x, which the Android side samples down
  /// before a bitmap has to cross a binder transaction.
  static Future<({Uint8List light, Uint8List dark})?> _paint(
    CoreView view,
  ) async {
    const Size shot = Size(360, 180);
    // **The landscape, as Today draws it** (ADR-0095), once there is one to
    // draw; the sky of stars before a path is followed.
    Future<Uint8List?> paint(Palette palette) => view.scene.isEmpty
        ? paintSkyPng(nodes: view.sky, palette: palette, size: shot)
        : paintScenePng(
            scene: view.scene,
            recall: view.today.recall,
            palette: palette,
            size: shot,
          );
    final Uint8List? light = await paint(Palette.light);
    final Uint8List? dark = await paint(Palette.dark);
    if (light == null || dark == null) return null;
    return (light: light, dark: dark);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Opens a shared screenshot, whenever one arrives.
///
/// **Wrapped around the destination rather than owned by one**, because a share
/// can arrive while any screen is showing and the sheet belongs to the shell in
/// every case. It sits below the `ShellScope`, which is what lets it push.
///
/// Two paths, and both are needed: `pending` for a share that *started* the
/// app, and the handler for one arriving while it is already open. Handling
/// only the second means the first share of a cold start does nothing at all.
class _Shared extends StatefulWidget {
  const _Shared({required this.child});

  final Widget child;

  @override
  State<_Shared> createState() => _SharedState();
}

class _SharedState extends State<_Shared> {
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    edge.onSharedShot(
      _open,
      onText: _openText,
      onScan: _openScan,
      onPdf: _openPdf,
      onFile: _openFile,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    _pending();
  }

  Future<void> _pending() async {
    final edge.SharedShots? shots = await edge.pendingShots();
    if (shots != null && mounted) _open(shots);
    final edge.SharedText? text = await edge.pendingText();
    if (text != null && mounted) _openText(text);
    final String? scan = await edge.pendingScan();
    if (scan != null && mounted) _openScan(scan);
    final String? pdf = await edge.pendingPdf();
    if (pdf != null && mounted) _openPdf(pdf);
    final String? file = await edge.pendingFile();
    if (file != null && mounted) _openFile(file);
  }

  /// A calendar file or a chat export from another app (ADR-0146): read
  /// into the review of the next three months, kept only on Keep.
  void _openFile(String uri) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showQuarterly(context, fileUri: uri);
    });
  }

  /// A PDF from another app (ADR-0127): its words reviewed before any is kept.
  void _openPdf(String uri) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showDocument(context, uri);
    });
  }

  /// A screen a long press read (ADR-0114): already lines, so the same review
  /// as a screenshot without the reading.
  void _openScan(String scan) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showScreen(context, scan);
    });
  }

  /// A link or words from another app (ADR-0102), after the frame for the
  /// same reason a screenshot waits for one.
  void _openText(edge.SharedText shared) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) keepShared(context, shared.text, shared.subject);
    });
  }

  void _open(edge.SharedShots shots) {
    if (!mounted) return;
    // After the frame: a share can land while the tree is still building, and
    // pushing a sheet during a build is a setState-during-build error.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showShots(context, shots.uris, left: shots.left);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Opens what a shortcut or the Quick Settings tile asked for (ADR-0076).
///
/// The sibling of [_Shared], and deliberately shaped like it — both answer an
/// intent the app was started with, and both need the two paths: `pending` for
/// one that *started* the app, and the handler for one arriving while it is
/// already open. Handling only the second means the first shortcut of a cold
/// start does nothing at all, which is the whole feature failing on the exact
/// press that matters most.
///
/// It sits below the `ShellScope`, which is what lets it push a sheet.
class _Opened extends StatefulWidget {
  const _Opened({required this.child});

  final Widget child;

  @override
  State<_Opened> createState() => _OpenedState();
}

class _OpenedState extends State<_Opened> {
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    onOpening(_open);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    unawaited(_pending());
  }

  Future<void> _pending() async {
    final Opened? what = await pendingOpening();
    if (what != null && mounted) _open(what);
  }

  void _open(Opened opened) {
    final Opening what = opened.what;
    if (!mounted) return;
    // After the frame, for the same reason a share is: an intent can land while
    // the tree is still building, and pushing a sheet during a build is a
    // setState-during-build error rather than a subtle bug.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (what) {
        case Opening.say:
          showSpeak(context);
        case Opening.room:
          showListen(context);
        case Opening.write:
          writeNote(context);
        case Opening.capture:
          showCapture(context);
        case Opening.map:
          // The Sky widget (ADR-0078). On day one the questions are the right
          // place to land, not the map.
          final bool chosen =
              CoreHost.maybeActOn(context)?.view?.start.started ?? false;
          if (chosen) _openAtlas(context);
        case Opening.join:
          // A party code's link, opened by this phone's camera (ADR-0096):
          // the code is put in front of the reader, and nothing joins until
          // they say yes.
          showParty(context, code: opened.code);
        case Opening.lookBack:
          showLookBack(context);
        case Opening.week:
          showWeek(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Offers what was copied somewhere else (ADR-0080).
///
/// The third sibling of [_Shared] and [_Opened], and deliberately shaped like
/// them: all three answer something that arrived from outside the app, all
/// three have to work on the very first frame of a cold start as well as later,
/// and all three sit below the `ShellScope`, which is what lets them push.
///
/// ## Why the clipboard is read on resume and at no other moment
///
/// Not a decision anybody made here — it is the only thing either operating
/// system permits. Android 10 restricted `getPrimaryClip` to the app in front
/// and the default keyboard; iOS 16 made a read the reader did not initiate
/// raise a system paste banner. So the grant in the log is real and its reach
/// is the moment the reader opens this app, which is still whatever they copied
/// anywhere on the phone.
///
/// ## Nothing is read without the grant, and nothing is kept without the tap
///
/// `Catching.copied` is not called at all unless `CatchingAllowed` says yes for
/// the clipboard, and what it answers is held in memory, shown, and dropped
/// unless the reader taps Keep. The same paragraph is never offered twice in
/// one run (`Catching` remembers the last one, in memory and nowhere else).
class _Copied extends StatefulWidget {
  const _Copied({required this.child});

  final Widget child;

  @override
  State<_Copied> createState() => _CopiedState();
}

class _CopiedState extends State<_Copied> with WidgetsBindingObserver {
  /// Whether the cold-start look has already happened.
  ///
  /// A resume arrives for the first frame on some platforms and not on others,
  /// so the first look is done here rather than relying on the lifecycle — the
  /// same reason [_Shared] asks `pending` instead of only listening.
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  Future<void> _look() async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;

    // **The log decides, not a local flag.** The grant can be withdrawn on
    // another device and arrive here in a sync, and asking the view every time
    // is what makes that take effect without anything having to notice.
    if (host.view?.catching.clipboard != true) return;
    // A launch starting safe reads nothing a grant would have it read
    // (ADR-0084), until the reader turns it back on.
    if (host.safe) return;

    final String? said = await host.catching.copied();
    if (said == null || !mounted) return;

    // After the frame, like every other arrival: a resume can land while the
    // tree is still building, and pushing a sheet during a build is a
    // setState-during-build error.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showCaught(context, said);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Says at the window's foot what the core host could not keep (ADR-0084):
/// a write the reader made that a full disk refused, so they are not left
/// thinking it was saved.
///
/// **Here, below the `ShellScope`,** because the host sits above the shell
/// and cannot reach the one way the app says something after an act. Every
/// visited destination has one of these; the first to hear takes the
/// sentence, so it is said once.
class _Unkept extends StatefulWidget {
  const _Unkept({required this.child});

  final Widget child;

  @override
  State<_Unkept> createState() => _UnkeptState();
}

class _UnkeptState extends State<_Unkept> {
  ValueNotifier<String?>? _unkept;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ValueNotifier<String?>? unkept = CoreHost.maybeActOn(context)?.unkept;
    if (identical(unkept, _unkept)) return;
    _unkept?.removeListener(_heard);
    _unkept = unkept?..addListener(_heard);
  }

  @override
  void dispose() {
    _unkept?.removeListener(_heard);
    super.dispose();
  }

  void _heard() {
    final ValueNotifier<String?>? unkept = _unkept;
    final String? said = unkept?.value;
    if (unkept == null || said == null) return;
    unkept.value = null;
    // After the frame, so it replaces a "done" the screen says right after
    // its act: that act was not kept.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.maybeOf(context)?.say?.call(said);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The core could not be opened at all.
///
/// A real screen rather than a crash: the reader is told plainly what happened
/// and what it means, because a blank app teaches nobody anything. Every failure
/// on the way to a working screen ends here.
///
/// **And the log can leave from here** (ADR-0084). If the core cannot open,
/// `brain_export` cannot run either — but the log is JSON Lines, readable
/// without any of this app's code (I-28), so the file itself is the backup. It
/// is copied to the same place *Save a backup* in You writes to, and the path
/// is shown, because a backup nobody can find is not a backup.
class _Failed extends StatefulWidget {
  const _Failed(this.reason);

  final String reason;

  @override
  State<_Failed> createState() => _FailedState();
}

class _FailedState extends State<_Failed> {
  String? _saved;
  String? _unsaved;

  Future<void> _save() async {
    try {
      final Directory from = await getApplicationSupportDirectory();
      final File log = File('${from.path}${Platform.pathSeparator}ops.jsonl');
      if (!log.existsSync()) {
        throw StateError('there is no log on this phone yet');
      }
      final Directory to =
          await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      if (!to.existsSync()) to.createSync(recursive: true);
      final String stamp = DateTime.now()
          .toIso8601String()
          .split('.')
          .first
          .replaceAll(':', '-');
      final File copy = log.copySync(
        '${to.path}${Platform.pathSeparator}nogging-log-$stamp.jsonl',
      );
      if (mounted) setState(() => _saved = copy.path);
    } on Object catch (e) {
      if (mounted) setState(() => _unsaved = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? saved = _saved;
    final String? unsaved = _unsaved;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(M.margin),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'The core did not open.',
              style: Typo.title(context).copyWith(color: p.ink),
            ),
            const SizedBox(height: 10),
            Text(
              'Nothing has been lost — the log is a text file and it is still '
              'there. This is what the core said:',
              style: Typo.body.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 14),
            Text(
              widget.reason,
              style: Typo.numeral.copyWith(color: p.inkFaint),
            ),
            const SizedBox(height: 28),
            Ledger(
              children: [
                AppRow(
                  flat: true,
                  title: saved == null
                      ? 'Save the log where you can reach it'
                      : 'Saved',
                  subtitle: saved ?? unsaved ?? 'Every op, as plain text',
                  subtitleLines: 3,
                  onTap: saved == null ? _save : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Records that a place was opened — **only if the reader allowed it**.
///
/// Asked before acting, not merely left to the core to refuse: an `act` re-reads
/// every projection, and doing that on every tab switch for somebody who said no
/// would be work spent on a question they already answered.
void _visit(BuildContext context, String place) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  if (host == null || !(host.brain?.mayObserve ?? false)) return;
  host.act((brain) => brain.placeVisited(place, DateTime.now()));
}

Widget _screen(
  BuildContext context,
  Dest dest,
  CoreView view, {
  required bool arriving,
  required ValueChanged<bool> arrive,
}) => switch (dest) {
  // Day one asks a few questions (ADR-0156): what the reader is studying and
  // would like to learn - one is required - then the gym and sleep, either
  // skippable and learned from the phone instead. `start.started` is the
  // core's answer; the screen stays up while the questions go on.
  Dest.today when !view.start.started || arriving => Begin(
    view: view,
    arrive: arrive,
  ),
  Dest.today => Today(
    view: view,
    // Always tappable. The sky on Today is a picture *of* the map, so a tap
    // that went nowhere was the strangest of the gates: the thing was already
    // on screen (ADR-0071).
    onOpenMap: () => _openAtlas(context),
    // Review is a mode, not a destination: pushed over everything, full-bleed,
    // with no navbar to slip out through mid-answer.
    //
    // Offered in a run this reader can hold, once the core knows it (ADR-0056)
    // — a size, not a wall; the session offers to keep going.
    onReview: () => ShellScope.of(
      context,
    ).pushSheet((BuildContext _) => Review(run: view.today.sitting)),
    // Ask is a tab since ADR-0159; anything on Today that asks goes there,
    // and the box is ready to type in when it arrives (R0): the tap on
    // Today's box was the reader saying they want to type. After the frame,
    // so a first visit has built the box to focus.
    onAsk: () {
      ShellScope.of(context).go(Dest.ask);
      WidgetsBinding.instance.addPostFrameCallback(
        (Duration _) => _askTyping.value += 1,
      );
    },
  ),
  // Ask, the assistant, as a peer (ADR-0159): the job done or the answer
  // given where you type, and any place in the app one word away.
  Dest.ask => AskScreen(view: view, doors: _doors, focusWhen: _askTyping),
  Dest.path => PathScreen(
    view: view,
    onOpenAtlas: () => _openAtlas(context),
    onReview: () => ShellScope.of(
      context,
    ).pushSheet((BuildContext _) => Review(run: view.today.sitting)),
  ),
  Dest.you => You(
    view: view,
    // The portrait is the reader's own sky, and the place to explore it is one
    // tap away — from the first day, like everything else (ADR-0071).
    onOpenMap: () => _openAtlas(context),
  ),
};

/// The two doors Ask cannot reach from a sheet (ADR-0155): the Atlas and
/// Review, both built here at the root.
const RootDoors _doors = RootDoors(atlas: _openAtlas, review: _review);

/// Moved each time Today's Ask box sends the reader to Ask, so Ask's box
/// takes focus there (R0). One per app, as the shell is.
final ValueNotifier<int> _askTyping = ValueNotifier<int>(0);

/// Review over everything, run from today's sitting - the same mode Today's
/// row opens.
void _review(BuildContext context) {
  final int? run = CoreHost.maybeOf(context)?.today.sitting;
  ShellScope.of(context).pushSheet((BuildContext _) => Review(run: run));
}

/// The Atlas, as a room over whichever destination asked for it (ADR-0150):
/// Path's button, Today's sky and the rows that aim at a concept, You's
/// portrait, and the Sky widget. It reads the core's view as it changes, so a
/// card graded while it is open shows on the map behind.
void _openAtlas(BuildContext context) {
  _visit(context, 'map');
  showRoom(
    context,
    title: 'Atlas',
    fill: true,
    body: (BuildContext c) => Builder(
      builder: (BuildContext c) {
        final CoreView? view = CoreHost.maybeOf(c);
        return view == null ? const SizedBox.shrink() : AtlasHome(view: view);
      },
    ),
  );
}

/// What the navigation bar holds.
///
/// **Nothing in this app is gated** (ADR-0071). The ladder in the core
/// volunteers a feature when it becomes worth using, and it has never been
/// permission — `WHAT-WE-ARE-BUILDING.md` said so in writing — but the Map in
/// this bar was the one place that treated it as though it were. A reader who
/// had just chosen a syllabus was told there was no map of it, which is the
/// opposite of what the map is for: since ADR-0036 it draws the *whole*
/// syllabus, most of it unlit, so there is a world to look at from the first
/// minute.
///
/// Day one still has **no bar at all**, and that is not a gate: there is one
/// decision on screen and nowhere else to go, so a bar would be tabs pointing
/// at screens with nothing on them yet. The shell draws no bar for a single
/// destination, so this list is the whole rule.
List<Dest> barFor({required bool chosen, required bool arriving}) => <Dest>[
  if (chosen && !arriving) Dest.ask,
  Dest.today,
  if (chosen && !arriving) ...<Dest>[Dest.path, Dest.you],
];
