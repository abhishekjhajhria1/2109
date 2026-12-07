/// One kept page, opened: what it is, where it lives, and what else the reader
/// kept about the same thing (ADR-0115).
///
/// **A kept link had nowhere to go.** A row in the library opened the reminder
/// picker and that was all a saved page could do on the phone: it could not
/// be opened in a browser, and nothing said what else was about it. A second
/// brain that cannot hand back what it was given is a list of titles.
///
/// The words this sheet shows are the core's: the passage a search matched,
/// and each related thing's reason. Nothing here decides what is related.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/calendar.dart';
import '../core/view.dart';
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';
import '../shell/shell.dart';
import 'note.dart';
import 'skill_form.dart' show showCountAsPractice;
import 'remind.dart';

/// Opens a kept page, grown out of [origin]. [passage] is the words a
/// search matched, when it was a search that led here.
void showKeptPage(
  BuildContext origin, {
  required String capture,
  required String title,
  String? url,
  String passage = '',
  DateTime? remindAt,
}) {
  showGrown(
    origin,
    title: keptTitle(title, url),
    body: (BuildContext _) => KeptPageSheet(
      capture: capture,
      title: title,
      url: url,
      passage: passage,
      remindAt: remindAt,
    ),
  );
}

/// A kept page's name: its title, else its address.
String keptTitle(String title, String? url) =>
    title.isEmpty ? (url ?? 'Untitled') : title;

/// The page, under its title: where it lives, the words a search matched,
/// what can be done with it, and what else is about the same thing.
class KeptPageSheet extends StatelessWidget {
  const KeptPageSheet({
    super.key,
    required this.capture,
    required this.title,
    this.url,
    this.passage = '',
    this.remindAt,
    this.related,
  });

  final String capture;
  final String title;

  /// Where it lives, if it is a link.
  final String? url;

  /// The passage a search matched; empty when none led here.
  final String passage;

  /// When it is due back, if a reminder is set.
  final DateTime? remindAt;

  /// What else is about the same thing, for a test or the camera with no live
  /// core. Null in the app, which asks the core.
  final List<RelatedRow> Function()? related;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String? address = url;
    final String host = address == null
        ? ''
        : (Uri.tryParse(address)?.host ?? '').replaceFirst(
            RegExp(r'^www\.'),
            '',
          );
    final String name = keptTitle(title, address);
    final List<RelatedRow> kin = relatedRows(
      context,
      note: false,
      id: capture,
      given: related,
    );
    final bool skills =
        (CoreHost.maybeOf(context)?.practice.skills ?? const <SkillStanding>[])
            .isNotEmpty;
    return ListSheet(
      head: host.isEmpty && passage.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (host.isNotEmpty)
                  Text(
                    host,
                    style: PaperType.small.copyWith(color: p.inkFaint),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (passage.isNotEmpty) ...<Widget>[
                  if (host.isNotEmpty) const SizedBox(height: PaperSpace.s2),
                  Text(
                    passage,
                    style: PaperType.body.copyWith(color: p.inkSoft),
                  ),
                ],
              ],
            ),
      sections: <SheetSection>[
        SheetSection(
          rows: <Widget>[
            if (address != null && canOpenPage)
              PaperRow(
                title: 'Open the page',
                sub: 'In your browser',
                onTap: (BuildContext row) => _open(row, address),
              ),
            // **A lesson counts as practice** (ADR-0159, from Goated): a
            // video or a Reel kept for a skill becomes time towards it.
            // Stacked on the page, so the page is still here after.
            if (skills)
              PaperRow(
                title: 'Count as practice',
                sub: 'Time towards one of your skills',
                onTap: (BuildContext row) =>
                    showCountAsPractice(row, capture: capture, title: name),
              ),
            PaperRow(
              title: 'Remind me later',
              sub: 'Choose when it comes back to you',
              onTap: (BuildContext row) => showRemind(
                row,
                capture: capture,
                title: name,
                current: remindAt,
              ),
            ),
          ],
        ),
        SheetSection(
          label: 'About the same thing',
          rows: <Widget>[
            for (final RelatedRow row in kin)
              PaperRow(
                title: row.title.isEmpty ? 'Untitled' : row.title,
                sub: row.why,
                chevron: true,
                onTap: (BuildContext at) => row.isNote
                    ? showNote(at, row.id)
                    : showKeptPage(
                        at,
                        capture: row.id,
                        title: row.title,
                        url: row.url,
                      ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _open(BuildContext context, String address) async {
    final ShellScope? shell = ShellScope.maybeOf(context);
    if (!await openPage(address)) {
      shell?.say?.call('No browser answered. The page is still kept here.');
    }
  }
}

/// What else the reader kept about the same thing as [id] - a note when
/// [note], else a kept page - each with the core's reason. [given] answers
/// in place of the core, for a test or the camera.
List<RelatedRow> relatedRows(
  BuildContext context, {
  required bool note,
  required String id,
  List<RelatedRow> Function()? given,
}) {
  final List<RelatedRow> Function()? rows = given;
  if (rows != null) return rows();
  final Brain? brain = CoreHost.maybeActOn(context)?.brain;
  if (brain == null) return const <RelatedRow>[];
  return RelatedRow.parse(brain.related(note: note, id: id));
}
