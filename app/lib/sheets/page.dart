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
import '../design/instrument.dart' show Ledger;
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'note.dart';
import 'skill_form.dart' show showCountAsPractice;
import 'remind.dart';

/// Opens a kept page. [passage] is the words a search matched, when it was a
/// search that led here.
void showKeptPage(
  BuildContext context, {
  required String capture,
  required String title,
  String? url,
  String passage = '',
  DateTime? remindAt,
}) {
  showSheet(
    context,
    (BuildContext _) => KeptPageSheet(
      capture: capture,
      title: title,
      url: url,
      passage: passage,
      remindAt: remindAt,
    ),
  );
}

/// The page.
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
    final Palette p = Skin.of(context);
    final String? address = url;
    final String host = address == null
        ? ''
        : (Uri.tryParse(address)?.host ?? '').replaceFirst(
            RegExp(r'^www\.'),
            '',
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Kept'),
        Text(
          title.isEmpty ? (address ?? 'Untitled') : title,
          style: weighted(Typo.body, 600).copyWith(color: p.ink),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        if (host.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            host,
            style: Typo.caption.copyWith(color: p.inkFaint),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (passage.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(passage, style: Typo.body.copyWith(color: p.inkSoft)),
        ],
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            if (address != null && canOpenPage)
              AppRow(
                flat: true,
                chevron: false,
                title: 'Open the page',
                subtitle: 'In your browser',
                onTap: () => _open(context, address),
              ),
            // **A lesson counts as practice** (ADR-0159, from Goated): a
            // video or a Reel kept for a skill becomes time towards it.
            if ((CoreHost.maybeOf(context)?.practice.skills ??
                    const <SkillStanding>[])
                .isNotEmpty)
              AppRow(
                flat: true,
                chevron: false,
                title: 'Count as practice',
                subtitle: 'Time towards one of your skills',
                onTap: () {
                  ShellScope.of(context).dismissTop();
                  showCountAsPractice(
                    context,
                    capture: capture,
                    title: title.isEmpty ? (address ?? '') : title,
                  );
                },
              ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Remind me later',
              subtitle: 'Choose when it comes back to you',
              onTap: () {
                ShellScope.of(context).dismissTop();
                showRemind(
                  context,
                  capture: capture,
                  title: title.isEmpty ? (address ?? '') : title,
                  current: remindAt,
                );
              },
            ),
          ],
        ),
        RelatedSection(note: false, id: capture, given: related),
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

/// What else the reader kept about the same thing as one note or one page,
/// each with the core's reason - or nothing at all, when nothing is.
///
/// **Absent beats empty.** Most things are related to nothing yet, and a
/// heading over nothing would be a promise the sheet did not keep.
class RelatedSection extends StatelessWidget {
  const RelatedSection({
    super.key,
    required this.note,
    required this.id,
    this.given,
    this.onGo,
  });

  /// Whether [id] is a note rather than a kept page.
  final bool note;

  final String id;

  /// The rows, for a test or the camera; null asks the core.
  final List<RelatedRow> Function()? given;

  /// Runs before a row opens what it names - the note editor saves first.
  final void Function(void Function() go)? onGo;

  List<RelatedRow> _rows(BuildContext context) {
    final List<RelatedRow> Function()? rows = given;
    if (rows != null) return rows();
    final Brain? brain = CoreHost.maybeActOn(context)?.brain;
    if (brain == null) return const <RelatedRow>[];
    return RelatedRow.parse(brain.related(note: note, id: id));
  }

  @override
  Widget build(BuildContext context) {
    final List<RelatedRow> rows = _rows(context);
    if (rows.isEmpty) return const SizedBox.shrink();
    final void Function(void Function()) go =
        onGo ?? (void Function() open) => open();
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Heading('About the same thing'),
          Ledger(
            children: <Widget>[
              for (final RelatedRow row in rows)
                AppRow(
                  flat: true,
                  title: row.title.isEmpty ? 'Untitled' : row.title,
                  subtitle: row.why,
                  onTap: () => go(
                    () => row.isNote
                        ? showNote(context, row.id)
                        : showKeptPage(
                            context,
                            capture: row.id,
                            title: row.title,
                            url: row.url,
                          ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
