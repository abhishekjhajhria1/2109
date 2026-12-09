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
import '../design/paper/kit.dart';
import '../design/paper/sheets.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';

/// Opens the review of the next three months, grown out of [origin]: empty,
/// or straight onto a file a share brought in - then with [rise], from the
/// window's foot, since nothing on screen was tapped.
void showQuarterly(BuildContext origin, {String? fileUri, bool rise = false}) {
  showGrown(
    origin,
    title: 'Your next three months',
    rise: rise,
    body: (BuildContext c) => QuarterlySheet(fileUri: fileUri),
  );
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
    if (!sheetWrite(CoreHost.maybeActOn(context), (Brain brain) {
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
    })) {
      return;
    }
    final List<String> parts = <String>[
      if (weekly > 0) '$weekly weekly ${weekly == 1 ? 'thing' : 'things'}',
      if (dates > 0) '$dates ${dates == 1 ? 'date' : 'dates'}',
    ];
    sheetDone(
      context,
      parts.isEmpty ? 'Nothing new to keep.' : 'Kept ${parts.join(' and ')}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final QuarterDraft? draft = _draft;
    if (draft != null) return _review(context, draft);
    final String? trouble = _trouble;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SheetLead(
          'Your next three months are already written down somewhere: a '
          'timetable, a shift rota, a work or college calendar, a group '
          'chat. Bring them in once and Saekhi plans your days around what '
          'happens every week, reminds you to mark a class, and keeps every '
          'date in sight. You look over everything before it is kept.',
        ),
        const SizedBox(height: PaperSpace.s4),
        if (_reading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: PaperSpace.s3),
            child: Text(
              'Reading…',
              style: PaperType.body.copyWith(color: p.inkSoft),
            ),
          )
        else ...<Widget>[
          PaperRow(
            title: 'A photo of a timetable or rota',
            sub: 'Its words are read on this phone',
            onTap: (BuildContext _) => unawaited(_photo()),
          ),
          PaperRow(
            title: 'Type or paste it',
            sub: 'One thing a line',
            rule: _way != _Way.type,
            onTap: (BuildContext _) => setState(() => _way = _Way.type),
          ),
          if (_way == _Way.type) ...<Widget>[
            PaperField(
              controller: _text,
              rows: 4,
              hint:
                  'One thing a line:\nMon 9:00-10:00 Physics\nTue Thu 7-8 am Football practice',
              action: TextInputAction.newline,
              capitalization: TextCapitalization.none,
              autofocus: true,
            ),
            const SizedBox(height: PaperSpace.s3),
            Row(
              children: <Widget>[
                InkButton(label: 'Read it', onTap: () => _read(_text.text)),
              ],
            ),
            const SizedBox(height: PaperSpace.s3),
          ],
          PaperRow(
            title: 'A calendar file or chat export',
            sub: 'A .ics file, or a group chat exported from WhatsApp',
            onTap: (BuildContext _) => unawaited(_pickFile()),
          ),
          PaperRow(
            title: 'A calendar link',
            sub: 'From Google, Outlook, Moodle or Canvas',
            rule: _way != _Way.link,
            onTap: (BuildContext _) => setState(() => _way = _Way.link),
          ),
          if (_way == _Way.link) ...<Widget>[
            PaperField(
              controller: _link,
              hint: 'The calendar link, starting https://',
              keyboard: TextInputType.url,
              capitalization: TextCapitalization.none,
              autofocus: true,
            ),
            const SizedBox(height: PaperSpace.s3),
            Row(
              children: <Widget>[
                InkButton(
                  label: 'Read the link',
                  onTap: () => unawaited(_fetch()),
                ),
              ],
            ),
          ],
          const SizedBox(height: PaperSpace.s4),
          Text(
            'From WhatsApp: open the group - your class, your team, your '
            'batch - tap ⋮ › More › Export chat, and choose Saekhi. Only the '
            'dates in the messages are read; who said what is never kept.',
            style: PaperType.small.copyWith(color: p.inkFaint, height: 1.45),
          ),
        ],
        if (trouble != null) ...<Widget>[
          const SizedBox(height: PaperSpace.s3),
          Text(trouble, style: PaperType.small.copyWith(color: p.ink)),
        ],
      ],
    );
  }

  Widget _review(BuildContext context, QuarterDraft draft) {
    void again() => setState(() {
      _draft = null;
      _trouble = null;
    });
    return ListSheet(
      lead: draft.said,
      sections: <SheetSection>[
        SheetSection(
          label: 'Every week',
          rows: <Widget>[
            for (int i = 0; i < draft.weekly.length; i++)
              _Row(
                title: draft.weekly[i].name,
                detail: draft.weekly[i].slots
                    .map((ClassSlot s) => s.said)
                    .join('\n'),
                kept: _weekly.contains(i),
                onTap: () => setState(
                  () =>
                      _weekly.contains(i) ? _weekly.remove(i) : _weekly.add(i),
                ),
                // A class keeps attendance; anything else is planned around.
                isClass: _classes.contains(i),
                onKind: (bool isClass) => setState(
                  () => isClass ? _classes.add(i) : _classes.remove(i),
                ),
              ),
          ],
        ),
        SheetSection(
          label: 'Dates in the next three months',
          rows: <Widget>[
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
        ),
      ],
      end: <Widget>[
        if (!draft.isEmpty) InkButton(label: 'Keep', onTap: _keep),
        QuietButton(
          label: draft.isEmpty ? 'Try another way' : 'Start again',
          onTap: again,
        ),
      ],
      note: draft.isEmpty
          ? null
          : 'Tap a row to leave it out. Nothing is kept until Keep.',
    );
  }
}

/// One found thing, kept or left out with a tap; a weekly one also says
/// whether it is a class.
class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.detail,
    required this.kept,
    required this.onTap,
    this.isClass,
    this.onKind,
  });

  final String title;
  final String detail;
  final bool kept;
  final VoidCallback onTap;

  /// For a weekly thing: whether it is a class, and the choice that changes
  /// it.
  final bool? isClass;
  final ValueChanged<bool>? onKind;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final bool? cls = isClass;
    final ValueChanged<bool>? kind = onKind;
    final bool asks = cls != null && kind != null && kept;
    final Widget row = PaperRow(
      title: title,
      titleLines: 2,
      sub: detail,
      subLines: 4,
      rule: !asks,
      trailing: PenTick(done: kept, onTap: null, label: title),
      onTap: (BuildContext _) => onTap(),
    );
    if (!asks) return row;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: PaperSpace.s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            row,
            PaperChoice<bool>(
              options: const <(bool, String)>[
                (true, 'A class'),
                (false, 'Not a class'),
              ],
              chosen: cls,
              heard: 'Is $title a class',
              onChoose: kind,
            ),
          ],
        ),
      ),
    );
  }
}
