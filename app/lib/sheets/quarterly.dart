/// Bring in your next three months (ADR-0146, plan step M38).
///
/// The one sentence: **where is my quarter already written down, and what of
/// it do I keep?** A timetable or rota typed or pasted, a photo of it, the
/// calendar file or link a college or a workplace gives, or a group's
/// WhatsApp chat exported. The core reads any of them into a draft - what
/// happens every week, each guessed a class or not, and the dated things in
/// the next three months - and nothing is written until the reader taps
/// *Keep*. Every sentence is the core's; this sheet draws the draft and
/// records the taps.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/life.dart';
import '../core/shot.dart' as edge;
import '../core/view.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'life.dart' show Act, Choice;

/// Opens the review of the next three months: empty, or straight onto a
/// file a share brought in.
void showQuarterly(BuildContext context, {String? fileUri}) {
  showSheet(context, (BuildContext c) => QuarterlySheet(fileUri: fileUri));
}

/// The most a calendar link may send, in bytes.
const int _mostLink = 3 * 1024 * 1024;

class QuarterlySheet extends StatefulWidget {
  const QuarterlySheet({super.key, this.fileUri});

  /// A file shared in, read as soon as the sheet opens.
  final String? fileUri;

  @override
  State<QuarterlySheet> createState() => _QuarterlySheetState();
}

enum _Way { none, type, link }

class _QuarterlySheetState extends State<QuarterlySheet> {
  final TextEditingController _text = TextEditingController();
  final TextEditingController _link = TextEditingController();
  _Way _way = _Way.none;
  bool _reading = false;
  String? _trouble;
  QuarterDraft? _draft;
  Set<int> _weekly = <int>{};
  Set<int> _tasks = <int>{};

  /// The weekly things the reader says are classes, starting from the core's
  /// guess.
  Set<int> _classes = <int>{};

  @override
  void initState() {
    super.initState();
    final String? uri = widget.fileUri;
    if (uri != null) unawaited(_readFile(uri));
  }

  @override
  void dispose() {
    _text.dispose();
    _link.dispose();
    super.dispose();
  }

  /// Hands [text] to the core and shows the draft, every row kept by default.
  void _read(String text) {
    if (text.trim().isEmpty) {
      setState(() => _trouble = 'There is nothing to read yet.');
      return;
    }
    final String? answer = CoreHost.actOn(
      context,
    ).query((Brain brain) => brain.quarterly(text, DateTime.now()));
    if (answer == null) return;
    final QuarterDraft draft = QuarterDraft.parse(answer);
    setState(() {
      _reading = false;
      _trouble = null;
      _draft = draft;
      _weekly = <int>{for (int i = 0; i < draft.weekly.length; i++) i};
      _classes = <int>{
        for (int i = 0; i < draft.weekly.length; i++)
          if (draft.weekly[i].kind == 'class') i,
      };
      _tasks = <int>{for (int i = 0; i < draft.tasks.length; i++) i};
    });
  }

  Future<void> _readFile(String uri) async {
    setState(() => _reading = true);
    final String? text = await edge.readTextFile(uri);
    if (!mounted) return;
    if (text == null) {
      setState(() {
        _reading = false;
        _trouble = 'That file could not be opened.';
      });
      return;
    }
    _read(text);
  }

  Future<void> _pickFile() async {
    final String? uri = await edge.pickTextFile();
    if (uri == null || !mounted) return;
    await _readFile(uri);
  }

  Future<void> _photo() async {
    final edge.SharedShots? shots = await edge.pickPhotos();
    if (shots == null || !mounted) return;
    setState(() => _reading = true);
    final String? lines = await edge.readShot(shots.uris.first);
    if (!mounted) return;
    if (lines == null) {
      setState(() {
        _reading = false;
        _trouble = 'The words in that photo could not be read.';
      });
      return;
    }
    _read(lines);
  }

  /// The reader's own calendar link, fetched once at their tap. `webcal:` is
  /// the same address over https.
  Future<void> _fetch() async {
    String address = _link.text.trim();
    if (address.startsWith('webcal://')) {
      address = 'https://${address.substring('webcal://'.length)}';
    }
    final Uri? uri = Uri.tryParse(address);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      setState(() => _trouble = 'Paste the whole link, starting https://');
      return;
    }
    setState(() => _reading = true);
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200) {
        throw HttpException('status ${response.statusCode}');
      }
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length > _mostLink) break;
      }
      if (!mounted) return;
      _read(utf8.decode(bytes, allowMalformed: true));
    } on Object {
      if (!mounted) return;
      setState(() {
        _reading = false;
        _trouble = 'That link could not be read. Check it opens in a browser.';
      });
    } finally {
      client.close(force: true);
    }
  }

  /// Writes what the reader kept: each weekly thing whole, as a class or not
  /// (merged into one of the same name, so its attendance and marks stay),
  /// and each date as a task.
  void _keep() {
    final QuarterDraft? draft = _draft;
    if (draft == null) return;
    final CoreView view = CoreHost.of(context);
    final DateTime now = DateTime.now();
    int weekly = 0;
    int dates = 0;
    CoreHost.actOn(context).act((Brain brain) {
      for (final int i in _weekly) {
        final DraftWeekly found = draft.weekly[i];
        final bool isClass = _classes.contains(i);
        final CourseLine? same = view.life.courses
            .where(
              (CourseLine c) =>
                  c.name.toLowerCase() == found.name.toLowerCase(),
            )
            .firstOrNull;
        final List<ClassSlot> slots = <ClassSlot>[
          ...?same?.slots,
          for (final ClassSlot s in found.slots)
            if (!(same?.slots.any(
                  (ClassSlot o) => o.day == s.day && o.start == s.start,
                ) ??
                false))
              s,
        ];
        brain.lifeOp('course', <String, Object?>{
          'course':
              same?.id ?? 'c${now.microsecondsSinceEpoch.toRadixString(36)}$i',
          'name': same?.name ?? found.name,
          'credits': isClass ? (same?.credits ?? 3) : 0,
          'min_attendance': isClass ? (same?.minAttendance ?? 75) : 0,
          'target': isClass ? same?.target : null,
          'points': isClass ? same?.points : null,
          'dropped': false,
          'slots': <Object?>[for (final ClassSlot s in slots) s.toJson()],
          'kind': isClass ? 'class' : 'weekly',
        }, at: now);
        weekly += 1;
      }
      for (final int i in _tasks) {
        final DraftTask t = draft.tasks[i];
        final bool there = view.tasks.open.any(
          (TaskRow o) =>
              o.title.toLowerCase() == t.title.toLowerCase() &&
              o.due != null &&
              o.due!.year == t.due.year &&
              o.due!.month == t.due.month &&
              o.due!.day == t.due.day,
        );
        if (there) continue;
        brain.setTask(title: t.title, due: t.due, at: now);
        dates += 1;
      }
    });
    Feel.captured();
    final List<String> parts = <String>[
      if (weekly > 0) '$weekly weekly ${weekly == 1 ? 'thing' : 'things'}',
      if (dates > 0) '$dates ${dates == 1 ? 'date' : 'dates'}',
    ];
    ShellScope.of(context).say?.call(
      parts.isEmpty ? 'Nothing new to keep.' : 'Kept ${parts.join(' and ')}.',
    );
    ShellScope.of(context).dismissTop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final QuarterDraft? draft = _draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Heading('Bring in your next three months'),
        if (draft == null) ...<Widget>[
          Text(
            'Your next three months are already written down somewhere: a '
            'timetable, a shift rota, a work or college calendar, a group '
            'chat. Bring them in once and Saekhi plans your days around what '
            'happens every week, reminds you to mark a class, and keeps '
            'every date in sight. You look over everything before it is '
            'kept.',
            style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
          ),
          const SizedBox(height: 16),
          if (_reading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Reading…',
                style: Typo.body.copyWith(color: p.inkSoft),
              ),
            )
          else ...<Widget>[
            Act(
              label: 'A photo of a timetable or rota',
              main: true,
              onTap: () => unawaited(_photo()),
            ),
            const SizedBox(height: 8),
            Act(
              label: 'Type or paste it',
              onTap: () => setState(() => _way = _Way.type),
            ),
            if (_way == _Way.type) ...<Widget>[
              const SizedBox(height: 8),
              Writing(
                controller: _text,
                rows: 4,
                hint:
                    'One thing a line:\nMon 9:00-10:00 Physics\nTue Thu 7-8 am Football practice',
                action: TextInputAction.newline,
                capitalization: TextCapitalization.none,
              ),
              const SizedBox(height: 8),
              Act(label: 'Read it', main: true, onTap: () => _read(_text.text)),
            ],
            const SizedBox(height: 8),
            Act(
              label: 'A calendar file or chat export',
              onTap: () => unawaited(_pickFile()),
            ),
            const SizedBox(height: 8),
            Act(
              label: 'A calendar link',
              onTap: () => setState(() => _way = _Way.link),
            ),
            if (_way == _Way.link) ...<Widget>[
              const SizedBox(height: 8),
              Writing(
                controller: _link,
                hint:
                    'The calendar link from Google, Outlook, Moodle or Canvas',
                capitalization: TextCapitalization.none,
              ),
              const SizedBox(height: 8),
              Act(
                label: 'Read the link',
                main: true,
                onTap: () => unawaited(_fetch()),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'From WhatsApp: open the group - your class, your team, your '
              'batch - tap ⋮ › More › Export chat, and choose Saekhi. Only '
              'the dates in the messages are read; who said what is never '
              'kept.',
              style: Typo.sub.copyWith(color: p.inkSoft, height: 1.45),
            ),
          ],
          if (_trouble != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(_trouble!, style: Typo.sub.copyWith(color: p.ink)),
          ],
        ] else
          ..._review(context, draft),
      ],
    );
  }

  List<Widget> _review(BuildContext context, QuarterDraft draft) {
    final Palette p = Skin.of(context);
    return <Widget>[
      Text(
        draft.said,
        style: Typo.body.copyWith(color: p.inkSoft, height: 1.45),
      ),
      if (draft.weekly.isNotEmpty) ...<Widget>[
        const SizedBox(height: 18),
        const SectionLabel('Every week'),
        for (int i = 0; i < draft.weekly.length; i++)
          _Row(
            title: draft.weekly[i].name,
            detail: draft.weekly[i].slots
                .map((ClassSlot s) => s.said)
                .join('\n'),
            kept: _weekly.contains(i),
            onTap: () => setState(
              () => _weekly.contains(i) ? _weekly.remove(i) : _weekly.add(i),
            ),
            // A class keeps attendance; anything else is planned around.
            kind: _classes.contains(i) ? 'A class' : 'Not a class',
            onKind: () => setState(
              () => _classes.contains(i) ? _classes.remove(i) : _classes.add(i),
            ),
          ),
      ],
      if (draft.tasks.isNotEmpty) ...<Widget>[
        const SizedBox(height: 18),
        const SectionLabel('Dates in the next three months'),
        for (int i = 0; i < draft.tasks.length; i++)
          _Row(
            title: draft.tasks[i].title,
            detail: draft.tasks[i].when,
            kept: _tasks.contains(i),
            onTap: () => setState(
              () => _tasks.contains(i) ? _tasks.remove(i) : _tasks.add(i),
            ),
          ),
      ],
      const SizedBox(height: 18),
      if (!draft.isEmpty) Act(label: 'Keep', main: true, onTap: _keep),
      const SizedBox(height: 8),
      Act(
        label: draft.isEmpty ? 'Try another way' : 'Start again',
        onTap: () => setState(() {
          _draft = null;
          _trouble = null;
        }),
      ),
    ];
  }
}

/// One found thing, kept or left out with a tap.
class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.detail,
    required this.kept,
    required this.onTap,
    this.kind,
    this.onKind,
  });

  final String title;
  final String detail;
  final bool kept;
  final VoidCallback onTap;

  /// For a weekly thing: whether it is a class, and the tap that changes it.
  final String? kind;
  final VoidCallback? onKind;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: weighted(
                    Typo.row,
                    600,
                  ).copyWith(color: kept ? p.ink : p.inkSoft),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    style: Typo.sub.copyWith(color: p.inkSoft, height: 1.4),
                  ),
                if (kind != null && onKind != null && kept) ...<Widget>[
                  const SizedBox(height: 6),
                  Choice(label: kind!, on: kind == 'A class', onTap: onKind!),
                ],
              ],
            ),
          ),
          const SizedBox(width: M.hair * 8),
          Choice(label: kept ? 'Keep' : 'Leave out', on: kept, onTap: onTap),
        ],
      ),
    );
  }
}
