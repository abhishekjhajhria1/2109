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
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'core/answers.dart' show ExamStanding;
import 'core/shot.dart' as edge;
import 'core/updates.dart' show CatalogEntry;
import 'core/view.dart';
import 'design/chrome.dart';
import 'design/metrics.dart';
import 'design/skin.dart';
import 'design/tokens.dart';
import 'design/type.dart';
import 'screens/arrival.dart';
import 'screens/atlas.dart';
import 'screens/path.dart';
import 'screens/review.dart';
import 'screens/today.dart';
import 'sheets/shot.dart';
import 'screens/you.dart';
import 'shell/navbar.dart';
import 'shell/prefs.dart';
import 'shell/shell.dart';
import 'shell/target.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  _lockOrientationForPhones();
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
      color: Palette.light.ground,
      debugShowCheckedModeBanner: false,
      // **The settings host is above the theme**, because the theme is one of
      // the settings. It is also above the core, so a re-read never resets which
      // way the reader is looking at their sky.
      builder: (BuildContext context, Widget? _) => const _Overlaid(
        child: SettingsHost(store: FileSettings(), child: _Themed()),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The reader's choice wins; `Automatic` defers to the phone, which is the
    // default and the right one — somebody who set their phone to dark at night
    // has already told us.
    final Palette palette = SettingsHost.of(
      context,
    ).paletteFor(MediaQuery.platformBrightnessOf(context));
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

    return Chrome(
      palette: palette,
      child: MapTarget(
        target: _mapTarget,
        child: CoreHost(
          loading: ColoredBox(color: palette.ground),
          failed: (BuildContext context, String reason) => _Failed(reason),
          child: (BuildContext context, CoreView view) => Shell(
            // Nothing is ever drawn locked. Map is absent from the bar until the
            // core says it has arrived, and on day one there is **no bar at all**:
            // one decision, nowhere else to go, so navigation would be three tabs
            // pointing at screens with nothing on them yet. The shell draws no bar
            // for a single destination, so this list is the whole rule.
            destinations: [
              Dest.today,
              if (view.today.hasChosenExam && !_arriving) ...[
                Dest.path,
                if (view.mapArrived) Dest.atlas,
                Dest.you,
              ],
            ],
            onGo: (Dest dest) => _visit(context, switch (dest) {
              Dest.today => 'today',
              Dest.path => 'path',
              Dest.atlas => 'map',
              Dest.you => 'you',
            }),
            build: (BuildContext context, Dest dest) => _Shared(
              child: _screen(
                context,
                dest,
                view,
                arriving: _arriving,
                arrive: (bool still) {
                  if (still != _arriving) setState(() => _arriving = still);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    edge.onSharedShot(_open);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    _pending();
  }

  Future<void> _pending() async {
    final String? uri = await edge.pendingShot();
    if (uri != null && mounted) _open(uri);
  }

  void _open(String uri) {
    if (!mounted) return;
    // After the frame: a share can land while the tree is still building, and
    // pushing a sheet during a build is a setState-during-build error.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showShot(context, uri);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The core could not be opened at all.
///
/// A real screen rather than a crash: the reader is told plainly what happened
/// and what it means, because a blank app teaches nobody anything. Every failure
/// on the way to a working screen ends here.
class _Failed extends StatelessWidget {
  const _Failed(this.reason);

  final String reason;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(M.margin),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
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
            Text(reason, style: Typo.numeral.copyWith(color: p.inkFaint)),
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
  // Day one is the picker, and `exams.isEmpty` is the only reliable signal for
  // it — a fresh core still reports ten cards due from the bundled deck. It
  // stays up while the reader is choosing, which is now several taps.
  Dest.today when !view.today.hasChosenExam || arriving => Arrival(
    // What shipped, then what only the database has (ADR-0055), on the same
    // shelves: a roadmap written this morning is followable today.
    exams: <ExamStanding>[
      ...view.exams,
      for (final CatalogEntry c in view.catalog)
        ExamStanding(
          id: c.id,
          concepts: c.concepts,
          chosen: view.today.exams.contains(c.id),
          shares: 0,
        ),
    ],
    waiting: view.waiting,
    names: view.examName,
    groups: view.examGroup,
    blurbs: view.examBlurb,
    concepts: (String exam) => view.territory.syllabi[exam] ?? const <String>[],
    inScope: view.roadmap.total,
    // **Every row toggles, and each tap is its op** (ADR-0055) — nothing is
    // held on the screen to be lost, and a second tap undoes the first.
    onChoose: (String exam) {
      arrive(true);
      // The core's own list of what is followed — which includes a path whose
      // content has not arrived, where `view.exams` would not.
      final bool following = view.today.exams.contains(exam);
      final CoreHostState host = CoreHost.actOn(context);
      host.act(
        (brain) => following
            ? brain.dropExam(exam, DateTime.now())
            : brain.chooseExam(exam, DateTime.now()),
      );
      // Followed and not on the phone: fetch it now. Offline this does
      // nothing, and the row says it is coming.
      if (!following) unawaited(host.follow(exam));
    },
    // The first-start answer, either way, is an op: a "not now" is as much a
    // decision as a yes, and the log is where a decision can be audited.
    onStart: (bool observe) {
      CoreHost.actOn(
        context,
      ).act((brain) => brain.allowObserving(observe, DateTime.now()));
      arrive(false);
    },
  ),
  Dest.today => Today(
    view: view,
    // Only tappable once the Map exists to open. A gesture that goes nowhere is
    // worse than no gesture, and "nothing is drawn locked" applies to
    // affordances as much as to rows.
    onOpenMap: view.mapArrived
        ? () => ShellScope.of(context).go(Dest.atlas)
        : null,
    // Review is a mode, not a destination: pushed over everything, full-bleed,
    // with no navbar to slip out through mid-answer.
    //
    // Offered in a run this reader can hold, once the core knows it (ADR-0056)
    // — a size, not a wall; the session offers to keep going.
    onReview: () => ShellScope.of(
      context,
    ).pushSheet((BuildContext _) => Review(run: view.today.sitting)),
  ),
  Dest.path => PathScreen(view: view),
  Dest.atlas => Atlas(view: view),
  Dest.you => You(
    view: view,
    // The portrait is the reader's own sky, and the place to explore it is one
    // tap away. Null until the map arrives, and then it is simply a picture —
    // an affordance that goes nowhere is worse than none.
    onOpenMap: view.mapArrived
        ? () => ShellScope.of(context).go(Dest.atlas)
        : null,
  ),
};
