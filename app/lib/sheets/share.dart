/// The card you can hand somebody.
///
/// ## Why this exists, and what it is allowed to be
///
/// You had a portrait of the reader's sky at the top and, for anybody on a
/// short roadmap with nothing lit yet, it was a third of a screen of grey dust.
/// The space was real; what was in it was not earning it.
///
/// So the space says something instead: **what you hold, and what it looks
/// like**, in a card that can leave the app. That is the one organic loop this
/// product is allowed to have — the map is genuinely unusual, and a person
/// posting theirs is the only reach available to a product that refuses
/// streaks, badges, notifications and every other retention mechanic.
///
/// ## The rules it inherits
///
/// This is the shape ADR-0100 §7 settled before the surfaces were deleted, and the
/// refusals came with it:
///
/// - **Rendered on the device, never uploaded.** The image is drawn from the
///   core's own answers into a `ui.Image` and handed to the platform. Nothing
///   about a reader's graph leaves unless they choose to send the picture.
/// - **No invite code, no watermark, no app name badge.** An image that
///   advertises is an ad, and a person will not send an ad to their friends.
///   The map is the interesting part; if it is not enough, a logo would not
///   have saved it.
/// - **No comparison.** No rank, no percentile, no "better than". The moment
///   two numbers sit side by side one of them is losing, and this product has
///   refused that everywhere else.
///
/// Every number on the card is the core's, and the sentence under it is the
/// same one You draws — counts, never a percentage.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show ByteData, Uint8List;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/widgets.dart';

import '../core/view.dart';
import '../design/kit.dart';
import '../design/lenses.dart';
import '../design/metrics.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/grow.dart';

/// Opens the share card, grown out of [origin].
void showShareCard(BuildContext origin, CoreView view) {
  showGrown(
    origin,
    title: 'Your map',
    body: (BuildContext c) => ShareSheet(view: view),
  );
}

/// The card, and the one button that sends it.
class ShareSheet extends StatefulWidget {
  const ShareSheet({super.key, required this.view});

  final CoreView view;

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  /// Wraps the card so it can be rasterised at a device-independent size.
  ///
  /// The card on screen is however wide the sheet is; the image is always the
  /// same size, so what somebody receives does not depend on the phone that
  /// sent it.
  final GlobalKey _card = GlobalKey();

  String? _said;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Drawn here on the phone. Nothing is uploaded, and the picture '
          'carries no link back.',
          style: PaperType.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: PaperSpace.s5),
        // The card as it will be sent, at the size it will be sent. It is
        // the Atlas in miniature, so it keeps the Atlas's own palette until
        // the Atlas is redrawn (M7).
        Center(
          child: RepaintBoundary(
            key: _card,
            child: ShareCard(view: widget.view, palette: Skin.of(context)),
          ),
        ),
        const SizedBox(height: PaperSpace.s5),
        PaperRow(
          title: 'Save the image',
          sub: _said ?? 'A PNG you can send anywhere',
          subLines: 3,
          onTap: (BuildContext _) => _save(),
        ),
      ],
    );
  }

  /// Rasterises the card and writes it beside the log.
  ///
  /// **Saved rather than handed to a share sheet**, deliberately for now: a
  /// share sheet needs a platform channel per OS, and this project has none
  /// yet. Writing the file is the honest half that works today, and the
  /// share-sheet call is one line on top of it when the channel exists.
  Future<void> _save() async {
    final RenderRepaintBoundary? boundary =
        _card.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    try {
      // 3x, so the PNG holds up when somebody opens it full screen.
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      if (!mounted || bytes == null) return;
      final String where = await writeShareImage(bytes.buffer.asUint8List());
      if (!mounted) return;
      setState(() => _said = where);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _said = 'Could not save it — $e');
    }
  }
}

/// Writes the PNG beside the log and answers where it went.
///
/// **The documents directory, not the support directory.** The log lives in
/// support because it is the app's own business; an image the reader made is
/// theirs, and it belongs where a file manager will find it.
Future<String> writeShareImage(Uint8List png) async {
  final Directory dir = await getApplicationDocumentsDirectory();
  if (!dir.existsSync()) dir.createSync(recursive: true);
  // One name, overwritten. A folder filling with `map-1`, `map-2` is a mess the
  // reader has to tidy, and the card is regenerated from the log in a second.
  final File file = File('${dir.path}${Platform.pathSeparator}your-map.png');
  file.writeAsBytesSync(png);
  return 'Saved as ${file.path.split(Platform.pathSeparator).last}';
}

/// The picture itself: a map, a count, and nothing else.
///
/// Split out from the sheet so the camera can photograph it standing alone, and
/// so the thing rasterised is exactly the thing shown.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.view, required this.palette});

  final CoreView view;
  final Palette palette;

  /// Fixed, so the image does not depend on the phone that made it.
  static const Size size = Size(320, 400);

  @override
  Widget build(BuildContext context) {
    final Palette p = palette;
    final int total = view.roadmap.total;
    final int held = total <= 0
        ? 0
        : (view.roadmap.mastery * total).round().clamp(0, total);

    return Squircle(
      radius: R.card,
      child: Container(
        width: size.width,
        height: size.height,
        color: p.ground,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // The reader's own world, drawn by the same painter the Atlas uses
            // — so the picture somebody sends is the screen they were looking
            // at rather than a second drawing that resembles it.
            Positioned.fill(
              child: _Miniature(view: view, palette: p),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    total <= 0
                        ? 'A map with nothing on it yet'
                        : '$held of $total learned',
                    style: Typo.title(context).copyWith(color: p.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _toward(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Typo.caption.copyWith(color: p.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Which syllabus, in the exams' own order. No app name, no link — see the
  /// header.
  String _toward() {
    final List<String> names = view.roadmap.exams
        .map(view.examName)
        .toList(growable: false);
    return names.isEmpty ? 'No roadmap chosen' : names.join(' · ');
  }
}

/// The map at card size: the same contours, no labels, no roads.
///
/// Labels and roads are for a screen somebody can pan. At 320 points they are
/// noise, and the shape of the land is the part that reads.
class _Miniature extends StatelessWidget {
  const _Miniature({required this.view, required this.palette});

  final CoreView view;
  final Palette palette;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: MiniaturePainter(
      territory: view.territory,
      nodes: view.nodes,
      palette: palette,
    ),
  );
}
