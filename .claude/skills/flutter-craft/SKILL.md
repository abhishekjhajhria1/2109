---
name: flutter-craft
description: How to write Flutter well in Constellation — the no-Material/no-Navigator shell, reading core JSON without the grey-screen crash, CustomPainter and Impeller performance at 120fps, text scaling to 200%, the breakpoint ruler, disposal, and the widget-test harness that catches this app's actual failure modes. Use for any Dart work in app/ — new widgets, state, painting, layout, lists, gestures, platform channels, refactors, debugging a blank or grey screen, or anything about how the app is structured. Read it BEFORE writing Dart, since several of these rules are invisible until a release build on a real device.
---

# Flutter, in this app

The app is a **painter**. The core decides layout zones, star positions, motion
timings and colours; Dart puts them on glass. If you are writing a threshold, a
breakpoint, a palette entry or a duration in Dart, it belongs in
`crates/core/src/design/` instead — see `WHAT-WE-ARE-BUILDING.md` Part 4.

## The shell, and why it is unusual

**`WidgetsApp`, not `MaterialApp`.** Material arrives carrying a brand colour,
and in this product colour means a learning temperature and nothing else. There
is no `Theme.of(context)`, no `Scaffold`, no `AppBar`.

**There is no `Navigator`.** Destinations are a cross-fade between four peers,
and sheets are a stack the shell owns. Consequences you must handle by hand:

- System back closes the top sheet, not the app. `PopScope` +
  `enableOnBackInvokedCallback` in the manifest, and a `_dismissTop()` on the
  shell. **This is Android-only, so the same build is correct on iOS and hostile
  on Android** — which is exactly how it shipped broken the first time.
- Nothing gets a route transition for free. Every one is written.

**Scroll is `BouncingScrollPhysics` on every platform**, including Android and
desktop. One scroll feel, and it is Apple's (ADR-0024).

## Reading the core without the grey screen

Everything from the boundary is a JSON string. Dart's `num` decoding is the
single most common cause of a blank screen in this app:

```dart
// A JSON number that happens to be whole decodes as int, not double.
// `as double?` on it throws, the build method dies, and you get grey.
int    readInt (Map m, String k) => (m[k] as num?)?.toInt()   ?? 0;
double readReal(Map m, String k) => (m[k] as num?)?.toDouble() ?? 0;
```

**Never a bare `as int?` or `as double?` on anything from the core.**

**A screen reading a field the core does not send fails silently, and did.**
`library['inbox_count']` was never sent, so *You* said "nothing yet" with five
unread saves behind it, and the fourth destination could never become the
library. A missing key reads as a legitimate zero. If a value matters, assert it
exists in a test against a literal core answer.

**Bump the schema check.** The surface holds an `expectedSchema` constant that
must match the core's `SCHEMA_VERSION`. Two build systems that know nothing
about each other mean this check is the only thing standing between a forgotten
core rebuild and a subtly wrong schedule.

## Layout: the window decides, never the device

```dart
enum Zone { compact, medium, expanded, large }
```

There is no `isTablet`, no `Platform.isIOS` branch in layout, and there will not
be one. `Zone` comes from the core, given `MediaQuery.sizeOf(context)` and
whether a hinge is present.

- **Navigation follows width alone** — the rail arrives at 840. A fold keeps its
  bar at the thumb.
- **Panes follow width *and* hinge** — a hinge promotes to two panes at 600, so
  a single column never runs across the seam.
- **A column never grows past `measure`.** Checked at 390, 834 and 1194, and it
  must be a no-op below the cap.

`navRoom` is a constant and **the padding under the navbar is not**: it is
`navRoom + MediaQuery.paddingOf(context).bottom`. Padding by the constant alone
puts the last row of every list under the bar by exactly the height of the
gesture bar — invisible on a device with buttons, obvious on one without.

## Text scaling is not optional

**Every screen must survive 85% and 200%.** Clamp, never refuse:

```dart
MediaQuery.withClampedTextScaling(minScaleFactor: 0.85, maxScaleFactor: 2.0, child: ...)
```

Wrapping the app in `withNoTextScaling` makes Dynamic Type and Android's font
size setting do nothing at all — and it is invisible unless you change the
setting, which a developer rarely does.

Rules that follow:

- **`minHeight`, never `height`,** around anything containing text.
- Row titles and sublines: one line, then ellipsis. Headlines and questions wrap
  freely — they are the content.
- **Anything drawn beside text must grow with the text.** At 200% a fixed 32pt
  tile is smaller than the word next to it. Scale glyphs and tiles by
  `drawScale`, and move the row's hairline inset with the tile — the separator
  is the same number as the tile and has to travel with it.
- **A width threshold measures the word at the reader's size, not the column.**
  Four grade buttons fit or they do not depending on how wide `Again` renders
  *for this reader*. Measuring the column gave `Agai/n` and `Goo/d` at 200% on a
  360pt phone.
- **Do not scale the sky.** It is a picture; scaling it would make the map mean
  different things to two people.

## CustomPainter and Impeller

Impeller is the default renderer (Metal on iOS, Vulkan on Android). It
pre-compiles shaders at build time, so there is no first-run jank — but the
frame budget is still **8.3ms at 120Hz**.

- **Cache `Paint` objects as fields.** Allocating per frame is the most common
  jank source in this kind of drawing.
- `shouldRepaint` must return `false` when nothing changed. Returning `true`
  unconditionally repaints the sky on every unrelated rebuild.
- **`RepaintBoundary`** around anything animating independently of its
  neighbours — the sky above all.
- One `Ticker` for an ambient loop, never one per element.
- The sky runs at **30fps** and **stops entirely off-screen**. Check visibility,
  not a timer.
- Prefer `drawPoints`/`drawRawPoints` and batched paths over hundreds of
  `drawCircle` calls when the star count grows.
- Custom fragment shaders: keep execution under 4–5ms and minimise per-frame
  uniforms. FLSL is a subset of GLSL — not everything you find online compiles.

**Glyphs are stroke paths on a 24-unit grid, never a font character.** An emoji
font can break the one rule the palette has, by drawing a coloured glyph where a
temperature was meant to be the only colour on screen.

Watch the non-square glyph: a chevron lives in an 8×13 box holding a viewBox
that is not the same aspect. Scaling by width alone makes it 23% too big and 23%
too heavy — right for the square glyphs, wrong for the one that is not.

## Disposal

Every `AnimationController`, `Ticker`, `ScrollController`, `FocusNode`,
`StreamSubscription` and `TextEditingController` is disposed in `dispose()`. A
leaked `Ticker` keeps the sky painting after the screen is gone and shows up as
battery drain nobody can reproduce.

Guard every `setState` after an `await` with `if (!mounted) return;`.

## State, and the one refresh path

**A screen never patches its own state.** After any op, one `_reread()` refreshes
every projection from the core. A surface that patches state is a surface
holding an opinion, and it will disagree with the core within a week.

**The op id is minted on the surface**, before the op exists anywhere, which is
what makes a duplicate push detectable.

## Flutter first; Kotlin only where Android leaves no other way

The owner, 15 Nov 2026 (`dec-flutter-first`): *"don't use kotlin until we
don't need it use flutter"*. Before writing Kotlin, ask whether the thing is
**logic** (it goes in the Rust core, rule 3), **on screen** (Flutter), or
**something Android runs while Flutter is not there** - a notification
listener, a widget, a broadcast receiver or alarm, DownloadManager, an
Android-only SDK (Health Connect, the Sleep API, LiteRT-LM), sending an SMS,
the contact picker, a permission prompt. Only the last earns a `.kt` file,
and it should hold the Android call and nothing else: building a link,
deciding when, wording a sentence all belong in the core. The WhatsApp chat
link was moved out of Kotlin into `busy::chat_link` for exactly this reason;
Flutter opens it with the page opener every other link uses.

## Platform differences that are not symmetric

- **The two status-bar brightness flags are named after opposite things.** iOS's
  `statusBarBrightness` describes the *background*; Android's
  `statusBarIconBrightness` describes the *icons*. Setting both to the same
  value makes one platform's status bar invisible.
- Portrait lock on phones must be in **code and both manifests**, or iOS rotates
  before Flutter gets a say. Free it above 600pt shortest side — an unconditional
  Dart call overrides the plist and portrait-locks an iPad.
- `canLaunchUrl` answers false on Android 11+ without a `<queries>` intent in the
  manifest, and true on Android 10 without one.
- Edge-to-edge is forced on Android 15 anyway; iOS always drew under the bars.

## Tests: what actually catches things here

- **A widget test's surface is 800×600 by default and every screen is a lazy
  list.** Rows below the fold are never built, so a test asserting their absence
  passes for the wrong reason. Set the surface size explicitly.
- **`flutter test` measures a font the app does not ship** unless you load the
  real faces into the binding. Every measurement assertion is meaningless
  without it.
- Build each screen from a **literal core answer**, not a mock. The bug class
  this app actually has is the surface and the core disagreeing about a field
  name.
- An FFI test that **skips** because the host library was never built is not a
  pass. If the output says to build the core first, those tests did not run.
- **A camera beats an assertion for layout.** Render the real screens at real
  device metrics and write PNGs — two device widths, both themes, three type
  sizes. Every layout bug this project ever had was invisible to assertions and
  obvious in a screenshot at 360×800 at 200%.

## The failure modes, ranked

1. Grey screen → a `num` cast, or an unbounded height in a `Column` (`stretch`
   in an unbounded column forces infinite height).
2. A number is quietly wrong → the surface read a key the core does not send.
3. Looks fine, breaks at 200% → a fixed height, or a threshold measuring the
   column instead of the word.
4. Fine on one platform, hostile on the other → back handling, status bar flags,
   or an orientation lock.
5. Janky → a `Paint` allocated per frame, or a missing `RepaintBoundary`.
